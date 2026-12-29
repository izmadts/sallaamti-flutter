import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/storage/secure_store.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/state_views.dart';
import '../data/journey_repository.dart';
import '../domain/journey.dart';
import 'level_avatar.dart';
import 'invite_card.dart';
import 'daily_tasks_card.dart';
import 'journey_path_and_guide.dart';

const _emerald = Color(0xFF022C22);
const _emerald2 = Color(0xFF065F46);
const _gold = Color(0xFFD4A017);
const _gold2 = Color(0xFFF0D28C);
const _cream = Color(0xFFFDF6E3);

// «سلامتی کا سفر» (owner, 2 Dec 2026): level ring, stars, progress to the next
// level, member days, modules joined, badges (earned + locked), and a one-time
// celebration when a new level is reached.
class JourneyScreen extends ConsumerStatefulWidget {
  const JourneyScreen({super.key});

  @override
  ConsumerState<JourneyScreen> createState() => _JourneyScreenState();
}

class _JourneyScreenState extends ConsumerState<JourneyScreen> {
  bool _celebrationChecked = false;

  Future<void> _maybeCelebrate(Journey j) async {
    if (_celebrationChecked) return;
    _celebrationChecked = true;
    final seen = await SecureStore.readSeenLevel();
    await SecureStore.saveSeenLevel(j.level.number);
    // The "new" glow on the member's picture (LevelAvatar) stops now.
    ref.invalidate(journeySeenLevelProvider);
    // First open just records the level; celebrate only real level-ups.
    if (seen == null || j.level.number <= seen || !mounted) return;
    await showDialog<void>(context: context, builder: (_) => LevelUpDialog(level: j.level));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final async = ref.watch(journeyProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.journeyTitle)),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => RetryErrorView(message: e is ApiException ? e.message : l10n.errorGeneric, onRetry: () => refreshJourney(ref)),
        data: (j) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _maybeCelebrate(j));
          return RefreshIndicator(
            onRefresh: () {
              journeyMemo.clear();
              return ref.refresh(journeyProvider.future);
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _Hero(j: j),
                const SizedBox(height: 14),
                const DailyTasksCard(padding: EdgeInsets.zero),
                _SectionTitle(l10n.journeyPathTitle),
                JourneyPath(j: j),
                const SizedBox(height: 4),
                Row(children: [
                  _StatBox(value: '${j.memberDays}', label: l10n.journeyMemberDays),
                  const SizedBox(width: 10),
                  _StatBox(value: '${j.attendanceStreak}', label: l10n.journeyStreak),
                  const SizedBox(width: 10),
                  _StatBox(value: '${j.badgesEarned}', label: l10n.journeyBadges),
                ]),
                if (j.referral != null) ...[
                  const SizedBox(height: 14),
                  InviteCard(referral: j.referral!, canEnterCode: j.memberDays <= 7),
                ],
                _SectionTitle(l10n.journeyModules),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: j.modules
                      .map((m) => ActionChip(
                            label: Text('${m.labelUr}${m.verified ? ' ✓' : ''}${m.joined ? '' : ' +'}'),
                            backgroundColor: m.joined ? _emerald2 : Colors.grey.shade200,
                            labelStyle: TextStyle(color: m.joined ? Colors.white : Colors.grey.shade600, fontWeight: FontWeight.w600),
                            onPressed: m.route == null ? null : () => context.push(m.route!),
                          ))
                      .toList(),
                ),
                _SectionTitle(l10n.journeyBadgesTitle),
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: .82,
                  children: ([...j.badges]..sort((a, b) {
                          if (a.earned != b.earned) return a.earned ? -1 : 1;
                          final pa = a.target == 0 ? 0.0 : a.progress / a.target;
                          final pb = b.target == 0 ? 0.0 : b.progress / b.target;
                          return pb.compareTo(pa);
                        }))
                      .map((b) => _BadgeTile(b: b))
                      .toList(),
                ),
                if (j.breakdown.isNotEmpty) ...[
                  _SectionTitle(l10n.journeyStarsFrom),
                  Card(
                    child: Column(
                      children: j.breakdown
                          .map((p) => ListTile(
                                dense: true,
                                title: Text('${p.labelUr} (${p.count})'),
                                trailing: Text('⭐ ${p.stars}', style: const TextStyle(color: Color(0xFF8A6D1C), fontWeight: FontWeight.w800)),
                              ))
                          .toList(),
                    ),
                  ),
                ],
                _SectionTitle(l10n.journeyGuideTitle),
                const JourneyGuide(),
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  final Journey j;
  const _Hero({required this.j});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _gold, width: 1.5),
        gradient: const LinearGradient(colors: [_emerald2, _emerald], begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      child: Column(children: [
        SizedBox(
          width: 140,
          height: 140,
          child: CustomPaint(
            painter: _RingPainter(j.progressToNext),
            child: Center(child: Text('${j.level.number}', style: TextStyle(fontSize: j.level.number >= 100 ? 42 : 56, fontWeight: FontWeight.w900, color: _gold2))),
          ),
        ),
        const SizedBox(height: 10),
        Text('${l10n.journeyLevel} ${j.level.number} / 100 · ${j.level.nameUr}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: _gold2)),
        const SizedBox(height: 4),
        Text('⭐ ${j.stars} ${l10n.journeyStars}', style: const TextStyle(fontSize: 17, color: _cream)),
        if (j.level.nextMin != null) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(value: j.progressToNext, minHeight: 10, color: _gold, backgroundColor: Colors.white24),
          ),
          const SizedBox(height: 6),
          Text('${l10n.journeyLevel} ${j.level.nextNumber} ${l10n.journeyToNext}: ${j.level.toNext} ${l10n.journeyStars}', style: const TextStyle(color: Colors.white70, fontSize: 13)),
        ],
        const SizedBox(height: 8),
        Text(j.noteUr, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white54, fontSize: 11)),
      ]),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  _RingPainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 8;
    canvas.drawCircle(c, r, Paint()..color = Colors.white24..style = PaintingStyle.stroke..strokeWidth = 10);
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, 2 * math.pi * progress, false,
        Paint()..color = _gold..style = PaintingStyle.stroke..strokeWidth = 10..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.progress != progress;
}

