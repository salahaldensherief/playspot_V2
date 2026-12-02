import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/assets_manager.dart';
import '../../theme/play_spot_theme.dart';

/// PlaySpot studio-grade brand identity lockup (`PlaySp[Joystick]t`).
///
/// Renders the bespoke high-resolution transparent wordmark lockup
/// (`playspot_logo_light_pro.png` on light surfaces, `playspot_logo_dark_pro.png`
/// on dark/obsidian surfaces) and the precision-matched obsidian joystick
/// squircle app emblem (`playspot_icon_pro.png`), with optional subtle
/// 60fps breathing motion for splash/hero presentation.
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
    _pulse = Tween<double>(begin: 1.0, end: 1.035).animate(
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

  bool _useDarkWordmark(PlaySpotColors colors) {
    final override = widget.textColor ?? widget.color;
    if (override != null) {
      return override.computeLuminance() > 0.5;
    }
    return colors.isDark;
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final useDarkWordmark = _useDarkWordmark(colors);

    // Compact App/Auth Squircle Emblem featuring the luminous PlaySpot Joystick
    if (!widget.showWordmark) {
      final badgeSize = widget.width ?? 60.w;
      return _wrapPulse(_buildAppIconSquircle(badgeSize, colors));
    }

    final effectiveFontSize = widget.fontSize ?? 26.sp;
    final wordmarkHeight = widget.height ?? (effectiveFontSize * 1.55);
    final wordmarkAsset = useDarkWordmark
        ? AssetsManager.logoWordmarkDarkPro
        : AssetsManager.logoWordmarkLightPro;

    final wordmark = Image.asset(
      wordmarkAsset,
      height: wordmarkHeight,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
    );

    if (widget.vertical) {
      final iconSize = widget.width ?? 86.w;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _wrapPulse(_buildAppIconSquircle(iconSize, colors)),
          SizedBox(height: 18.h),
          wordmark,
        ],
      );
    }

    return _wrapPulse(wordmark);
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
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: const Color(0xFF38BDF8).withValues(alpha: 0.28),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: colors.accent.withValues(alpha: colors.isDark ? 0.34 : 0.22),
            blurRadius: size * 0.30,
            offset: Offset(0, size * 0.12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius - 1),
        child: Image.asset(
          AssetsManager.appIconPro,
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
        ),
      ),
    );
  }
}
