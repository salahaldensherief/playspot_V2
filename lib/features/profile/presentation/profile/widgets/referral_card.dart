import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:share_plus/share_plus.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/utils/app_logger.dart';
import 'package:playspot/art_core/theme/play_spot_icons.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/layout/glass_container.dart';
import 'package:playspot/art_core/widgets/notifications/game_hud_toast.dart';
import 'package:playspot/art_core/widgets/svg_icon/play_spot_svg_icon.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import '../profile_cubit.dart';
import '../profile_state.dart';

class ReferralCard extends StatelessWidget {
  const ReferralCard({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProfileCubit, ProfileState>(
      buildWhen: (previous, current) =>
          previous.user != current.user ||
          previous.referralStats != current.referralStats,
      builder: (context, state) {
        final user = state.user;
        final stats = state.referralStats;
        final referralCode = (stats?.referralCode.isNotEmpty ?? false)
            ? stats!.referralCode
            : (user?.referralCode ?? 'PLAYSPOT');
        final invitedCount = stats?.invitedUsersCount ?? 0;
        final pointsEarned = stats?.referralPointsEarned ?? 0;

        final colors = PlaySpotColors.of(context);

        return GlassContainer(
          borderRadius: 24.r,
          child: Container(
            padding: EdgeInsets.all(20.w),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24.r),
              border: Border.all(
                color: colors.secondaryAccent.withValues(
                  alpha: colors.isDark ? 0.3 : 0.2,
                ),
                width: 1.2,
              ),
              gradient: LinearGradient(
                colors: [
                  colors.secondaryAccent.withValues(
                    alpha: colors.isDark ? 0.15 : 0.06,
                  ),
                  colors.accent.withValues(
                    alpha: colors.isDark ? 0.08 : 0.03,
                  ),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(10.w),
                      decoration: BoxDecoration(
                        color: colors.secondaryAccentSoft,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: colors.secondaryAccent.withValues(alpha: 0.35),
                        ),
                      ),
                      child: PlaySpotSvgIcon(
                        PlaySpotIcons.loyaltyPass,
                        size: 26.sp,
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppText(
                            text: AppStrings.inviteFriends.tr(),
                            fontSize: 18.sp,
                            fontWeight: FontWeight.bold,
                            color: colors.ink,
                          ),
                          SizedBox(height: 2.h),
                          AppText(
                            text: AppStrings.yourReferralCode.tr(),
                            fontSize: 12.sp,
                            color: colors.inkSecondary,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 12.h),
                AppText(
                  text: AppStrings.referralSubtitle.tr(),
                  fontSize: 13.sp,
                  color: colors.inkSecondary,
                  height: 1.4,
                  maxLines: 5,
                ),
                SizedBox(height: 16.h),
                // Referral Stats Row
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 12.w,
                          vertical: 10.h,
                        ),
                        decoration: BoxDecoration(
                          color: colors.isDark
                              ? colors.surface.withValues(alpha: 0.8)
                              : colors.surface,
                          borderRadius: BorderRadius.circular(16.r),
                          border: Border.all(
                            color: colors.secondaryAccent.withValues(
                              alpha: colors.isDark ? 0.3 : 0.2,
                            ),
                          ),
                        ),
                        child: Column(
                          children: [
                            AppText(
                              text: invitedCount.toString(),
                              fontSize: 20.sp,
                              fontWeight: FontWeight.bold,
                              color: colors.accent,
                            ),
                            SizedBox(height: 4.h),
                            AppText(
                              text: AppStrings.invitedUsers.tr(),
                              fontSize: 11.sp,
                              color: colors.inkSecondary,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 12.w,
                          vertical: 10.h,
                        ),
                        decoration: BoxDecoration(
                          color: colors.isDark
                              ? colors.surface.withValues(alpha: 0.8)
                              : colors.surface,
                          borderRadius: BorderRadius.circular(16.r),
                          border: Border.all(
                            color: colors.warning.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Column(
                          children: [
                            AppText(
                              text: "+$pointsEarned",
                              fontSize: 20.sp,
                              fontWeight: FontWeight.bold,
                              color: colors.warning,
                            ),
                            SizedBox(height: 4.h),
                            AppText(
                              text: AppStrings.pointsEarnedFromReferrals.tr(),
                              fontSize: 11.sp,
                              color: colors.inkSecondary,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 16.h),
                // Referral Code Box
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(
                    horizontal: 14.w,
                    vertical: 12.h,
                  ),
                  decoration: BoxDecoration(
                    color: colors.isDark
                        ? colors.surface
                        : colors.surfaceSunken,
                    borderRadius: BorderRadius.circular(16.r),
                    border: Border.all(
                      color: colors.secondaryAccent.withValues(
                        alpha: colors.isDark ? 0.4 : 0.25,
                      ),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Icon(
                              TablerIcons.ticket,
                              color: colors.warning,
                              size: 20.sp,
                            ),
                            SizedBox(width: 8.w),
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: AlignmentDirectional.centerStart,
                                child: AppText(
                                  text: referralCode,
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.bold,
                                  color: colors.accent,
                                  letterSpacing: 1.1,
                                  maxLines: 1,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: 8.w),
                      InkWell(
                        onTap: () => _copyCode(context, referralCode),
                        borderRadius: BorderRadius.circular(8.r),
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 10.w,
                            vertical: 6.h,
                          ),
                          decoration: BoxDecoration(
                            color: colors.accentSoft,
                            borderRadius: BorderRadius.circular(8.r),
                            border: Border.all(
                              color: colors.accent.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                TablerIcons.copy,
                                color: colors.accent,
                                size: 14.sp,
                              ),
                              SizedBox(width: 4.w),
                              AppText(
                                text: AppStrings.copyCode.tr(),
                                fontSize: 12.sp,
                                fontWeight: FontWeight.bold,
                                color: colors.accent,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 16.h),
                // Share Link Button
                AppButton(
                  buttonConfig: ButtonConfig(
                    gradient: colors.primaryGradient,
                  ),
                  content: ButtonContent(
                    label: AppStrings.shareLink.tr(),
                    icon: Icon(
                      TablerIcons.share,
                      color: colors.onAccent,
                      size: 18.sp,
                    ),
                  ),
                  behavior: ButtonBehavior.tap(
                    onTap: () => _shareReferralLink(context, referralCode),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _copyCode(BuildContext context, String code) {
    Clipboard.setData(ClipboardData(text: code));
    GameHudToast.show(
      context,
      AppStrings.codeCopied.tr(),
      type: ToastType.success,
    );
  }

  Future<void> _shareReferralLink(BuildContext context, String code) async {
    final message = AppStrings.shareMessage.tr(args: [code]);
    try {
      await SharePlus.instance.share(ShareParams(text: message));
    } catch (e) {
      AppLogger.debug(" [Referral] Share error: $e");
      if (context.mounted) {
        _copyCode(context, code);
      }
    }
  }
}
