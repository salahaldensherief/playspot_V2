import 'package:flutter/material.dart';

/// Lightweight one-shot fade + gentle vertical slide-in entrance animation.
///
/// Uses [TweenAnimationBuilder] (no [AnimationController] allocation) so lists
/// and cards stay silky 60fps on mid-range mobile devices and web.
class PlaySpotEntrance extends StatelessWidget {
  final Widget child;
  final Duration duration;
  final double offsetY;
  final int index;

  const PlaySpotEntrance({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 320),
    this.offsetY = 14,
    this.index = 0,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveMs = (duration.inMilliseconds + (index.clamp(0, 6) * 45));
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: effectiveMs),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, value, builtChild) {
        return Opacity(
          opacity: value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1.0 - value) * offsetY),
            child: builtChild,
          ),
        );
      },
    );
  }
}
