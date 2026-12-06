import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../domain/journey.dart';

Color _hex(String hex) {
  final v = int.tryParse(hex.replaceFirst('#', ''), radix: 16) ?? 0x10b981;
  return Color(0xFF000000 | v);
}

// The 10 ranks in order, as achievement cards (owner, 6 Dec 2026): done,
// "you are here" with progress, and the ones still ahead.
class JourneyPath extends StatelessWidget {
  final Journey j;
  const JourneyPath({super.key, required this.j});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final en = Localizations.localeOf(context).languageCode == 'en';
    final fmt = NumberFormat.decimalPattern('en');
    final tiers = j.tiers;
    if (tiers.isEmpty) return const SizedBox.shrink();
    final currentIndex = tiers.lastIndexWhere((t) => t.reached).clamp(0, tiers.length - 1);
    return SizedBox(
      height: 150,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: tiers.length,
        controller: ScrollController(initialScrollOffset: (currentIndex * 132.0 - 40).clamp(0, double.infinity)),
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final t = tiers[i];
          final color = _hex(t.color);
          final current = i == currentIndex && !t.complete;
          final locked = !t.reached;
          return Container(
            width: 122,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: locked ? Colors.grey.shade100 : color.withValues(alpha: 0.12),
              border: Border.all(color: current ? color : (locked ? Colors.grey.shade300 : color.withValues(alpha: 0.4)), width: current ? 2.5 : 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  CircleAvatar(
                    radius: 13,
                    backgroundColor: locked ? Colors.grey.shade400 : color,
                    child: Text('${t.number}', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
                  ),
                  const Spacer(),
                  Icon(t.complete ? Icons.check_circle : (locked ? Icons.lock_outline : Icons.star), size: 18, color: locked ? Colors.grey : color),
                ]),
                const SizedBox(height: 8),
                Text(en ? t.nameEn : t.nameUr, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w800, color: locked ? Colors.grey.shade600 : Colors.black87)),
                Text(l10n.journeyPathLevels(t.from, t.to), style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                Text(l10n.journeyPathStars(fmt.format(t.minStars)), style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                const Spacer(),
                if (current)
                  Text(l10n.journeyPathCurrent, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: color))
                else if (t.complete)
                  Text(l10n.journeyPathDone, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
              ],
            ),
          );
        },
      ),
    );
  }
}

// How stars are earned, with donations in detail (owner, 6 Dec 2026).
class JourneyGuide extends StatelessWidget {
  const JourneyGuide({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final rows = <(String, String, String)>[
      ('📘', l10n.guideLesson, l10n.guideValueEach(5)),
      ('✅', l10n.guideQuiz, l10n.guideValueEach(10)),
      ('🎓', l10n.guideCourse, l10n.guideValueEach(50)),
      ('🏁', l10n.guideChallenge, l10n.guideValueEach(30)),
      ('📱', l10n.guideAttendance, l10n.guideValueDay(1)),
      ('📅', l10n.guideFullWeek, l10n.guideValueEach(5)),
      ('⭐', l10n.guideDaily, l10n.guideValueDailyCap(20)),
      ('👤', l10n.guideProfile, l10n.guideValueOnce(20)),
      ('🙌', l10n.guideVolunteer, l10n.guideValueOnce(30)),
      ('💍', l10n.guideNikah, l10n.guideValueOnce(30)),
      ('🤲', l10n.guideWall, l10n.guideValueWall),
      ('🎉', l10n.guideMembership, l10n.guideValueMembership),
      ('🤝', l10n.guideReferral, l10n.guideValueReferral),
      ('🔗', l10n.guideShare, l10n.guideValueShare),
    ];
    final antique = <(String, String)>[
      (l10n.guideBadgeDirham, '2,50,000'),
      (l10n.guideBadgeDinar, '5,00,000'),
      (l10n.guideBadgeMushaf, '10,00,000'),
      (l10n.guideBadgeMehrab, '25,00,000'),
      (l10n.guideBadgeTaj, '50,00,000'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Column(children: [
            for (final r in rows)
              ListTile(
                dense: true,
                leading: Text(r.$1, style: const TextStyle(fontSize: 20)),
                title: Text(r.$2),
                trailing: Text(r.$3, style: const TextStyle(color: Color(0xFF8A6D1C), fontWeight: FontWeight.w800)),
              ),
          ]),
        ),
        const SizedBox(height: 10),
        Card(
          color: const Color(0xFFFFFBEB),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('💝 ${l10n.guideDonationTitle}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Color(0xFF8A6D1C))),
                const SizedBox(height: 8),
                Text(l10n.guideDonationBody, style: const TextStyle(height: 1.6)),
                const SizedBox(height: 10),
                Text(l10n.guideDonationAfter100, style: const TextStyle(fontWeight: FontWeight.w700, height: 1.5)),
                const SizedBox(height: 6),
                for (final a in antique)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(children: [
                      const Text('🏺 '),
                      Expanded(child: Text(a.$1)),
                      Text(l10n.guideRupees(a.$2), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ]),
                  ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF8A6D1C)),
                  icon: const Icon(Icons.volunteer_activism),
                  label: Text(l10n.guideDonateButton),
                  onPressed: () => context.push('/donate'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(l10n.guideWorshipNote, style: TextStyle(fontSize: 12, color: Colors.grey.shade600, height: 1.6)),
      ],
    );
  }
}
