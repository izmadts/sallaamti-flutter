import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../l10n/generated/app_localizations.dart';
import '../../domain/nikah_card.dart';

// Sallaamti Score (owner, 25 Dec 2026): Browse is ordered by match + Quran
// courses + complete profile + activity. These widgets show a member their
// own score (banner + sheet with next steps) and, on every card, the Quran
// courses that lift that profile.

const _emerald = Color(0xFF047857);
const _emeraldLight = Color(0xFFECFDF5);

/// One line on a Browse card: the Quran courses this profile completed / is doing.
class QuranCoursesLine extends StatelessWidget {
  final NikahCard card;
  const QuranCoursesLine({super.key, required this.card});

  @override
  Widget build(BuildContext context) {
    final parts = [
      ...card.quranCoursesDone.map((t) => '✓ $t'),
      ...card.quranCoursesProgress.map((c) => '${c.title} ${c.percent}%'),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _emeraldLight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFA7F3D0)),
      ),
      child: Text(
        '📖 ${parts.join(' · ')}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: _emerald),
      ),
    );
  }
}

/// Banner above the Browse grid; tap opens the full guide.
class NikahScoreBanner extends StatelessWidget {
  final NikahScoreGuide guide;
  const NikahScoreBanner({super.key, required this.guide});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final ratio = guide.max > 0 ? (guide.score / guide.max).clamp(0.0, 1.0) : 0.0;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => showNikahScoreSheet(context, guide),
        child: Container(
          margin: const EdgeInsets.fromLTRB(14, 12, 14, 0),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [_emeraldLight, Color(0xFFFFFBEB)]),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFA7F3D0)),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 42,
                height: 42,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(value: ratio, strokeWidth: 4, backgroundColor: Colors.white, color: _emerald),
                    Text('${guide.score.round()}', style: const TextStyle(fontWeight: FontWeight.w800, color: _emerald)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${l10n.scoreYourScore}: ${guide.score.round()} / ${guide.max}',
                        style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF064E3B))),
                    if (guide.nextCourses.isNotEmpty)
                      Text('📖 ${guide.nextCourses.first.title} · +${guide.nextCourses.first.points.toStringAsFixed(1)}',
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: _emerald)),
                  ],
                ),
              ),
              Text(l10n.scoreHowToRise, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _emerald)),
              const Icon(Icons.chevron_right, color: _emerald),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showNikahScoreSheet(BuildContext context, NikahScoreGuide guide) {
  final l10n = AppLocalizations.of(context)!;
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (ctx, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
        children: [
          Text('⭐ ${l10n.scoreYourScore}: ${guide.score.round()} / ${guide.max}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF064E3B))),
          const SizedBox(height: 6),
          Text(l10n.scoreExplain, style: TextStyle(color: Colors.grey.shade700)),
          const SizedBox(height: 14),
          ...guide.parts.map((p) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(child: Text(p.label, style: const TextStyle(fontWeight: FontWeight.w600))),
                      Text('${p.points.toStringAsFixed(1)} / ${p.max}', style: const TextStyle(fontWeight: FontWeight.w800, color: _emerald)),
                    ]),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: p.max > 0 ? (p.points / p.max).clamp(0.0, 1.0) : 0,
                        minHeight: 7,
                        backgroundColor: Colors.grey.shade200,
                        color: _emerald,
                      ),
                    ),
                  ],
                ),
              )),
          if (guide.coursesDone.isNotEmpty || guide.coursesInProgress.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              ...guide.coursesDone.map((t) => Chip(label: Text('✓ $t'), backgroundColor: _emeraldLight)),
              ...guide.coursesInProgress.map((c) => Chip(label: Text('${c.title} ${c.percent}%'))),
            ]),
          ],
          if (guide.nextCourses.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text('📖 ${l10n.scoreNextCourse}', style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF064E3B))),
            const SizedBox(height: 8),
            ...guide.nextCourses.map((c) => Card(
                  color: _emeraldLight,
                  elevation: 0,
                  child: ListTile(
                    leading: const Icon(Icons.menu_book, color: _emerald),
                    title: Text(c.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: c.percent > 0 ? LinearProgressIndicator(value: c.percent / 100, color: _emerald) : null,
                    trailing: Text('+${c.points.toStringAsFixed(1)}', style: const TextStyle(fontWeight: FontWeight.w800, color: _emerald)),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      context.push(c.id != null ? '/learning/course/${c.id}' : '/learning/track/quran');
                    },
                  ),
                )),
          ],
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(ctx).pop();
              context.push('/learning/track/quran');
            },
            icon: const Icon(Icons.school),
            label: Text(l10n.scoreAllQuranCourses),
          ),
          if (guide.tips.isNotEmpty) ...[
            const SizedBox(height: 14),
            ...guide.tips.map((t) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('•  ', style: TextStyle(color: _emerald, fontWeight: FontWeight.w800)),
                    Expanded(child: Text(t)),
                  ]),
                )),
          ],
          const SizedBox(height: 8),
          Text(guide.matchNote, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
        ],
      ),
    ),
  );
}
