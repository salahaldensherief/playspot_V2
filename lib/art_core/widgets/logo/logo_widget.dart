import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/assets_manager.dart';
import '../../theme/play_spot_theme.dart';

/// PlaySpot flagship brand emblem + wordmark widget.
///
/// Renders the bespoke PlaySpot obsidian-cobalt pin emblem with optional
/// lightweight breathing scale micro-animation and clean geometric wordmark.
class LogoWidget extends StatefulWidget {
  final double? width;
  final double? height;
  final double? fontSize;
  final Color? color;
  final Color? textColor;
  final Color? iconColor;
  final bool animate;
  final bool showWordmark;
  final bool vertical;

  const LogoWidget({
    super.key,
    this.width,
    this.height,
    this.fontSize,
    this.color,
    this.textColor,
    this.iconColor,
    this.animate = false,
    this.showWordmark = true,
    this.vertical = false,
  });

  @override
  State<LogoWidget> createState() => _LogoWidgetState();
}

class _LogoWidgetState extends State<LogoWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _pulse;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _pulse = Tween<double>(begin: 0.96, end: 1.04).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine),
    );
    if (widget.animate) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(LogoWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate && !oldWidget.animate) {
      _controller.repeat(reverse: true);
    } else if (!widget.animate && oldWidget.animate) {
      _controller.stop();
      _controller.value = 0.5;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final effectiveFontSize = widget.fontSize ?? 22.sp;
    final emblemSize = widget.width ?? (effectiveFontSize * 1.48);
    final primaryInk = widget.textColor ?? widget.color ?? colors.ink;
    final accentInk = widget.iconColor ?? colors.accent;

    final emblem = _buildEmblem(emblemSize, colors);
    final animatedEmblem = widget.animate
        ? AnimatedBuilder(
            animation: _pulse,
            builder: (context, child) =>
                Transform.scale(scale: _pulse.value, child: child),
            child: emblem,
          )
        : emblem;

    if (!widget.showWordmark) return animatedEmblem;

    final wordmark = RichText(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        style: TextStyle(
          fontSize: effectiveFontSize,
          fontWeight: FontWeight.w900,
          letterSpacing: -0.5,
          height: 1.05,
        ),
        children: [
          TextSpan(
            text: 'Play',
            style: TextStyle(color: primaryInk),
          ),
          TextSpan(
            text: 'Spot',
            style: TextStyle(color: accentInk),
          ),
        ],
      ),
    );

    if (widget.vertical) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          animatedEmblem,
          SizedBox(height: 14.h),
          wordmark,
        ],
      );
    }

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          animatedEmblem,
          SizedBox(width: 9.w),
          wordmark,
        ],
      ),
    );
  }

  Widget _buildEmblem(double size, PlaySpotColors colors) {
    final radius = size * 0.28;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: colors.accent.withValues(alpha: colors.isDark ? 0.35 : 0.22),
            blurRadius: size * 0.32,
            offset: Offset(0, size * 0.12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Transform.scale(
          scale: 1.82,
          child: Image.asset(
            AssetsManager.brandLogoMark,
            fit: BoxFit.cover,
          ),
        ),
      ),
    );
  }
}
