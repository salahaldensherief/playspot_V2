import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../../art_core/app_strings.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/text/app_text.dart';
import '../../../../art_core/widgets/time/deadline_countdown.dart';

class MatchCountdownTimer extends StatelessWidget {
  final DateTime deadline;
  final VoidCallback? onExpired;

  const MatchCountdownTimer({
    super.key,
    required this.deadline,
    this.onExpired,
  });

  @override
  Widget build(BuildContext context) => DeadlineCountdown(
    deadline: deadline,
    onExpired: onExpired,
    builder: _buildRemaining,
  );

  Widget _buildRemaining(BuildContext context, Duration remaining) {
    final colors = PlaySpotColors.of(context);
    final minutes = remaining.inMinutes
        .remainder(60)
        .toString()
        .padLeft(2, '0');
    final seconds = remaining.inSeconds
        .remainder(60)
        .toString()
        .padLeft(2, '0');

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: colors.warningSoft,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(
          color: colors.warning.withValues(alpha: 0.4),
          width: 1.2,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            TablerIcons.clock_hour_4,
            color: colors.warning,
            size: 20.sp,
          ),
          SizedBox(width: 8.w),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              AppText(
                text: AppStrings.autoApprovalTimer.tr(),
                color: colors.warning,
                fontSize: 11.sp,
                fontWeight: FontWeight.w600,
              ),
              AppText(
                text: '$minutes:$seconds',
                color: colors.warning,
                fontSize: 16.sp,
                fontWeight: FontWeight.w800,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
