import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/secure_store.dart';
import '../../../shared/widgets/authed_avatar.dart';
import '../data/journey_repository.dart';

// Last level the member has seen on the journey screen. Invalidated there
// after it saves the level, so the "new" glow on the picture stops.
final journeySeenLevelProvider = FutureProvider.autoDispose<int?>((ref) => SecureStore.readSeenLevel());

// The look of each level's frame (owner, 2 Dec 2026: "level by level DP par
// pendant, 0 se top level tak animated"). Colours climb from emerald to
// silver to gold to a rose-gold crown; higher levels get a thicker ring,
// a glow and a spark.
class _Tier {
  final List<Color> ring;
  final Color badge;
  final Color badgeText;
  final double width;
  final bool glow;
  final bool sparkle;
  final IconData? icon;
  const _Tier(this.ring, this.badge, this.badgeText, this.width, {this.glow = false, this.sparkle = false, this.icon});
}

// 100 levels in 10 tiers of 10 (owner, 5 Dec 2026), the same colours as the
// website: emerald, turquoise, blue, purple, silver, gold, rose gold, ruby,
// diamond and noor. Higher tiers get a thicker ring, then a glow (tier 5+),
// then a spark (tier 7+); level 100 shows a crown.
const _tiers = <_Tier>[
  _Tier([Color(0xFF34D399), Color(0xFF065F46), Color(0xFF10B981)], Color(0xFF065F46), Color(0xFFF0D28C), 2.5),
  _Tier([Color(0xFF5EEAD4), Color(0xFF0F766E), Color(0xFF14B8A6)], Color(0xFF0F766E), Colors.white, 2.6),
  _Tier([Color(0xFF93C5FD), Color(0xFF1D4ED8), Color(0xFF3B82F6)], Color(0xFF1D4ED8), Colors.white, 2.8),
  _Tier([Color(0xFFC4B5FD), Color(0xFF6D28D9), Color(0xFF8B5CF6)], Color(0xFF6D28D9), Colors.white, 3),
  _Tier([Color(0xFFCBD5E1), Color(0xFFFFFFFF), Color(0xFF94A3B8)], Color(0xFF64748B), Colors.white, 3.2, glow: true),
  _Tier([Color(0xFFD4A017), Color(0xFFF0D28C), Color(0xFFB8860B)], Color(0xFFD4A017), Color(0xFF3B2A00), 3.4, glow: true),
  _Tier([Color(0xFFE8A598), Color(0xFFFFE4DC), Color(0xFFB76E79)], Color(0xFFB76E79), Colors.white, 3.6, glow: true, sparkle: true),
  _Tier([Color(0xFFFB7185), Color(0xFF9F1239), Color(0xFFE11D48)], Color(0xFF9F1239), Colors.white, 3.8, glow: true, sparkle: true),
  _Tier([Color(0xFFE0F2FE), Color(0xFF7DD3FC), Color(0xFFFFFFFF), Color(0xFF38BDF8)], Color(0xFF0369A1), Colors.white, 4, glow: true, sparkle: true),
  _Tier([Color(0xFFFFF7D6), Color(0xFFFDE68A), Color(0xFFFFFFFF), Color(0xFFD4A017)], Color(0xFFD4A017), Color(0xFF3B2A00), 4.4, glow: true, sparkle: true),
];

_Tier _tierFor(int level) {
  final tier = _tiers[((level.clamp(1, 100) - 1) ~/ 10)];
  if (level >= 100) {
    return _Tier(tier.ring, tier.badge, tier.badgeText, tier.width, glow: true, sparkle: true, icon: Icons.workspace_premium);
  }
  return tier;
}

/// A picture with the member's journey level around it: a ring in the
/// level's colours and a small medal with the level number.
///
/// `LevelAvatar(...)` is the signed-in member's own picture (top bar,
/// account sheet): the ring turns slowly, and while there is a level they
/// haven't opened yet it pulses and shows a dot. It falls back to the plain
/// picture until the journey has loaded.
///
/// `LevelAvatar.member(level: ...)` is anyone's picture in a list or feed
/// (owner, 9 Dec 2026: the level shows on every picture). The level comes
/// from the API with the author; the frame is still, so a long feed does not
/// repaint every frame. A null level (hidden by the member, or a staff post)
/// shows the plain picture.
class LevelAvatar extends ConsumerStatefulWidget {
  final String? url;
  final double radius;
  final Color? backgroundColor;
  final Widget? fallback;
  final int? level;
  final bool _isMember;

  const LevelAvatar({super.key, this.url, required this.radius, this.backgroundColor, this.fallback})
      : level = null,
        _isMember = false;

  const LevelAvatar.member({super.key, this.url, required this.radius, required this.level, this.backgroundColor, this.fallback})
      : _isMember = true;

  @override
  ConsumerState<LevelAvatar> createState() => _LevelAvatarState();
}

class _LevelAvatarState extends ConsumerState<LevelAvatar> with TickerProviderStateMixin {
  // Created only for the own picture: a member's picture in a feed never animates.
  AnimationController? _spin;
  AnimationController? _pulse;

