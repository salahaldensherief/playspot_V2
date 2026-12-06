import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/layout/safe_bottom_spacer.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/art_core/widgets/text/price_widget.dart';
import 'package:playspot/features/booking/data/models/booking_params.dart';
import 'package:playspot/features/home/data/models/lounge_model.dart';

import '../checkout_cubit.dart';
import '../checkout_state.dart';
import 'vodafone_cash_bottom_sheet.dart';

class CheckoutBottomPayBar extends StatelessWidget {
  final CheckoutParams params;

  const CheckoutBottomPayBar({super.key, required this.params});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CheckoutCubit, CheckoutState>(
      buildWhen: (previous, current) =>
          previous.status != current.status ||
          previous.discountAmount != current.discountAmount ||
          previous.serverQuote != current.serverQuote ||
          previous.selectedMethod != current.selectedMethod ||
          previous.isHoldExpired != current.isHoldExpired ||
          previous.isSlotTaken != current.isSlotTaken,
      builder: (context, state) {
        final finalPrice =
            state.serverFinalTotal ??
            params.calculateFinalPrice(state.discountAmount);
        final transferAmount = state.serverTransferAmount;
        final paymentAfterPlay =
            state.serverPaymentAfterPlayAllowed && !state.serverDepositRequired;
        final isCashOrPostPay =
            state.selectedMethod == PaymentMethod.cash || paymentAfterPlay;
        final quoteFailed =
            (state.serverFinalTotal != null && transferAmount == null ||
                state.status == CheckoutStatus.failure &&
                    (state.serverFinalTotal == null ||
                        state.priceChangedFailure != null)) &&
            !state.isHoldExpired;
        final hasVodafoneCash =
            !quoteFailed &&
            !isCashOrPostPay &&
            LoungeModel.hasTransferWallet(params.lounge);
        final hasInstaPay =
            !quoteFailed &&
            !isCashOrPostPay &&
            LoungeModel.hasTransferInstaPay(params.lounge);
        final hasAnyTransferChannel = hasVodafoneCash || hasInstaPay;
        final transferUnavailable =
            !quoteFailed && !isCashOrPostPay && !hasAnyTransferChannel;

        final buttonText = state.status == CheckoutStatus.loading
            ? AppStrings.processing.tr()
            : quoteFailed
            ? AppStrings.retryPriceCalculation.tr()
            : transferUnavailable
            ? AppStrings.transferUnavailableButtonLabel.tr()
            : (isCashOrPostPay
                  ? AppStrings.sendBookingRequestWithPrice.tr(
                      args: [finalPrice.toStringAsFixed(2)],
                    )
                  : AppStrings.payNowWithPrice.tr(
                      args: [(transferAmount ?? 0).toStringAsFixed(2)],
                    ));

        final bool isButtonEnabled =
            state.status != CheckoutStatus.loading &&
            !state.isSlotTaken &&
            !transferUnavailable &&
            (state.serverFinalTotal != null || quoteFailed);

        final colors = PlaySpotColors.of(context);
        return Container(
          padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 10.h),
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border(top: BorderSide(color: colors.border)),
            boxShadow: colors.isDark
                ? const []
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 12,
                      offset: const Offset(0, -4),
                    ),
                  ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText(
                          text: AppStrings.totalPrice.tr(),
                          fontSize: 12.sp,
                          color: colors.inkSecondary,
                        ),
                        if (params.roomActivityIds.isNotEmpty &&
                            state.serverFinalTotal == null)
                          AppText(
                            text: AppStrings.activityPriceAtCheckout.tr(),
                            fontSize: 12.sp,
                          )
                        else
                          PriceWidget(
                            price: finalPrice,
                            fontSize: 18.sp,
                            color: colors.accent,
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: BlocSelector<CheckoutCubit, CheckoutState, String>(
                      selector: (current) => current.isHoldExpired
                          ? AppStrings.holdExpiredLabel.tr()
                          : current.formattedRemainingTime,
                      builder: (context, remaining) => Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          AppText(
                            text: AppStrings.remainingTime.tr(),
                            fontSize: 12.sp,
                            color: colors.inkSecondary,
                          ),
                          AppText(
                            text: remaining,
                            fontSize: 16.sp,
                            fontWeight: FontWeight.bold,
                            color: state.isHoldExpired
                                ? colors.danger
                                : colors.warning,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.end,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (transferUnavailable) ...[
                SizedBox(height: 8.h),
                AppText(
                  text: AppStrings.transferUnavailableForLounge.tr(),
                  fontSize: 12.sp,
                  color: colors.danger,
                  fontWeight: FontWeight.w600,
                  textAlign: TextAlign.center,
                ),
              ],
              SizedBox(height: 10.h),
              AppButton(
                content: ButtonContent(
                  label: state.isSlotTaken
                      ? AppStrings.holdExpiredLabel.tr()
                      : buttonText,
                ),
                behavior: ButtonBehavior.tap(
                  isEnabled: isButtonEnabled,
                  onTap: () {
                    if (state.isSlotTaken || transferUnavailable) return;

                    if (quoteFailed) {
                      context.read<CheckoutCubit>().retryServerQuote();
                      return;
                    }

                    if (isCashOrPostPay) {
                      context.read<CheckoutCubit>().processPayment(
                        params,
                        isArabic: context.locale.languageCode == 'ar',
                        paymentMethod:
                            state.selectedMethod == PaymentMethod.cash
                            ? 'cash'
                            : 'manual_transfer',
                      );
                    } else {
                      if (!hasAnyTransferChannel) return;
                      final String initialMethod;
                      if (state.selectedMethod == PaymentMethod.instaPay &&
                          hasInstaPay) {
                        initialMethod = 'InstaPay';
                      } else if (state.selectedMethod ==
                              PaymentMethod.vodafoneCash &&
                          hasVodafoneCash) {
                        initialMethod = 'Vodafone Cash';
                      } else if (hasVodafoneCash) {
                        initialMethod = 'Vodafone Cash';
                      } else {
                        initialMethod = 'InstaPay';
                      }
                      VodafoneCashBottomSheet.show(
                        context: context,
                        amount: transferAmount ?? 0,
                        loungeName: params.lounge.name,
                        walletNumber: params.lounge.effectiveWalletNumber ?? '',
                        instaPayAccount: params.lounge.effectiveInstapayHandle,
                        initialMethod: initialMethod,
                        checkoutParams: params,
                        onConfirm:
                            (
                              method,
                              receiptFile,
                              senderAccount,
                              transactionRef,
                            ) {
                              context.read<CheckoutCubit>().processPayment(
                                params,
                                isArabic: context.locale.languageCode == 'ar',
                                receiptFile: receiptFile,
                                paymentMethod: 'manual_transfer',
                                senderAccount: senderAccount,
                                senderWalletPhone: senderAccount,
                                transactionReference: transactionRef,
                              );
                            },
                      );
                    }
                  },
                ),
                buttonConfig: ButtonConfig(
                  height: 52.h,
                  borderRadius: 999,
                  gradient: (state.isSlotTaken || transferUnavailable)
                      ? null
                      : colors.primaryGradient,
                  backgroundColor: (state.isSlotTaken || transferUnavailable)
                      ? colors.surfaceSunken
                      : Colors.transparent,
                ),
              ),
              const SafeBottomSpacer(extraPadding: 40),
            ],
          ),
        );
      },
    );
  }
}
