import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/text/app_text.dart';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:playspot/art_core/app_strings.dart';

class TimerWidget extends StatelessWidget {
  final Duration remaining;
  final double progress;
  final Color statusColor;
  final String? labelOverride;

  const TimerWidget({
    super.key,
    required this.remaining,
    required this.progress,
    required this.statusColor,
    this.labelOverride,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    // The label communicates overtime. Signed remainder components render as
    // multiple minus signs and reorder in RTL; the clock is always a magnitude.
    final displayed = remaining.abs();
    final hours = displayed.inHours;
    final minutes = displayed.inMinutes.remainder(60);
    final seconds = displayed.inSeconds.remainder(60);

    final timeStr =
        "${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}";

    final label =
        labelOverride ??
        (remaining.isNegative
            ? AppStrings.overtime.tr().toUpperCase()
            : AppStrings.remaining.tr().toUpperCase());

    return Center(
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Decorative glow behind indicator
          Container(
            width: 210.w,
            height: 210.w,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.isDark ? Colors.transparent : colors.surface,
              boxShadow: [
                BoxShadow(
                  color: statusColor.withValues(
                    alpha: colors.isDark ? 0.15 : 0.12,
                  ),
                  blurRadius: 28,
                  spreadRadius: 4,
                ),
              ],
            ),
          ),
          SizedBox(
            width: 220.w,
            height: 220.w,
            child: CircularProgressIndicator(
              value: progress,
              strokeWidth: 12.w,
              backgroundColor: colors.isDark
                  ? colors.surfaceRaised
                  : colors.surfaceSunken,
              valueColor: AlwaysStoppedAnimation<Color>(statusColor),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppText(
                text: timeStr,
                textDirection: TextDirection.ltr,
                fontSize: 32.sp,
                fontWeight: FontWeight.bold,
                color: colors.ink,
              ),
              SizedBox(height: 8.h),
              AppText(
                text: label,
                fontSize: 12.sp,
                fontWeight: FontWeight.w600,
                color: remaining.isNegative
                    ? colors.danger
                    : colors.inkSecondary,
                letterSpacing: 2,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