  @override
  void initState() {
    super.initState();
    if (!widget._isMember) {
      _spin = AnimationController(vsync: this, duration: const Duration(seconds: 8))..repeat();
      _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
    }
  }

  @override
  void dispose() {
    _spin?.dispose();
    _pulse?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final avatar = AuthedAvatar(url: widget.url, radius: widget.radius, backgroundColor: widget.backgroundColor, fallback: widget.fallback);

    if (widget._isMember) {
      final level = widget.level;
      if (level == null || level < 1) return avatar;
      return _LevelFrame(avatar: avatar, level: level, radius: widget.radius);
    }

    final journey = ref.watch(journeyProvider).valueOrNull;
    if (journey == null) return avatar;

    final level = journey.level.number;
    final seen = ref.watch(journeySeenLevelProvider).valueOrNull;
    final isNew = seen == null || level > seen;
    final pulse = _pulse!;
    // Start/stop the "new" pulse after this frame (not while building).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (isNew && !pulse.isAnimating) {
        pulse.repeat(reverse: true);
      } else if (!isNew && pulse.isAnimating) {
        pulse.stop();
        pulse.value = 0;
      }
    });

    return _LevelFrame(avatar: avatar, level: level, radius: widget.radius, spin: _spin, pulse: pulse, isNew: isNew);
  }
}

/// The ring and medal around a picture. With [spin]/[pulse] it animates;
/// without them it is drawn once.
class _LevelFrame extends StatelessWidget {
  final Widget avatar;
  final int level;
  final double radius;
  final Animation<double>? spin;
  final Animation<double>? pulse;
  final bool isNew;
  const _LevelFrame({required this.avatar, required this.level, required this.radius, this.spin, this.pulse, this.isNew = false});

  @override
  Widget build(BuildContext context) {
    final tier = _tierFor(level);
    final r = radius;
    final ringGap = tier.width + 1.5;
    final size = (r + ringGap) * 2;
    final badgeSize = math.max(14.0, r * 0.78);

    Widget ring(double turn, double pulseValue, Widget child) {
      final glow = (tier.glow ? 0.35 : 0.0) + (isNew ? 0.45 * pulseValue : 0.0);
      return Transform.scale(
        scale: isNew ? 1 + 0.06 * pulseValue : 1,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: glow > 0 ? [BoxShadow(color: tier.ring.first.withValues(alpha: glow), blurRadius: 6 + 8 * glow, spreadRadius: 1)] : null,
          ),
          child: CustomPaint(
            painter: _RingPainter(colors: tier.ring, width: tier.width, turn: turn, sparkle: tier.sparkle),
            child: Center(child: child),
          ),
        ),
      );
    }

    final animated = spin != null || pulse != null;

    return SizedBox(
      width: size + badgeSize * 0.25,
      height: size + badgeSize * 0.25,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          if (animated)
            AnimatedBuilder(
              animation: Listenable.merge([?spin, ?pulse]),
              builder: (context, child) => ring(spin?.value ?? 0, pulse?.value ?? 0, child!),
              child: avatar,
            )
          else
            // A still frame in its own layer, so scrolling a feed doesn't repaint it.
            RepaintBoundary(child: ring(0.125, 0, avatar)),
          // The medal: level number (a crown icon at the top levels).
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: badgeSize,
              height: badgeSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: [tier.badge, Color.lerp(tier.badge, Colors.white, 0.35)!], begin: Alignment.topLeft, end: Alignment.bottomRight),
                border: Border.all(color: Colors.white, width: 1.2),
              ),
              alignment: Alignment.center,
              child: tier.icon != null && badgeSize >= 18
                  ? Icon(tier.icon, size: badgeSize * 0.7, color: tier.badgeText)
                  : Text('$level', style: TextStyle(fontSize: badgeSize * (level >= 100 ? 0.4 : level >= 10 ? 0.5 : 0.58), fontWeight: FontWeight.w900, color: tier.badgeText, height: 1)),
            ),
          ),
          if (isNew)
            Positioned(
              top: 0,
              right: badgeSize * 0.1,
              child: Container(
                width: math.max(8.0, r * 0.32),
                height: math.max(8.0, r * 0.32),
                decoration: BoxDecoration(color: const Color(0xFFEF4444), shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.2)),
              ),
            ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final List<Color> colors;
  final double width;
  final double turn;
  final bool sparkle;
  _RingPainter({required this.colors, required this.width, required this.turn, required this.sparkle});

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - width / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final angle = turn * 2 * math.pi;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..shader = SweepGradient(colors: [...colors, colors.first], transform: GradientRotation(angle)).createShader(rect);
    canvas.drawCircle(center, radius, paint);

    if (sparkle) {
      // A small spark travelling round the ring.
      final p = center + Offset(math.cos(angle), math.sin(angle)) * radius;
      canvas.drawCircle(p, width * 0.9, Paint()..color = Colors.white.withValues(alpha: 0.9));
      canvas.drawCircle(p, width * 1.8, Paint()..color = Colors.white.withValues(alpha: 0.25));
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.turn != turn || old.colors != colors;
}
