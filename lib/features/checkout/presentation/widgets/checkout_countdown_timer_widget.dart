import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';

import '../checkout_cubit.dart';
import '../checkout_state.dart';

class CheckoutCountdownTimerWidget extends StatelessWidget {
  const CheckoutCountdownTimerWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return BlocBuilder<CheckoutCubit, CheckoutState>(
      buildWhen: (previous, current) =>
          previous.remainingSeconds != current.remainingSeconds ||
          previous.isHoldExpired != current.isHoldExpired ||
          previous.selectedMethod != current.selectedMethod,
      builder: (context, state) {
        final isExpired = state.isHoldExpired;
        final timerColor = isExpired ? colors.danger : colors.warning;
        final timerSoft = isExpired ? colors.dangerSoft : colors.warningSoft;
        final isCashPayment = state.selectedMethod == PaymentMethod.cash;

        return Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: 15.w, vertical: 12.h),
          decoration: BoxDecoration(
            color: timerSoft,
            borderRadius: BorderRadius.circular(18.r),
            border: Border.all(
              color: timerColor.withValues(alpha: 0.35),
              width: 1.w,
            ),
          ),
          child: Row(
            children: [
              Icon(
                isExpired ? TablerIcons.alert_triangle : TablerIcons.clock,
                color: timerColor,
                size: 20.sp,
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      text: isExpired
                          ? AppStrings.bookingHoldExpired.tr()
                          : AppStrings.bookingHoldTimer.tr(),
                      fontSize: 12.sp,
                      fontWeight: FontWeight.bold,
                      color: timerColor,
                    ),
                    SizedBox(height: 2.h),
                    AppText(
                      text: isExpired
                          ? AppStrings.bookingHoldExpiredHint.tr()
                          : isCashPayment
                          ? AppStrings.bookingHoldTimerHintCash.tr()
                          : AppStrings.bookingHoldTimerHint.tr(),
                      fontSize: 11.sp,
                      color: colors.inkSecondary,
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8.w),
              if (!isExpired)
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 10.w,
                    vertical: 6.h,
                  ),
                  decoration: BoxDecoration(
                    color: timerColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: timerColor.withValues(alpha: 0.35),
                    ),
                  ),
                  child: AppText(
                    text: state.formattedRemainingTime,
                    fontSize: 13.5.sp,
                    fontWeight: FontWeight.w800,
                    color: timerColor,
                  ),
                )
              else
                InkWell(
                  onTap: () => context.pop(),
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    alignment: Alignment.center,
                    padding: EdgeInsets.symmetric(
                      horizontal: 12.w,
                      vertical: 6.h,
                    ),
                    decoration: BoxDecoration(
                      color: colors.dangerSoft,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: colors.danger),
                    ),
                    child: AppText(
                      text: AppStrings.reselectTime.tr(),
                      fontSize: 12.sp,
                      fontWeight: FontWeight.bold,
                      color: colors.danger,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
