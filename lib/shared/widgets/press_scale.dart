import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Shrinks its child a little while a finger is down and springs it back on
/// release, with a light haptic tap, so a big call-to-action visibly reacts
/// before the next screen opens (owner, 12 Dec 2026: the Nikah "Create
/// profile" button felt dead). The child's own onPressed still does the work.
class PressScale extends StatefulWidget {
  final Widget child;
  final double pressedScale;

  const PressScale({super.key, required this.child, this.pressedScale = 0.94});

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool down) {
    if (_down == down) return;
    setState(() => _down = down);
    if (down) HapticFeedback.lightImpact();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? widget.pressedScale : 1,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}
