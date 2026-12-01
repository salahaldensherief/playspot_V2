import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../theme/play_spot_theme.dart';

class GlassContainer extends StatelessWidget {
  final Widget child;
  final double? width;
  final double? height;
  final double borderRadius;
  final double blur;
  final double borderOpacity;
  final Color? color;
  final Color? borderColor;
  final bool useBorderColorForGradient;
  final List<BoxShadow>? shadow;
  final EdgeInsetsGeometry? padding;

  const GlassContainer({
    super.key,
    required this.child,
    this.width,
    this.height,
    this.borderRadius = 20,
    this.blur = 12,
    this.borderOpacity = 0.08,
    this.color,
    this.borderColor,
    this.useBorderColorForGradient = true,
    this.shadow,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);

    // On Light Mode canvas (when no explicit dark overlay color is passed),
    // render a crisp elevated surface card instead of invisible white-on-white
    // translucent glass.
    if (!colors.isDark && color == null) {
      return Container(
        width: width,
        height: height,
        padding: padding,
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(borderRadius.r),
          border: Border.all(
            color: borderColor ?? colors.border,
            width: 1.0,
          ),
          boxShadow: shadow ?? colors.cardShadow,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(borderRadius.r),
          child: child,
        ),
      );
    }

    final gradientBaseColor = useBorderColorForGradient
        ? (borderColor ?? Colors.white)
        : Colors.white;

    return Container(
      width: width,
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius.r),
        boxShadow: shadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius.r),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Container(
            decoration: BoxDecoration(
              color: color ?? Colors.white.withAlpha((255 * 0.03).round()),
              borderRadius: BorderRadius.circular(borderRadius.r),
              border: Border.all(
                color:
                    borderColor ??
                    Colors.white.withAlpha((255 * borderOpacity).round()),
                width: 1.0,
              ),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  gradientBaseColor.withAlpha(
                    (255 * (borderOpacity + 0.02)).round(),
                  ),
                  gradientBaseColor.withAlpha((255 * 0.01).round()),
                ],
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
