import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../theme/play_spot_theme.dart';
import '../animations/play_spot_pressable.dart';
import '../text/app_text.dart';

/// Selectable filter chip aligned with the PlaySpot Minimal Modern design system.
class PlaySpotFilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  const PlaySpotFilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return PlaySpotPressable(
      pressedScale: 0.95,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999.r),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            constraints: BoxConstraints(minHeight: 36.h),
            padding: EdgeInsetsDirectional.symmetric(
              horizontal: 14.w,
              vertical: 8.h,
            ),
            decoration: BoxDecoration(
              color: selected ? colors.accent : colors.surface,
              borderRadius: BorderRadius.circular(999.r),
              border: Border.all(
                color: selected ? colors.accent : colors.border,
              ),
              boxShadow: selected ? colors.accentButtonShadow : const [],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(
                    icon,
                    size: 14.sp,
                    color: selected ? colors.onAccent : colors.inkSecondary,
                  ),
                  SizedBox(width: 6.w),
                ],
                AppText(
                  text: label,
                  fontSize: 12.5.sp,
                  fontWeight: FontWeight.w700,
                  color: selected ? colors.onAccent : colors.inkSecondary,
                  maxLines: 1,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
