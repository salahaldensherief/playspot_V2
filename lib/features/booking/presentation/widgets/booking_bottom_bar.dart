import 'dart:async';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/layout/safe_bottom_spacer.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/art_core/widgets/text/price_widget.dart';
import 'package:playspot/features/booking/data/models/booking_params.dart';

import '../booking_cubit.dart';
import '../booking_state.dart';

class BookingBottomBar extends StatefulWidget {
  final BookingDetailsParams params;

  const BookingBottomBar({super.key, required this.params});

  @override
  State<BookingBottomBar> createState() => _BookingBottomBarState();
}

class _BookingBottomBarState extends State<BookingBottomBar> {
  bool _isVerifying = false;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<BookingCubit, BookingState>(
      buildWhen: (previous, current) =>
          previous.roomActivityIds != current.roomActivityIds ||
          previous.startTime != current.startTime ||
          previous.status != current.status ||
          previous.durationMinutes != current.durationMinutes ||
          previous.playMode != current.playMode ||
          previous.priceQuote != current.priceQuote ||
          previous.extraControllersCount != current.extraControllersCount,
      builder: (context, state) {
        final canProceed =
            state.startTime != null &&
            state.status != BookingStatus.loading &&
            !_isVerifying;

        final isArabic = context.locale.languageCode == 'ar';
        final subtotals = state.getCalculatedSubtotals(widget.params, isArabic);
        final offerInfo = state.getOfferInfo(widget.params, isArabic);
        final totalPrice = (subtotals['totalPrice'] as num?)?.toDouble() ?? 0.0;

        final colors = PlaySpotColors.of(context);
        return Container(
          padding: EdgeInsets.only(
            left: 16.w,
            right: 16.w,
            top: 12.h,
            bottom: 12.h,
          ),
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border(top: BorderSide(color: colors.border)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: colors.isDark ? 0.3 : 0.06,
                ),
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
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppText(
                          text: AppStrings.estimatedBookingTotal.tr(),
                          fontSize: 12.sp,
                          color: colors.inkSecondary,
                        ),
                        Row(
                          children: [
                            if (offerInfo.hasOffer) ...[
                              AppText(
                                text:
                                    "${(subtotals['originalTotalPrice'] ?? subtotals['originalRoomSubtotal'] ?? 0.0).toInt()} ${AppStrings.egp.tr()}",
                                style: TextStyle(
                                  color: colors.inkMuted,
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.bold,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                              6.horizontalSpace,
                            ],
                            Flexible(
                              child: PriceWidget(
                                price: totalPrice,
                                fontSize: 20.sp,
                                color: offerInfo.hasOffer
                                    ? colors.success
                                    : colors.accent,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  16.horizontalSpace,
                  Expanded(
                    child: AppButton(
                      behavior: ButtonBehavior.tap(
                        isEnabled: canProceed,
                        isLoading:
                            state.status == BookingStatus.loading ||
                            _isVerifying,
                        onTap: () async {
                          if (!canProceed) return;

                          setState(() => _isVerifying = true);

                          final cubit = context.read<BookingCubit>();
                          final isAvailable = await cubit
                              .verifyAvailabilityBeforeProceed();

                          if (!mounted) return;
                          setState(() => _isVerifying = false);

                          if (isAvailable && mounted) {
                            final currentState = cubit.state;
                            final startTime = currentState.startTime;
                            if (startTime == null) return;

                            final params = widget.params;
                            final room = params.room;
                            final lounge = params.lounge;

                            final holdToken = currentState.holdToken;
                            final holdExpiresAt = currentState.holdExpiresAt;
                            final heldStartAt = currentState.heldStartAt;

                            if (holdToken == null ||
                                holdExpiresAt == null ||
                                heldStartAt == null) {
                              return;
                            }

                            final rawBreakdown = subtotals['roomsBreakdown'];
                            final List<Map<String, dynamic>> roomsBreakdown =
                                (rawBreakdown is List)
                                ? rawBreakdown
                                      .whereType<Map<String, dynamic>>()
                                      .toList()
                                : <Map<String, dynamic>>[];

                            final checkoutParams = CheckoutParams(
                              lounge: lounge,
                              rooms: params.rooms,
                              roomActivityIds: currentState.roomActivityIds,
                              roomsBreakdown: roomsBreakdown,
                              date: currentState.selectedDate,
                              startTime: startTime,
                              duration: currentState.durationMinutes,
                              originalRoomSubtotal:
                                  subtotals['originalRoomSubtotal'] ?? 0.0,
                              discountedRoomSubtotal:
                                  subtotals['discountedRoomSubtotal'] ?? 0.0,
                              discountAmount:
                                  subtotals['roomDiscountAmount'] ?? 0.0,
                              discountPercentage: offerInfo.discountPercentage,
                              discountLabel: offerInfo.discountLabel,
                              discountSource: offerInfo.discountSource,
                              addonsTotal: subtotals['addonsTotal'] ?? 0.0,
                              totalPrice: totalPrice,
                              originalTotalPrice:
                                  subtotals['originalTotalPrice'] ?? totalPrice,
                              addOns: params.extras,
                              playMode: currentState.playMode == PlayMode.single
                                  ? 'single'
                                  : 'multi',
                              extraControllers:
                                  currentState.extraControllersCount,
                              extraControllerPrice: room.extraControllerPrice,
                              appliedHourlyRate: offerInfo.discountedHourlyRate,
                              holdToken: holdToken,
                              holdExpiresAt: holdExpiresAt,
                              resolvedStartAt: heldStartAt,
                            );

                            if (context.mounted) {
                              unawaited(
                                context.pushNamed(
                                  RouterKeys.checkout,
                                  extra: checkoutParams,
                                ),
                              );
                            }
                          }
                        },
                      ),
                      buttonConfig: ButtonConfig(
                        gradient: colors.primaryGradient,
                        borderRadius: 999,
                        height: 50.h,
                        backgroundColor: colors.accent,
                      ),
                      content: ButtonContent(
                        body: AppText(
                          text: _isVerifying
                              ? AppStrings.checkingAvailability.tr()
                              : AppStrings.continueText.tr(),
                          fontSize: 14.sp,
                          fontWeight: FontWeight.bold,
                          color: colors.onAccent,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SafeBottomSpacer(),
            ],
          ),
        );
      },
    );
  }
}
