import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../theme/play_spot_theme.dart';
import '../animations/play_spot_pressable.dart';

/// Standard PlaySpot elevated surface card.
///
/// Adapts automatically to Light Mode (crisp white surface, hairline border,
/// soft shadow) and Obsidian Dark Mode (elevated slate surface, subtle border).
class PlaySpotSurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final Color? backgroundColor;
  final Color? borderColor;
  final double borderWidth;
  final VoidCallback? onTap;
  final bool elevated;

  const PlaySpotSurfaceCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.borderRadius = 18,
    this.backgroundColor,
    this.borderColor,
    this.borderWidth = 1,
    this.onTap,
    this.elevated = true,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final radius = BorderRadius.circular(borderRadius.r);
    final decoration = BoxDecoration(
      color: backgroundColor ?? colors.surface,
      borderRadius: radius,
      border: Border.all(
        color: borderColor ?? colors.border,
        width: borderWidth,
      ),
      boxShadow: elevated ? colors.cardShadow : const [],
    );

    Widget content = Container(
      margin: margin,
      padding: padding,
      decoration: decoration,
      child: child,
    );

    if (onTap != null) {
      content = PlaySpotPressable(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: content,
          ),
        ),
      );
    }

    return content;
  }
}
