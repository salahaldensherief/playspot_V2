import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/widgets/notifications/game_hud_toast.dart';
import '../../../../art_core/app_strings.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/text/app_text.dart';
import '../../domain/entities/active_session.dart';

class StationInfo extends StatelessWidget {
  final ActiveSession session;
  const StationInfo({super.key, required this.session});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final stacked = MediaQuery.textScalerOf(context).scale(1) > 1.3;

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: colors.border),
        boxShadow: colors.cardShadow,
      ),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _stationIdentity(colors),
                SizedBox(height: 12.h),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: _bookingCode(context, colors),
                ),
              ],
            )
          : Row(
              children: [
                Expanded(child: _stationIdentity(colors)),
                SizedBox(width: 8.w),
                _bookingCode(context, colors),
              ],
            ),
    );
  }

  Widget _stationIdentity(PlaySpotColors colors) {
    return Row(
      children: [
        Container(
          padding: EdgeInsets.all(12.w),
          decoration: BoxDecoration(
            color: colors.accentSoft,
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(
              color: colors.accent.withValues(alpha: 0.25),
            ),
          ),
          child: Icon(
            Icons.sports_esports_rounded,
            color: colors.accent,
            size: 26.sp,
          ),
        ),
        SizedBox(width: 14.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              AppText(
                text: session.loungeName,
                fontSize: 16.sp,
                fontWeight: FontWeight.bold,
                color: colors.ink,
              ),
              SizedBox(height: 4.h),
              AppText(
                text: "${session.roomName} • ${session.deviceName}",
                fontSize: 13.sp,
                color: colors.inkSecondary,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _bookingCode(BuildContext context, PlaySpotColors colors) {
    final bookingCode = session.bookingId.length >= 6
        ? session.bookingId.substring(0, 6).toUpperCase()
        : session.bookingId.toUpperCase();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          Clipboard.setData(ClipboardData(text: session.bookingId));
          GameHudToast.show(
            context,
            AppStrings.bookingIdCopied.tr(),
            type: ToastType.info,
          );
        },
        borderRadius: BorderRadius.circular(10.r),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
          decoration: BoxDecoration(
            color: colors.accentSoft,
            borderRadius: BorderRadius.circular(10.r),
            border: Border.all(
              color: colors.accent.withValues(alpha: 0.3),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              AppText(
                text: AppStrings.station.tr(),
                fontSize: 10.sp,
                color: colors.inkSecondary,
                fontWeight: FontWeight.w500,
              ),
              SizedBox(height: 2.h),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.copy_rounded,
                    size: 12.sp,
                    color: colors.accent,
                  ),
                  SizedBox(width: 4.w),
                  AppText(
                    text: "#$bookingCode",
                    fontSize: 12.sp,
                    fontWeight: FontWeight.bold,
                    color: colors.accent,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
