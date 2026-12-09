import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:playspot/art_core/assets_manager.dart';
import '../../theme/play_spot_theme.dart';

/// PlaySpot F2 Architectural Brand Identity (`P` + Negative-Space Play + Indigo Pixel).
///
/// Renders as an infinite-resolution pure 2D flat vector SVG mark paired with
/// clean architectural wordmark typography, automatically adapting between
/// Light Mode (`#11121A` + `#4F46E5`) and Midnight Obsidian Dark Mode
/// (`#F5F6FA` + `#818CF8`).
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
      duration: const Duration(milliseconds: 2200),
    );
    _pulse = Tween<double>(begin: 1.0, end: 1.03).animate(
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
      _controller.reset();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _useDarkMark(PlaySpotColors colors) {
    final override = widget.textColor ?? widget.color;
    if (override != null) {
      return override.computeLuminance() > 0.5;
    }
    return colors.isDark;
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final useDarkMark = _useDarkMark(colors);
    final primaryInk =
        widget.textColor ??
        widget.color ??
        (useDarkMark ? const Color(0xFFF5F6FA) : colors.ink);

    // Standalone App Icon Squircle (Auth / Compact Emblem)
    if (!widget.showWordmark) {
      final badgeSize = widget.width ?? 60.w;
      return _wrapPulse(_buildAppIconSquircle(badgeSize, colors));
    }

    final effectiveFontSize = widget.fontSize ?? 22.sp;
    final markSize = effectiveFontSize * 1.45;
    final markAsset = useDarkMark
        ? AssetsManager.logoMarkF2Dark
        : AssetsManager.logoMarkF2Light;

    final wordmarkText = Text(
      'PlaySpot',
      style: TextStyle(
        fontFamily: 'Orbitron',
        fontSize: effectiveFontSize,
        fontWeight: FontWeight.w800,
        color: primaryInk,
        letterSpacing: -0.5,
        height: 1.0,
      ),
    );

    if (widget.vertical) {
      final iconSize = widget.width ?? 84.w;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _wrapPulse(_buildAppIconSquircle(iconSize, colors)),
          SizedBox(height: 16.h),
          wordmarkText,
        ],
      );
    }

    return _wrapPulse(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SvgPicture.asset(
              markAsset,
              width: markSize,
              height: markSize,
              fit: BoxFit.contain,
            ),
            SizedBox(width: (effectiveFontSize * 0.28).clamp(5.0, 10.0)),
            wordmarkText,
          ],
        ),
      ),
    );
  }

  Widget _wrapPulse(Widget child) {
    if (!widget.animate) return child;
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, inner) =>
          Transform.scale(scale: _pulse.value, child: inner),
      child: child,
    );
  }

  Widget _buildAppIconSquircle(double size, PlaySpotColors colors) {
    final radius = size * 0.26;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF0D0E14),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: colors.isDark
              ? const Color(0xFF2E3247)
              : const Color(0xFF1F2233),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(
              0xFF0D0E14,
            ).withValues(alpha: colors.isDark ? 0.45 : 0.18),
            blurRadius: size * 0.26,
            offset: Offset(0, size * 0.10),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: SvgPicture.asset(
        AssetsManager.logoMarkF2Dark,
        width: size * 0.62,
        height: size * 0.62,
        fit: BoxFit.contain,
      ),
    );
  }
}
