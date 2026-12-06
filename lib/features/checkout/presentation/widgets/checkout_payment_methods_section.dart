import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/assets_manager.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/notifications/game_hud_toast.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/features/home/data/models/lounge_model.dart';

import '../checkout_cubit.dart';
import '../checkout_state.dart';

class CheckoutPaymentMethodsSection extends StatelessWidget {
  final LoungeModel? lounge;

  const CheckoutPaymentMethodsSection({super.key, this.lounge});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CheckoutCubit, CheckoutState>(
      buildWhen: (previous, current) =>
          previous.selectedMethod != current.selectedMethod ||
          previous.allowCashPayment != current.allowCashPayment ||
          previous.isCashEnabled != current.isCashEnabled ||
          previous.hasVodafoneCash != current.hasVodafoneCash ||
          previous.hasInstaPay != current.hasInstaPay ||
          previous.cashDisabledReason != current.cashDisabledReason,
      builder: (context, state) {
        final colors = PlaySpotColors.of(context);
        final disabledReason = state.cashDisabledReason;
        final configuredLounge = lounge;
        final hasVodafoneCash = configuredLounge != null
            ? LoungeModel.hasTransferWallet(configuredLounge)
            : state.hasVodafoneCash;
        final hasInstaPay = configuredLounge != null
            ? LoungeModel.hasTransferInstaPay(configuredLounge)
            : state.hasInstaPay;
        final cards = <Widget>[];

        void addCard(Widget card) {
          if (cards.isNotEmpty) {
            cards.add(SizedBox(height: 12.h));
          }
          cards.add(card);
        }

        if (hasVodafoneCash) {
          addCard(
            _PaymentMethodCard(
              method: PaymentMethod.vodafoneCash,
              isSelected: state.selectedMethod == PaymentMethod.vodafoneCash,
              isEnabled: true,
              title: AppStrings.vodafoneCashOnly.tr(),
              subtitle: AppStrings.vodafoneCashOnlySubtitle.tr(),
              imagePath: AssetsManager.vodafoneCashLogo,
              imageFit: BoxFit.cover,
              padding: EdgeInsets.all(2.w),
              imageBorderRadius: 10.r,
              iconColor: colors.accent,
            ),
          );
        }

        if (hasInstaPay) {
          addCard(
            _PaymentMethodCard(
              method: PaymentMethod.instaPay,
              isSelected: state.selectedMethod == PaymentMethod.instaPay,
              isEnabled: true,
              title: AppStrings.instaPay.tr(),
              subtitle: AppStrings.instaPaySubtitle.tr(),
              imagePath: AssetsManager.instaPayLogo,
              imageFit: BoxFit.contain,
              imageBackgroundColor: colors.surfaceRaised,
              padding: EdgeInsets.all(4.w),
              imageBorderRadius: 10.r,
              iconColor: colors.accent,
            ),
          );
        }

        if (!hasVodafoneCash && !hasInstaPay) {
          addCard(
            _PaymentMethodCard(
              method: PaymentMethod.vodafoneCash,
              isSelected:
                  state.selectedMethod == PaymentMethod.vodafoneCash ||
                  state.selectedMethod == PaymentMethod.instaPay,
              isEnabled: true,
              title: AppStrings.vodafoneCash.tr(),
              subtitle: AppStrings.vodafoneCashSubtitle.tr(),
              imagePath: AssetsManager.vodafoneCashLogo,
              secondImagePath: AssetsManager.instaPayLogo,
              imageFit: BoxFit.cover,
              padding: EdgeInsets.all(2.w),
              imageBorderRadius: 10.r,
              iconColor: colors.accent,
            ),
          );
        }

        if (state.allowCashPayment) {
          addCard(
            _PaymentMethodCard(
              method: PaymentMethod.cash,
              isSelected: state.selectedMethod == PaymentMethod.cash,
              isEnabled: state.isCashEnabled,
              title: AppStrings.cashAtLounge.tr(),
              subtitle: state.isCashEnabled
                  ? AppStrings.cashAtLoungeSubtitle.tr()
                  : (disabledReason != null && disabledReason.isNotEmpty
                        ? disabledReason.tr()
                        : AppStrings.cashDisabledFirstTime.tr()),
              icon: TablerIcons.cash,
              iconColor: state.isCashEnabled
                  ? colors.success
                  : colors.inkSecondary,
              disabledReason: disabledReason,
            ),
          );
        }

        return Column(children: cards);
      },
    );
  }
}

