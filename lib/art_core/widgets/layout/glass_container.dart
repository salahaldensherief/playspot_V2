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
    this.borderRadius = 18,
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
    final radius = BorderRadius.circular(borderRadius.r);
    return Container(
      width: width,
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? colors.surface,
        borderRadius: radius,
        border: Border.all(
          color: borderColor ?? colors.border,
          width: 1.0,
        ),
        boxShadow: shadow ?? colors.cardShadow,
      ),
      child: ClipRRect(borderRadius: radius, child: child),
    );
  }
}
