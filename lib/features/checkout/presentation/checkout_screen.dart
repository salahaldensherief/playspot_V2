import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/router/app_router.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/back_button_widget.dart';
import 'package:playspot/art_core/widgets/layout/app_dialog.dart';
import 'package:playspot/art_core/widgets/layout/safe_bottom_spacer.dart';
import 'package:playspot/art_core/widgets/notifications/game_hud_toast.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/core/constants/booking_status.dart';
import 'package:playspot/core/utils/booking_error_formatter.dart';
import 'package:playspot/features/booking/data/models/booking_params.dart';
import 'package:playspot/features/booking/presentation/widgets/price_changed_bottom_sheet.dart';
import 'package:playspot/features/profile/presentation/profile/profile_cubit.dart';

import 'checkout_cubit.dart';
import 'checkout_state.dart';
import 'widgets/booking_confirmed_dialog.dart';
import 'widgets/booking_rejected_dialog.dart';
import 'widgets/checkout_bottom_pay_bar.dart';
import 'widgets/checkout_countdown_timer_widget.dart';
import 'widgets/checkout_late_arrival_banner.dart';
import 'widgets/checkout_payment_methods_section.dart';
import 'widgets/checkout_summary_card.dart';
import 'widgets/checkout_voucher_section.dart';

class CheckoutScreen extends StatefulWidget {
  final CheckoutParams params;

