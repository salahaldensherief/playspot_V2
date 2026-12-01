import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../text/app_text.dart';

/// Compact semantic status pill used across tournaments, bookings, and account.
class PlaySpotStatusPill extends StatelessWidget {
  final String label;
  final Color foregroundColor;
  final Color backgroundColor;
  final Color? borderColor;
  final IconData? icon;
  final bool showDot;
  final double fontSize;

  const PlaySpotStatusPill({
    super.key,
    required this.label,
    required this.foregroundColor,
    required this.backgroundColor,
    this.borderColor,
    this.icon,
    this.showDot = false,
    this.fontSize = 11,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsetsDirectional.symmetric(horizontal: 10.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999.r),
        border: Border.all(
          color: borderColor ?? foregroundColor.withValues(alpha: 0.28),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6.w,
              height: 6.w,
              decoration: BoxDecoration(
                color: foregroundColor,
                shape: BoxShape.circle,
              ),
            ),
            SizedBox(width: 5.w),
          ] else if (icon != null) ...[
            Icon(icon, size: 12.sp, color: foregroundColor),
            SizedBox(width: 4.w),
          ],
          AppText(
            text: label,
            fontSize: fontSize.sp,
            fontWeight: FontWeight.w700,
            color: foregroundColor,
            maxLines: 1,
          ),
        ],
      ),
    );
  }
}
