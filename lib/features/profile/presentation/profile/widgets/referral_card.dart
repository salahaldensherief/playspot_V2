import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/utils/app_logger.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/notifications/game_hud_toast.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:share_plus/share_plus.dart';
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
        final statsCode = stats?.referralCode ?? '';
        final referralCode = statsCode.isNotEmpty
            ? statsCode
            : (user?.referralCode ?? 'PLAYSPOT');
        final invitedCount = stats?.invitedUsersCount ?? 0;
        final pointsEarned = stats?.referralPointsEarned ?? 0;

        final colors = PlaySpotColors.of(context);

        return Container(
          padding: EdgeInsets.all(15.w),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(18.r),
            border: Border.all(color: colors.border),
            boxShadow: colors.cardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Editorial Header
              Row(
                children: [
                  Container(
                    width: 42.w,
                    height: 42.w,
                    decoration: BoxDecoration(
                      color: colors.accentSoft,
                      borderRadius: BorderRadius.circular(13.r),
                    ),
                    child: Icon(
                      Icons.card_giftcard_rounded,
                      color: colors.accent,
                      size: 21.sp,
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText(
                          text: AppStrings.inviteFriends.tr(),
                          fontSize: 16.5.sp,
                          fontWeight: FontWeight.w800,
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

              SizedBox(height: 10.h),

              AppText(
                text: AppStrings.referralSubtitle.tr(),
                fontSize: 12.5.sp,
                color: colors.inkSecondary,
                height: 1.45,
                maxLines: 3,
              ),

              SizedBox(height: 14.h),

              // Unified Single Two-Column Stats Strip (Calm, Balanced, Zero Border Clash)
              Container(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
                decoration: BoxDecoration(
                  color: colors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(14.r),
                  border: Border.all(color: colors.border),
                ),
                child: IntrinsicHeight(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            AppText(
                              text: invitedCount.toString(),
                              fontSize: 19.sp,
                              fontWeight: FontWeight.w800,
                              color: colors.ink,
                            ),
                            SizedBox(height: 2.h),
                            AppText(
                              text: AppStrings.invitedUsers.tr(),
                              fontSize: 11.sp,
                              color: colors.inkSecondary,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      VerticalDivider(
                        width: 20.w,
                        thickness: 1,
                        color: colors.borderStrong,
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            AppText(
                              text: '+$pointsEarned',
                              fontSize: 19.sp,
                              fontWeight: FontWeight.w800,
                              color: colors.accent,
                            ),
                            SizedBox(height: 2.h),
                            AppText(
                              text: AppStrings.pointsEarnedFromReferrals.tr(),
                              fontSize: 11.sp,
                              color: colors.inkSecondary,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              SizedBox(height: 12.h),

              // Sleek Ticket Code Pill with Integrated Copy Action
              Container(
                padding: EdgeInsetsDirectional.fromSTEB(14.w, 6.h, 6.w, 6.h),
                decoration: BoxDecoration(
                  color: colors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(14.r),
                  border: Border.all(
                    color: colors.accent.withValues(
                      alpha: colors.isDark ? 0.3 : 0.22,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      TablerIcons.ticket,
                      color: colors.accent,
                      size: 18.sp,
                    ),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: AppText(
                        text: referralCode,
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.8,
                        color: colors.ink,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    SizedBox(width: 8.w),
                    InkWell(
                      onTap: () => _copyCode(context, referralCode),
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        alignment: Alignment.center,
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 12.w,
                            vertical: 8.h,
                          ),
                          decoration: BoxDecoration(
                            color: colors.isDark ? colors.accent : colors.ink,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                TablerIcons.copy,
                                color: Colors.white,
                                size: 14.sp,
                              ),
                              SizedBox(width: 5.w),
                              AppText(
                                text: AppStrings.copyCode.tr(),
                                fontSize: 11.5.sp,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(height: 14.h),

              // Primary Pill Share CTA
              AppButton(
                buttonConfig: ButtonConfig(
                  height: 48.h,
                  borderRadius: 999,
                  gradient: colors.primaryGradient,
                  textStyle: TextStyle(
                    color: colors.onAccent,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                content: ButtonContent(
                  label: AppStrings.shareLink.tr(),
                  icon: Icon(
                    TablerIcons.share,
                    color: colors.onAccent,
                    size: 17.sp,
                  ),
                ),
                behavior: ButtonBehavior.tap(
                  onTap: () => _shareReferralLink(context, referralCode),
                ),
              ),
            ],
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
      AppLogger.debug(' [Referral] Share error: $e');
      if (context.mounted) {
        _copyCode(context, code);
      }
    }
  }
}
