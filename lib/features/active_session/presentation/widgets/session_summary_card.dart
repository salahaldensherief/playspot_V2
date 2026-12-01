import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/art_core/theme/play_spot_icons.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/badges/play_spot_status_pill.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/cards/play_spot_surface_card.dart';
import 'package:playspot/art_core/widgets/svg_icon/play_spot_svg_icon.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';

import '../../domain/entities/active_session.dart';
import 'billing_breakdown.dart';

class SessionSummaryCard extends StatelessWidget {
  final ActiveSession session;
  final VoidCallback onRateExperience;

  const SessionSummaryCard({
    super.key,
    required this.session,
    required this.onRateExperience,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 24.h),
      child: Column(
        children: [
          Container(
            padding: EdgeInsets.all(20.w),
            decoration: BoxDecoration(
              color: colors.successSoft,
              shape: BoxShape.circle,
              border: Border.all(
                color: colors.success.withValues(alpha: 0.35),
                width: 2,
              ),
            ),
            child: PlaySpotSvgIcon(
              PlaySpotIcons.gamepad,
              size: 56.sp,
            ),
          ),
          SizedBox(height: 16.h),
          AppText(
            text: AppStrings.sessionEndedTitle.tr(),
            fontSize: 22.sp,
            fontWeight: FontWeight.w900,
            color: colors.ink,
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 8.h),
          AppText(
            text: AppStrings.sessionEndedSubtitle.tr(),
            fontSize: 13.5.sp,
            color: colors.inkSecondary,
            textAlign: TextAlign.center,
          ),

          SizedBox(height: 24.h),

          PlaySpotSurfaceCard(
            padding: EdgeInsets.all(16.w),
            borderRadius: 18,
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    AppText(
                      text: AppStrings.sessionDetails.tr(),
                      fontSize: 14.sp,
                      fontWeight: FontWeight.bold,
                      color: colors.accent,
                    ),
                    PlaySpotStatusPill(
                      label: AppStrings.completed.tr(),
                      foregroundColor: colors.success,
                      backgroundColor: colors.successSoft,
                      fontSize: 11,
                    ),
                  ],
                ),
                SizedBox(height: 12.h),
                Divider(color: colors.border, height: 1),
                SizedBox(height: 12.h),
                Row(
                  children: [
                    Icon(
                      Icons.storefront_rounded,
                      size: 18.sp,
                      color: colors.inkMuted,
                    ),
                    SizedBox(width: 8.w),
                    AppText(
                      text: session.loungeName.isNotEmpty
                          ? session.loungeName
                          : AppStrings.playSpot,
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.bold,
                      color: colors.ink,
                    ),
                  ],
                ),
                SizedBox(height: 8.h),
                Row(
                  children: [
                    Icon(
                      Icons.videogame_asset_rounded,
                      size: 18.sp,
                      color: colors.inkMuted,
                    ),
                    SizedBox(width: 8.w),
                    AppText(
                      text: '${session.roomName} • ${session.deviceName}',
                      fontSize: 13.sp,
                      color: colors.inkSecondary,
                    ),
                  ],
                ),
                SizedBox(height: 8.h),
                Row(
                  children: [
                    Icon(
                      Icons.access_time_filled_rounded,
                      size: 18.sp,
                      color: colors.inkMuted,
                    ),
                    SizedBox(width: 8.w),
                    AppText(
                      text: '${AppStrings.totalPlayTime.tr()}: ',
                      fontSize: 13.sp,
                      color: colors.inkSecondary,
                    ),
                    AppText(
                      text: session.formattedPlayDuration,
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.bold,
                      color: colors.accent,
                    ),
                  ],
                ),
              ],
            ),
          ),

          SizedBox(height: 16.h),

          BillingBreakdownWidget(session: session),

          SizedBox(height: 24.h),

          Row(
            children: [
              Expanded(
                child: AppButton(
                  content: ButtonContent(
                    label: AppStrings.rateExperience.tr(),
                    icon: Icon(
                      Icons.star_rounded,
                      color: colors.gold,
                      size: 20,
                    ),
                  ),
                  behavior: ButtonBehavior.tap(
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      onRateExperience();
                    },
                  ),
                  buttonConfig: ButtonConfig(
                    height: 48.h,
                    gradient: colors.primaryGradient,
                    borderRadius: 14.r,
                  ),
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: AppButton(
                  content: ButtonContent(label: AppStrings.backToHome.tr()),
                  behavior: ButtonBehavior.tap(
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      context.goNamed(RouterKeys.home);
                    },
                  ),
                  buttonConfig: ButtonConfig(
                    height: 48.h,
                    backgroundColor: Colors.transparent,
                    borderColor: colors.borderStrong,
                    isOutlined: true,
                    borderRadius: 14.r,
                    textStyle: TextStyle(
                      color: colors.ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5.sp,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
