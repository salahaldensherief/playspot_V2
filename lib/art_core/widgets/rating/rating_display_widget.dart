import 'package:flutter/material.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';

/// Read-only rating display widget supporting full, half, and empty stars.
class RatingDisplayWidget extends StatelessWidget {
  final double rating;
  final int maxRating;
  final double starSize;
  final double spacing;
  final Color? filledColor;
  final Color? unfilledColor;
  final bool useExactFill;

  const RatingDisplayWidget({
    super.key,
    required this.rating,
    this.maxRating = 5,
    this.starSize = 16,
    this.spacing = 2,
    this.filledColor,
    this.unfilledColor,
    this.useExactFill = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final effectiveFilledColor = filledColor ?? colors.warning;
    final effectiveUnfilledColor = unfilledColor ?? colors.borderStrong;
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(maxRating, (index) {
        final diff = rating - index;
        Widget starWidget;

        if (useExactFill) {
          final fillFraction = diff.clamp(0.0, 1.0);
          starWidget = Stack(
            children: [
              Icon(
                Icons.star_rounded,
                size: starSize,
                color: effectiveUnfilledColor,
              ),
              if (fillFraction > 0)
                ClipRect(
                  child: Align(
                    alignment: isRtl
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    widthFactor: fillFraction,
                    child: Icon(
                      Icons.star_rounded,
                      size: starSize,
                      color: effectiveFilledColor,
                    ),
                  ),
                ),
            ],
          );
        } else {
          // Conditional icon rendering: full, half, empty
          if (diff >= 0.75) {
            starWidget = Icon(
              Icons.star_rounded,
              size: starSize,
              color: effectiveFilledColor,
            );
          } else if (diff >= 0.25) {
            final halfIcon = Icon(
              Icons.star_half_rounded,
              size: starSize,
              color: effectiveFilledColor,
            );
            starWidget = isRtl
                ? Transform.scale(scaleX: -1.0, child: halfIcon)
                : halfIcon;
          } else {
            starWidget = Icon(
              Icons.star_rounded,
              size: starSize,
              color: effectiveUnfilledColor,
            );
          }
        }

        if (index < maxRating - 1 && spacing > 0) {
          return Padding(
            padding: EdgeInsetsDirectional.only(end: spacing),
            child: starWidget,
          );
        }

        return starWidget;
      }),
    );
  }
}
