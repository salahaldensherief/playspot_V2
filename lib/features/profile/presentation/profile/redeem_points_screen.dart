import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/art_core/theme/play_spot_icons.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/back_button_widget.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/cards/play_spot_surface_card.dart';
import 'package:playspot/art_core/widgets/layout/app_dialog.dart';
import 'package:playspot/art_core/widgets/layout/app_loader.dart';
import 'package:playspot/art_core/widgets/layout/app_state_view.dart';
import 'package:playspot/art_core/widgets/layout/safe_bottom_spacer.dart';
import 'package:playspot/art_core/widgets/notifications/game_hud_toast.dart';
import 'package:playspot/art_core/widgets/svg_icon/play_spot_svg_icon.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/features/profile/data/models/claim_referral_result.dart';
import 'package:playspot/features/profile/data/models/redemption_option_model.dart';

import 'profile_cubit.dart';
import 'profile_state.dart';
import 'widgets/loyalty_level_card.dart';
import 'widgets/loyalty_missions_section.dart';
import 'widgets/referral_card.dart';

class RedeemPointsScreen extends StatelessWidget {
  const RedeemPointsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isArabic = context.locale.languageCode == 'ar';
    final colors = PlaySpotColors.of(context);
    return BlocListener<ProfileCubit, ProfileState>(
      listenWhen: (previous, current) => previous.status != current.status,
      listener: (context, state) {
        if (state.status == ProfileStatus.redeemSuccess) {
          final lastVoucher = state.myVouchers.isNotEmpty
              ? state.myVouchers.last
              : null;
          final code = lastVoucher?['code']?.toString() ?? '';

          AppDialog.show(
            context,
            type: AppDialogType.success,
            title: AppStrings.rewardRedeemed.tr(),
            description: AppStrings.rewardRedeemedDesc.tr(args: [code]),
            confirmText: AppStrings.continueText.tr(),
          );
        } else if (state.status == ProfileStatus.claimReferralResult &&
            state.claimResult != null) {
          final claimResult = state.claimResult;
          if (claimResult != null) {
            _handleClaimReferralResult(context, claimResult);
          }
        } else if (state.status == ProfileStatus.error &&
            (state.errorMessage?.isNotEmpty ?? false)) {
          GameHudToast.show(
            context,
            state.errorMessage ?? '',
            type: ToastType.error,
          );
        }
      },
      child: Scaffold(
        backgroundColor: colors.canvas,
        appBar: AppBar(
          backgroundColor: colors.canvas,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          leading: BackButtonWidget(
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.goNamed(RouterKeys.home);
              }
            },
          ),
          title: AppText(
            text: AppStrings.loyaltyDashboard.tr(),
            style: TextStyle(
              color: colors.ink,
              fontWeight: FontWeight.w800,
              fontSize: 18.sp,
            ),
          ),
        ),
        body: BlocBuilder<ProfileCubit, ProfileState>(
          buildWhen: (previous, current) =>
              previous.status != current.status ||
              previous.user != current.user ||
              previous.redemptionOptions != current.redemptionOptions ||
              previous.pointsBalance != current.pointsBalance,
          builder: (context, state) {
            if (state.status == ProfileStatus.loading && state.user == null) {
              return const Center(child: AppLoader(size: 50));
            }

            if (state.status == ProfileStatus.error && state.user == null) {
              return AppStateView.error(
                title: state.errorMessage ?? AppStrings.somethingWentWrong.tr(),
                onRetry: () => context.read<ProfileCubit>().getUserData(),
              );
            }

            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 20.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const LoyaltyLevelCard(),
                  SizedBox(height: 14.h),

                  const ReferralCard(),
                  SizedBox(height: 16.h),

                  const LoyaltyMissionsSection(),
                  SizedBox(height: 16.h),

                  AppText(
                    text: AppStrings.redeemPoints.tr(),
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w800,
                    color: colors.ink,
                  ),
                  SizedBox(height: 10.h),

                  if (state.redemptionOptions.isEmpty)
                    Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 20.h),
                        child: AppText(
                          text: AppStrings.noRewardsAvailable.tr(),
                          color: colors.inkSecondary,
                        ),
                      ),
                    )
                  else
                    Column(
                      children: state.redemptionOptions.map((option) {
                        return Padding(
                          padding: EdgeInsets.only(bottom: 12.h),
                          child: _buildRedemptionCard(
                            context,
                            colors,
                            option,
                            state.pointsBalance,
                            isArabic,
                          ),
                        );
                      }).toList(),
                    ),
                  const SafeBottomSpacer(extraPadding: 40),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  void _handleClaimReferralResult(
    BuildContext context,
    ClaimReferralResult claimResult,
  ) {
    switch (claimResult.status) {
      case ClaimReferralStatus.success:
        GameHudToast.show(
          context,
          AppStrings.referralActivatedSuccess.tr(),
          type: ToastType.success,
        );
        break;
      case ClaimReferralStatus.alreadyClaimed:
        GameHudToast.show(
          context,
          AppStrings.referralAlreadyClaimed.tr(),
          type: ToastType.info,
        );
        break;
      case ClaimReferralStatus.emailUnconfirmed:
        AppDialog.show(
          context,
          type: AppDialogType.confirm,
          title: AppStrings.confirmEmailFirst.tr(),
          description: AppStrings.confirmEmailFirst.tr(),
          confirmText: AppStrings.resendVerificationEmail.tr(),
          onConfirm: () async {
            final res = await context
                .read<ProfileCubit>()
                .resendVerificationEmail();
            if (!context.mounted) return;
            res.fold(
              (failure) => GameHudToast.show(
                context,
                failure.message.tr(),
                type: ToastType.error,
              ),
              (_) => GameHudToast.show(
                context,
                AppStrings.otpSentTo.tr(),
                type: ToastType.success,
              ),
            );
          },
        );
        break;
      case ClaimReferralStatus.invalidCode:
        GameHudToast.show(
          context,
          AppStrings.invalidReferralCode.tr(),
          type: ToastType.error,
        );
        break;
      case ClaimReferralStatus.error:
        GameHudToast.show(
          context,
          claimResult.messageKey.tr(),
          type: ToastType.error,
        );
        break;
    }
  }

  Widget _buildRedemptionCard(
    BuildContext context,
    PlaySpotColors colors,
    RedemptionOptionModel option,
    int currentBalance,
    bool isArabic,
  ) {
    final canAfford = currentBalance >= option.pointsCost;
    final rewardSvg = option.rewardType == 'free_hour'
        ? PlaySpotIcons.liveTimer
        : PlaySpotIcons.voucherStub;

    return PlaySpotSurfaceCard(
      borderRadius: 18,
      child: Stack(
        children: [
          PositionedDirectional(
            top: 0,
            end: 0,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
              decoration: BoxDecoration(
                color: colors.warningSoft,
                borderRadius: BorderRadiusDirectional.only(
                  bottomStart: Radius.circular(14.r),
                  topEnd: Radius.circular(17.r),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.stars_rounded,
                    color: colors.warning,
                    size: 14.sp,
                  ),
                  SizedBox(width: 4.w),
                  AppText(
                    text: '${option.pointsCost}',
                    fontSize: 12.sp,
                    fontWeight: FontWeight.bold,
                    color: colors.warning,
                  ),
                ],
              ),
            ),
          ),

          Padding(
            padding: EdgeInsets.all(15.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(12.w),
                      decoration: BoxDecoration(
                        color: colors.accentSoft,
                        borderRadius: BorderRadius.circular(14.r),
                        border: Border.all(
                          color: colors.accent.withValues(alpha: 0.25),
                        ),
                      ),
                      child: PlaySpotSvgIcon(
                        rewardSvg,
                        size: 28.sp,
                      ),
                    ),
                    SizedBox(width: 14.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppText(
                            text: option.getTitle(isArabic),
                            fontSize: 16.5.sp,
                            fontWeight: FontWeight.bold,
                            color: colors.ink,
                          ),
                          SizedBox(height: 2.h),
                          AppText(
                            text: option.rewardType == 'free_hour'
                                ? AppStrings.oneHourSession.tr()
                                : AppStrings.egpDiscount.tr(
                                    args: [
                                      option.rewardValue.toInt().toString(),
                                    ],
                                  ),
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w600,
                            color: colors.accent,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 14.h),
                AppText(
                  text: option.getDescription(isArabic),
                  fontSize: 13.sp,
                  color: colors.inkSecondary,
                  height: 1.5,
                ),
                SizedBox(height: 16.h),
                AppButton(
                  buttonConfig: ButtonConfig(
                    height: 48.h,
                    width: double.infinity,
                    gradient: canAfford ? colors.primaryGradient : null,
                    backgroundColor: colors.surfaceSubtle,
                    borderRadius: 999,
                    textStyle: TextStyle(
                      color: canAfford ? colors.onAccent : colors.inkMuted,
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  content: ButtonContent(label: AppStrings.redeem.tr()),
                  behavior: ButtonBehavior.tap(
                    isEnabled: canAfford,
                    onTap: () =>
                        context.read<ProfileCubit>().redeemPoints(option.id),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
