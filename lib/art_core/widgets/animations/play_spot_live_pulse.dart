import 'package:flutter/material.dart';

/// Ultra-lightweight breathing live-status indicator dot for ACTIVE / LIVE pills.
class PlaySpotLivePulse extends StatefulWidget {
  final Color color;
  final double size;

  const PlaySpotLivePulse({
    super.key,
    required this.color,
    this.size = 7,
  });

  @override
  State<PlaySpotLivePulse> createState() => _PlaySpotLivePulseState();
}

class _PlaySpotLivePulseState extends State<PlaySpotLivePulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _ringScale;
  late final Animation<double> _ringOpacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
    _ringScale = Tween<double>(begin: 1.0, end: 2.2).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
    _ringOpacity = Tween<double>(begin: 0.55, end: 0.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: widget.size * 1.9,
        height: widget.size * 1.9,
        child: Center(
          child: Stack(
            alignment: Alignment.center,
            children: [
              AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  return Transform.scale(
                    scale: _ringScale.value,
                    child: Container(
                      width: widget.size,
                      height: widget.size,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: widget.color.withValues(
                          alpha: _ringOpacity.value,
                        ),
                      ),
                    ),
                  );
                },
              ),
              Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
