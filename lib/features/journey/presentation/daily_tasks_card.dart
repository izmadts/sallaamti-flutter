import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../data/journey_repository.dart';
import '../domain/journey.dart';

// «آج کے کام» on the dashboard (levels plan, part 2, owner 5 Dec 2026):
// today's tasks with their stars, the all-done bonus, the streak, and
// today's verse or hadith with an "I've read it" button.
class DailyTasksCard extends ConsumerStatefulWidget {
  final EdgeInsetsGeometry padding;
  const DailyTasksCard({super.key, this.padding = const EdgeInsets.fromLTRB(16, 0, 16, 16)});

  @override
  ConsumerState<DailyTasksCard> createState() => _DailyTasksCardState();
}

class _DailyTasksCardState extends ConsumerState<DailyTasksCard> {
  bool _busy = false;

  Future<void> _markRead() async {
    setState(() => _busy = true);
    try {
      await ref.read(journeyRepositoryProvider).markRead();
      ref.invalidate(journeyProvider);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.dailyTasksTryAgain)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final JourneyDaily? d = ref.watch(journeyProvider).valueOrNull?.daily;
    if (d == null) return const SizedBox.shrink();

    return Padding(
      padding: widget.padding,
      child: Material(
        color: Colors.white,
        elevation: 2,
        shadowColor: Colors.black26,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('${l10n.dailyTasksTitle} · ${d.doneCount}/${d.tasks.length}',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Color(0xFF065F46))),
                  ),
                  Text('⭐ ${d.starsToday}/${d.cap}  🔥 ${d.streak}', style: TextStyle(fontSize: 13, color: Colors.grey.shade700, fontWeight: FontWeight.w600)),
                ],
              ),
              const SizedBox(height: 10),
              for (final t in d.tasks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    // The verse/hadith task opens today's verse or hadith
                    // (read, copy, share), even after it is done.
                    onTap: t.key == 'read' ? () => context.push('/daily-content') : (t.done || t.route == null ? null : () => context.push(t.route!)),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                      decoration: BoxDecoration(color: t.done ? const Color(0xFFECFDF5) : const Color(0xFFF9FAFB), borderRadius: BorderRadius.circular(12)),
                      child: Row(
                        children: [
                          Icon(t.done ? Icons.check_circle : Icons.radio_button_unchecked, size: 22, color: t.done ? const Color(0xFF059669) : Colors.grey.shade400),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(t.label,
                                style: TextStyle(color: t.done ? const Color(0xFF065F46) : Colors.grey.shade800, decoration: t.done ? TextDecoration.lineThrough : null)),
                          ),
                          Text('+${t.stars} ⭐', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFB8860B))),
                          if (t.key == 'read' || (!t.done && t.route != null)) const Icon(Icons.chevron_right, size: 18, color: Colors.grey),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 4),
              Text(d.allDone ? l10n.dailyTasksAllDone(d.bonus) : l10n.dailyTasksHint(d.bonus),
                  style: TextStyle(fontSize: 12, color: d.allDone ? const Color(0xFF065F46) : Colors.grey.shade600, fontWeight: d.allDone ? FontWeight.w700 : FontWeight.normal)),
              if (d.content != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: const Color(0xFFFFFBEB), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFF0D48A))),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(d.content!.type == 'hadith' ? l10n.dailyHadith : l10n.dailyVerse,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF8A6D1C))),
                      if ((d.content!.arabic ?? '').isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(d.content!.arabic!, textDirection: TextDirection.rtl, style: const TextStyle(fontSize: 20, height: 1.9, color: Color(0xFF064E3B))),
                        ),
                      const SizedBox(height: 4),
                      Text(d.content!.translation, style: TextStyle(height: 1.6, color: Colors.grey.shade800)),
                      if ((d.content!.reference ?? '').isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(d.content!.reference!, style: const TextStyle(fontSize: 12, color: Color(0xFF8A6D1C))),
                        ),
                      if (!d.readDone) ...[
                        const SizedBox(height: 8),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(minimumSize: const Size(0, 40), backgroundColor: const Color(0xFF065F46), foregroundColor: Colors.white),
                            onPressed: _busy ? null : _markRead,
                            child: Text(l10n.dailyReadButton),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