class _StatBox extends StatelessWidget {
  final String value;
  final String label;
  const _StatBox({required this.value, required this.label});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4)]),
          child: Column(children: [
            Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: _emerald2)),
            Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
          ]),
        ),
      );
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 10),
        child: Text(text, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: _emerald2)),
      );
}

class _BadgeTile extends StatelessWidget {
  final JourneyBadge b;
  const _BadgeTile({required this.b});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: b.earned ? const Color(0xFFECFDF5) : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: b.earned ? _gold : Colors.grey.shade300, width: b.earned ? 2 : 1),
      ),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Opacity(opacity: b.earned ? 1 : .35, child: Icon(Icons.star_rounded, size: 34, color: b.earned ? _gold : Colors.grey)),
        Text(b.titleUr, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: b.earned ? _emerald2 : Colors.grey.shade500)),
        if (!b.earned && b.target > 1) Text('${b.progress} / ${b.target}', style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
        if (b.private) Text(l10n.journeyPrivate, style: TextStyle(fontSize: 10, color: Colors.grey.shade500)),
      ]),
    );
  }
}

class LevelUpDialog extends StatelessWidget {
  final JourneyLevel level;
  const LevelUpDialog({super.key, required this.level});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Dialog(
      backgroundColor: _emerald,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: const BorderSide(color: _gold, width: 2)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('✨ ⭐ ✨', style: TextStyle(fontSize: 30)),
          const SizedBox(height: 8),
          Container(
            width: 110,
            height: 110,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: _gold, width: 6)),
            alignment: Alignment.center,
            child: Text('${level.number}', style: const TextStyle(fontSize: 52, fontWeight: FontWeight.w900, color: _gold2)),
          ),
          const SizedBox(height: 14),
          Text(l10n.journeyCongrats, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: _gold2)),
          const SizedBox(height: 6),
          Text('${l10n.journeyLevel} ${level.number} «${level.nameUr}»', textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, color: _cream)),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _gold, foregroundColor: _emerald, padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.journeyContinue, style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ]),
      ),
    );
  }
}

// Compact card for the dashboard: level, stars, progress (taps into the journey).
class JourneyMiniCard extends ConsumerWidget {
  const JourneyMiniCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final async = ref.watch(journeyProvider);
    final j = async.valueOrNull;
    if (j == null) return const SizedBox.shrink();
    return Material(
      color: Colors.white,
      elevation: 2,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => context.push('/journey'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(shape: BoxShape.circle, color: _emerald, border: Border.all(color: _gold, width: 3)),
              alignment: Alignment.center,
              child: Text('${j.level.number}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: _gold2)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${l10n.journeyTitle} · ${j.level.nameUr}', style: const TextStyle(fontWeight: FontWeight.w800, color: _emerald2)),
                const SizedBox(height: 2),
                Text('⭐ ${j.stars} · 🔥 ${j.attendanceStreak}', style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(value: j.progressToNext, minHeight: 6, color: _gold, backgroundColor: Colors.grey.shade200),
                ),
              ]),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: _emerald2),
          ]),
        ),
      ),
    );
  }
}
