import 'package:flutter/material.dart';

/// Lightweight tactile press-scale micro-interaction for cards, pills & buttons.
///
/// Gently compresses to [pressedScale] on pointer-down using [AnimatedScale]
/// without blocking child [InkWell] or [GestureDetector] callbacks.
class PlaySpotPressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  final Duration duration;
  final bool enabled;

  const PlaySpotPressable({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.975,
    this.duration = const Duration(milliseconds: 110),
    this.enabled = true,
  });

  @override
  State<PlaySpotPressable> createState() => _PlaySpotPressableState();
}

class _PlaySpotPressableState extends State<PlaySpotPressable> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (!widget.enabled || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: widget.duration,
        curve: Curves.easeOutCubic,
        child: widget.onTap != null
            ? GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onTap,
                child: widget.child,
              )
            : widget.child,
      ),
    );
  }
}
