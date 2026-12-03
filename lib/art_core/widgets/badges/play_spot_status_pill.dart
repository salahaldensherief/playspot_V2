import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../animations/play_spot_live_pulse.dart';
import '../text/app_text.dart';

/// Compact semantic status pill used across tournaments, bookings, and account.
class PlaySpotStatusPill extends StatelessWidget {
  final String label;
  final Color foregroundColor;
  final Color backgroundColor;
  final Color? borderColor;
  final IconData? icon;
  final IconData? trailingIcon;
  final bool showDot;
  final double fontSize;

  const PlaySpotStatusPill({
    super.key,
    required this.label,
    required this.foregroundColor,
    required this.backgroundColor,
    this.borderColor,
    this.icon,
    this.trailingIcon,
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
            PlaySpotLivePulse(color: foregroundColor, size: 6.w),
            SizedBox(width: 4.w),
          ] else if (icon != null) ...[
            Icon(icon, size: 12.sp, color: foregroundColor),
            SizedBox(width: 4.w),
          ],
          Flexible(
            child: AppText(
              text: label,
              fontSize: fontSize.sp,
              fontWeight: FontWeight.w700,
              color: foregroundColor,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (trailingIcon != null) ...[
            SizedBox(width: 4.w),
            Icon(trailingIcon, size: 13.sp, color: foregroundColor),
          ],
        ],
      ),
    );
  }
}
