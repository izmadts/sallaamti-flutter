import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../data/journey_repository.dart';

// The journey button next to the DP on the dashboard (owner, 6 Dec 2026),
// in place of the two big cards: a star inside a ring that fills with
// today's tasks, the streak underneath, and a gentle pulse while tasks are
// left. Tap: the journey screen with today's tasks on top.
class JourneyActionIcon extends ConsumerStatefulWidget {
  const JourneyActionIcon({super.key});

  @override
  ConsumerState<JourneyActionIcon> createState() => _JourneyActionIconState();
}

class _JourneyActionIconState extends ConsumerState<JourneyActionIcon> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  // Tasks done elsewhere (a lesson, a comment) show when the app comes back
  // (a journey under 60 s old is reused, see journeyMemo).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) ref.invalidate(journeyProvider);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final d = ref.watch(journeyProvider).valueOrNull?.daily;
    final done = d?.doneCount ?? 0;
    final total = (d?.tasks.length ?? 0) == 0 ? 4 : d!.tasks.length;
    final allDone = d?.allDone ?? false;
    final streak = d?.streak ?? 0;

    // Pulse only while something is left to do today.
    if (allDone) {
      if (_pulse.isAnimating) _pulse.stop();
      _pulse.value = 0;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }

    return IconButton(
      tooltip: l10n.journeyIconTooltip,
      onPressed: () async {
        await context.push('/journey');
        ref.invalidate(journeyProvider);
      },
      icon: AnimatedBuilder(
        animation: _pulse,
        builder: (context, child) => Transform.scale(scale: 1 + 0.12 * Curves.easeInOut.transform(_pulse.value), child: child),
        child: SizedBox(
          width: 34,
          height: 34,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: const Size(34, 34),
                painter: _RingPainter(progress: done / total, gold: allDone),
              ),
              Text(allDone ? '🌟' : '⭐', style: const TextStyle(fontSize: 15)),
              // Red dot while today's tasks are not finished (owner, 6 Dec 2026).
              if (d != null && !allDone)
                Positioned(
                  top: -1,
                  right: -1,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(color: Colors.red, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.5)),
                  ),
                ),
              if (streak > 0)
                Positioned(
                  bottom: -6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(color: const Color(0xFFEA580C), borderRadius: BorderRadius.circular(8)),
                    child: Text('🔥$streak', style: const TextStyle(fontSize: 8, color: Colors.white, fontWeight: FontWeight.w800)),
                  ),
                )
              else if (!allDone)
                Positioned(
                  bottom: -6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(color: const Color(0xFF065F46), borderRadius: BorderRadius.circular(8)),
                    child: Text('$done/$total', style: const TextStyle(fontSize: 8, color: Colors.white, fontWeight: FontWeight.w800)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final bool gold;
  _RingPainter({required this.progress, required this.gold});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final stroke = 3.0;
    final r = rect.deflate(stroke / 2);
    canvas.drawArc(r, 0, math.pi * 2, false, Paint()
      ..color = Colors.white24
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke);
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * progress.clamp(0.0, 1.0), false, Paint()
      ..color = gold ? const Color(0xFFFDE68A) : const Color(0xFF34D399)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.progress != progress || old.gold != gold;
}
