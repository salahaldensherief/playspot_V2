import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';

class RoomDetailChip extends StatelessWidget {
  final String label;
  final Color themeColor;
  const RoomDetailChip({
    super.key,
    required this.label,
    required this.themeColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final effectiveAccent = colors.isDark ? themeColor : colors.accent;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
      decoration: BoxDecoration(
        color: colors.isDark
            ? Colors.white.withValues(alpha: 0.03)
            : colors.surfaceSunken,
        borderRadius: BorderRadius.circular(6.r),
        border: Border.all(
          color: colors.isDark
              ? effectiveAccent.withValues(alpha: 0.15)
              : colors.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.check_circle,
            size: 14,
            color: colors.isDark
                ? effectiveAccent.withValues(alpha: 0.6)
                : effectiveAccent,
          ),
          6.horizontalSpace,
          Flexible(
            child: AppText(
              text: label,
              fontSize: 12,
              color: colors.isDark ? Colors.white70 : colors.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