class _PaymentMethodCard extends StatelessWidget {
  final PaymentMethod method;
  final bool isSelected;
  final bool isEnabled;
  final String title;
  final String subtitle;
  final String? imagePath;
  final String? secondImagePath;
  final BoxFit imageFit;
  final Color? imageBackgroundColor;
  final EdgeInsets? padding;
  final double? imageBorderRadius;
  final IconData? icon;
  final Color iconColor;
  final String? disabledReason;

  const _PaymentMethodCard({
    required this.method,
    required this.isSelected,
    required this.isEnabled,
    required this.title,
    required this.subtitle,
    this.imagePath,
    this.secondImagePath,
    this.imageFit = BoxFit.contain,
    this.imageBackgroundColor,
    this.padding,
    this.imageBorderRadius,
    this.icon,
    required this.iconColor,
    this.disabledReason,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final effectiveBgColor =
        imageBackgroundColor ?? iconColor.withValues(alpha: 0.14);
    final effectivePadding =
        padding ??
        (imagePath != null ? EdgeInsets.all(4.w) : EdgeInsets.all(10.w));
    final firstImage = imagePath;
    final secondImage = secondImagePath;

    return InkWell(
      onTap: isEnabled
          ? () => context.read<CheckoutCubit>().selectPaymentMethod(method)
          : () {
              HapticFeedback.vibrate();
              final reason = disabledReason;
              GameHudToast.show(
                context,
                reason != null && reason.isNotEmpty
                    ? reason.tr()
                    : AppStrings.cashDisabledFirstTime.tr(),
                type: ToastType.warning,
              );
            },
      borderRadius: BorderRadius.circular(18.r),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: isEnabled ? 1.0 : 0.5,
        child: Container(
          padding: EdgeInsets.all(14.w),
          decoration: BoxDecoration(
            color: isSelected
                ? (iconColor == colors.accent
                      ? colors.accentSoft
                      : iconColor.withValues(
                          alpha: colors.isDark ? 0.14 : 0.08,
                        ))
                : colors.surface,
            borderRadius: BorderRadius.circular(18.r),
            border: Border.all(
              color: isSelected ? iconColor : colors.border,
              width: isSelected ? 1.5 : 1.0,
            ),
            boxShadow: colors.cardShadow,
          ),
          child: Row(
            children: [
              if (firstImage != null && secondImage != null) ...[
                Container(
                  padding: EdgeInsets.all(4.w),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(color: colors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8.r),
                        child: Image.asset(
                          firstImage,
                          width: 26.w,
                          height: 26.w,
                          fit: BoxFit.cover,
                        ),
                      ),
                      SizedBox(width: 4.w),
                      Container(
                        padding: EdgeInsets.all(2.w),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(6.r),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4.r),
                          child: Image.asset(
                            secondImage,
                            width: 22.w,
                            height: 22.w,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                Container(
                  width: 44.w,
                  height: 44.w,
                  padding: effectivePadding,
                  decoration: BoxDecoration(
                    color: effectiveBgColor,
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(
                      imageBorderRadius ?? 8.r,
                    ),
                    child: firstImage != null
                        ? Image.asset(
                            firstImage,
                            width: double.infinity,
                            height: double.infinity,
                            fit: imageFit,
                          )
                        : Center(
                            child: Icon(icon, color: iconColor, size: 22.sp),
                          ),
                  ),
                ),
              ],
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      text: title,
                      fontSize: 14.5.sp,
                      fontWeight: FontWeight.w800,
                      color: isEnabled ? colors.ink : colors.inkSecondary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: 3.h),
                    AppText(
                      text: subtitle,
                      fontSize: 12.sp,
                      color: !isEnabled ? colors.warning : colors.inkSecondary,
                      height: 1.3,
                    ),
                  ],
                ),
              ),
              SizedBox(width: 10.w),
              Container(
                width: 22.w,
                height: 22.w,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected ? iconColor : Colors.transparent,
                  border: Border.all(
                    color: isSelected ? iconColor : colors.border,
                    width: 1.5,
                  ),
                ),
                child: isSelected
                    ? Icon(Icons.check, size: 14.sp, color: colors.onAccent)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
