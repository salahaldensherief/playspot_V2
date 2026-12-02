import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:playspot/art_core/assets_manager.dart';
import '../../theme/play_spot_theme.dart';

/// PlaySpot elevated original brand logo (`PlaySp[Joystick]t`).
///
/// Faithfully preserves the signature Orbitron `PlaySp` + Arcade Joystick `o` + `t`
/// identity while upgrading the joystick glyph to a razor-sharp geometric vector SVG
/// and adding optional lightweight tilt animation and squircle emblem presentation.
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
  late final Animation<double> _tilt;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _tilt = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 0.08), weight: 1),
      TweenSequenceItem(tween: Tween(begin: 0.08, end: -0.08), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -0.08, end: 0.0), weight: 1),
    ]).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine),
    );
    if (widget.animate) {
      _controller.repeat(reverse: false);
    }
  }

  @override
  void didUpdateWidget(LogoWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate && !oldWidget.animate) {
      _controller.repeat();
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

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final effectiveFontSize = widget.fontSize ?? 24.sp;
    final primaryInk = widget.textColor ?? widget.color ?? colors.ink;

    // Compact App/Auth Squircle Emblem featuring the signature PlaySpot Joystick
    if (!widget.showWordmark) {
      final badgeSize = widget.width ?? 60.w;
      return _buildJoystickSquircle(badgeSize, colors);
    }

    final joystickSize = effectiveFontSize * 1.12;
    final joystick = _buildAnimatedJoystick(joystickSize);

    final wordmark = Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            'PlaySp',
            style: TextStyle(
              fontFamily: 'Orbitron',
              fontSize: effectiveFontSize,
              fontWeight: FontWeight.w700,
              color: primaryInk,
              letterSpacing: 0.6,
              height: 1.0,
            ),
          ),
          SizedBox(width: (effectiveFontSize * 0.06).clamp(1.5, 4.0)),
          Transform.translate(
            offset: Offset(0, -(effectiveFontSize * 0.07)),
            child: joystick,
          ),
          SizedBox(width: (effectiveFontSize * 0.05).clamp(1.0, 3.5)),
          Text(
            't',
            style: TextStyle(
              fontFamily: 'Orbitron',
              fontSize: effectiveFontSize,
              fontWeight: FontWeight.w700,
              color: primaryInk,
              letterSpacing: 0.6,
              height: 1.0,
            ),
          ),
        ],
      ),
    );

    if (widget.vertical) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildJoystickSquircle(widget.width ?? 82.w, colors),
          SizedBox(height: 16.h),
          wordmark,
        ],
      );
    }

    return wordmark;
  }

  Widget _buildAnimatedJoystick(double size) {
    final iconTint = widget.iconColor;
    final svg = SvgPicture.asset(
      AssetsManager.joystickProIcon,
      width: size,
      height: size,
      colorFilter: iconTint != null
          ? ColorFilter.mode(iconTint, BlendMode.srcIn)
          : null,
    );
    if (!widget.animate) return svg;
    return AnimatedBuilder(
      animation: _tilt,
      builder: (context, child) => Transform.rotate(
        angle: _tilt.value,
        alignment: Alignment.bottomCenter,
        child: child,
      ),
      child: svg,
    );
  }

  Widget _buildJoystickSquircle(double size, PlaySpotColors colors) {
    final radius = size * 0.28;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1E3A8A), Color(0xFF0F172A), Color(0xFF090D16)],
        ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: const Color(0xFF38BDF8).withValues(alpha: 0.35),
          width: 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: colors.accent.withValues(alpha: colors.isDark ? 0.34 : 0.24),
            blurRadius: size * 0.32,
            offset: Offset(0, size * 0.12),
          ),
        ],
      ),
      child: _buildAnimatedJoystick(size * 0.62),
    );
  }
}