  const CheckoutScreen({super.key, required this.params});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _voucherController = TextEditingController();
  bool _allowPop = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<CheckoutCubit>().initCheckout(widget.params);
      }
    });
  }

  @override
  void dispose() {
    _voucherController.dispose();
    super.dispose();
  }

  void _popNow() {
    if (!mounted) return;
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  void _handleBackAttempt() {
    final state = context.read<CheckoutCubit>().state;
    if (state.status == CheckoutStatus.loading) return;
    final hasActiveHold =
        state.holdToken != null &&
        !state.isHoldExpired &&
        state.createdBookingId == null;
    if (!hasActiveHold) {
      _popNow();
      return;
    }
    AppDialog.show(
      context,
      type: AppDialogType.confirm,
      title: AppStrings.leaveCheckoutTitle,
      description: AppStrings.leaveCheckoutMessage,
      confirmText: AppStrings.leaveCheckoutAction,
      cancelText: AppStrings.cancel,
      onConfirm: _popNow,
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBackAttempt();
      },
      child: BlocListener<CheckoutCubit, CheckoutState>(
        listenWhen: (previous, current) =>
            previous.status != current.status ||
            previous.liveBookingStatus != current.liveBookingStatus ||
            previous.errorMessage != current.errorMessage ||
            previous.priceChangedFailure != current.priceChangedFailure ||
            previous.isHoldExpired != current.isHoldExpired,
        listener: (context, state) {
          final confirmedBooking = state.confirmedBooking;
          if (state.liveBookingStatus == BookingStatus.upcoming &&
              confirmedBooking != null) {
            BookingConfirmedDialog.show(context, confirmedBooking);
            return;
          }

          final rejectionReason = state.rejectionReason;
          if (state.liveBookingStatus == BookingStatus.cancelled &&
              rejectionReason != null) {
            BookingRejectedDialog.show(
              context: context,
              rejectionReason: rejectionReason,
              onRetry: () =>
                  context.read<CheckoutCubit>().retryAfterRejection(),
              onCancel: () => context.pop(),
            );
            return;
          }

          if (state.status == CheckoutStatus.success) {
            context.read<ProfileCubit>().getUserData();
            _showSuccessDialog(
              context,
              paymentProofUploadFailed: state.paymentProofUploadFailed,
              paymentProofAttached: state.paymentProofAttached,
              isReconciledPending: state.isReconciledPending,
              isMultiRoom: widget.params.rooms.length > 1,
            );
          } else if (state.status == CheckoutStatus.failure) {
            final priceFailure = state.priceChangedFailure;
            if (priceFailure != null) {
              PriceChangedBottomSheet.show(
                context,
                oldPrice: priceFailure.oldPrice,
                newPrice: priceFailure.newPrice,
                newQuote: priceFailure.newQuote,
              ).then((accepted) {
                if (accepted && context.mounted) {
                  context.read<CheckoutCubit>().retryServerQuote();
                }
              });
              return;
            }
            final rawMessage = state.errorMessage;
            if (rawMessage == null || rawMessage.trim().isEmpty) {
              return;
            }
            final isEnglish = context.locale.languageCode == 'en';
            final errorMsg = state.isSlotTaken
                ? rawMessage
                : getBookingErrorMessage(rawMessage, isEnglish);
            GameHudToast.show(context, errorMsg, type: ToastType.error);
          }
        },
        child: Scaffold(
          backgroundColor: PlaySpotColors.of(context).canvas,
          appBar: AppBar(
            backgroundColor: PlaySpotColors.of(context).canvas,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            centerTitle: true,
            leading: BackButtonWidget(onPressed: _handleBackAttempt),
            title: AppText(
              text: AppStrings.orderSummary.tr(),
              fontSize: 18.sp,
              fontWeight: FontWeight.w800,
              color: PlaySpotColors.of(context).ink,
            ),
          ),
          body: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 16.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BlocBuilder<CheckoutCubit, CheckoutState>(
                  buildWhen: (previous, current) =>
                      previous.isRealtimeDisconnected !=
                          current.isRealtimeDisconnected ||
                      previous.createdBookingId != current.createdBookingId,
                  builder: (context, state) {
                    if (!state.isRealtimeDisconnected ||
                        state.createdBookingId == null) {
                      return const SizedBox.shrink();
                    }
                    final colors = PlaySpotColors.of(context);
                    return Padding(
                      padding: EdgeInsets.only(bottom: 12.h),
                      child: Container(
                        key: const Key('checkout_realtime_disconnected_banner'),
                        padding: EdgeInsets.symmetric(
                          horizontal: 14.w,
                          vertical: 10.h,
                        ),
                        decoration: BoxDecoration(
                          color: colors.warningSoft,
                          borderRadius: BorderRadius.circular(14.r),
                          border: Border.all(
                            color: colors.warning.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: AppText(
                                text: AppStrings.realtimeConnectionLost.tr(),
                                fontSize: 12.sp,
                                color: colors.ink,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            SizedBox(width: 8.w),
                            InkWell(
                              onTap: () => context
                                  .read<CheckoutCubit>()
                                  .refreshBookingStatus(),
                              borderRadius: BorderRadius.circular(8.r),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 10.w,
                                  vertical: 8.h,
                                ),
                                child: AppText(
                                  text: AppStrings.retry.tr(),
                                  fontSize: 12.sp,
                                  color: colors.warning,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const CheckoutCountdownTimerWidget(),
                SizedBox(height: 14.h),
                CheckoutSummaryCard(params: widget.params),
                SizedBox(height: 14.h),
                CheckoutVoucherSection(
                  voucherController: _voucherController,
                  onVoucherChanged: () => setState(() {}),
                ),
                SizedBox(height: 18.h),
                AppText(
                  text: AppStrings.paymentMethod.tr(),
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w800,
                  color: PlaySpotColors.of(context).ink,
                ),
                SizedBox(height: 10.h),
                CheckoutPaymentMethodsSection(lounge: widget.params.lounge),
                SizedBox(height: 14.h),
                CheckoutLateArrivalBanner(lounge: widget.params.lounge),
                SizedBox(height: 18.h),
                const _SecuredPaymentNote(),
                const SafeBottomSpacer(extraPadding: 140, androidOnly: false),
              ],
            ),
          ),
          bottomSheet: CheckoutBottomPayBar(params: widget.params),
        ),
      ),
    );
  }

  void _showSuccessDialog(
    BuildContext context, {
    required bool paymentProofUploadFailed,
    required bool paymentProofAttached,
    required bool isReconciledPending,
    required bool isMultiRoom,
  }) {
    final descriptionKey = paymentProofUploadFailed
        ? AppStrings.bookingCreatedProofUploadFailed
        : isReconciledPending
        ? AppStrings.bookingCreatedPendingConfirmation
        : paymentProofAttached
        ? (isMultiRoom
              ? AppStrings.bookingPendingReviewWithMultiRoomNote
              : AppStrings.bookingPendingReview)
        : (isMultiRoom
              ? AppStrings.bookingRequestNoPaymentWithMultiRoomNote
              : AppStrings.bookingRequestNoPayment);
    AppDialog.show(
      context,
      barrierDismissible: false,
      type: AppDialogType.success,
      title: AppStrings.bookingRequestedTitle,
      description: descriptionKey,
      confirmText: AppStrings.viewMyBookings,
      onConfirm: () {
        final navContext = AppRouter.navigatorKey.currentContext ?? context;
        if (Navigator.of(navContext).canPop()) {
          Navigator.of(navContext).pop();
        }
        navContext.goNamed(RouterKeys.myBookings);
      },
    );
  }
}

class _SecuredPaymentNote extends StatelessWidget {
  const _SecuredPaymentNote();

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.shield_outlined,
          color: colors.isDark ? colors.secondaryAccent : colors.accent,
          size: 16.sp,
        ),
        SizedBox(width: 8.w),
        AppText(
          text: AppStrings.securedPayment.tr(),
          fontSize: 12.sp,
          color: colors.inkSecondary,
        ),
      ],
    );
  }
}
