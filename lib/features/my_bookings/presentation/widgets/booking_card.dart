import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/utils/extensions/date_time_extensions.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/directions_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/core/constants/booking_status.dart';
import '../../data/models/booking_model.dart';
import 'booking_receipt_dialog.dart';
import 'booking_activity_summary.dart';
import 'quick_rebook_bottom_sheet.dart';

class BookingCard extends StatefulWidget {
  final BookingModel booking;
  final VoidCallback? onCancel;
  final bool isHighlighted;
  final bool isCancelling;

  const BookingCard({
    super.key,
    required this.booking,
    this.onCancel,
    this.isHighlighted = false,
    this.isCancelling = false,
  });

  @override
  State<BookingCard> createState() => _BookingCardState();
}

class _BookingCardState extends State<BookingCard> {
  bool _showHighlight = false;
  Timer? _highlightTimer;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    if (widget.isHighlighted) {
      _showHighlight = true;
      _startHighlightTimer();
    }
    _manageCountdownTimer();
  }

  @override
  void didUpdateWidget(covariant BookingCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isHighlighted && !oldWidget.isHighlighted) {
      setState(() {
        _showHighlight = true;
      });
      _startHighlightTimer();
    }
    if (widget.booking != oldWidget.booking) {
      _manageCountdownTimer();
    }
  }

  void _startHighlightTimer() {
    _highlightTimer?.cancel();
    _highlightTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() {
          _showHighlight = false;
        });
      }
    });
  }

  void _manageCountdownTimer() {
    _countdownTimer?.cancel();
    if (widget.booking.isUpcoming) {
      _countdownTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        if (mounted) {
          setState(() {});
        }
      });
    }
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    _countdownTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final isUpcoming = widget.booking.isUpcoming;

    final playModeText = widget.booking.playMode != null
        ? ' (${widget.booking.playMode == 'single' ? AppStrings.singlePlay.tr() : AppStrings.multiPlay.tr()})'
        : '';
    final spaceText =
        widget.booking.spaceType != null && widget.booking.spaceType!.isNotEmpty
        ? '${widget.booking.spaceType} - '
        : '';
    final roomSpecsText =
        "$spaceText${widget.booking.roomName}$playModeText · ${widget.booking.controllersCount} ${AppStrings.controllers.tr()} · ${widget.booking.screenSize}";

    return AnimatedContainer(
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeInOut,
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(
          color: _showHighlight ? colors.accent : colors.border,
          width: _showHighlight ? 1.5.w : 1.0,
        ),
        boxShadow: _showHighlight
            ? [
                BoxShadow(
                  color: colors.accent.withValues(alpha: 0.3),
                  blurRadius: 10.r,
                  spreadRadius: 1.r,
                ),
              ]
            : colors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Lounge Title Block (Full width, no truncation!)
          AppText(
            text: widget.booking.loungeName,
            fontSize: 18.sp,
            fontWeight: FontWeight.bold,
            color: colors.ink,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          SizedBox(height: 4.h),

          // Location Subtitle
          Row(
            children: [
              Icon(
                Icons.location_on_outlined,
                color: colors.inkSecondary,
                size: 14.sp,
              ),
              SizedBox(width: 4.w),
              Expanded(
                child: AppText(
                  text: widget.booking.loungeLocation,
                  fontSize: 12.sp,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  color: colors.inkSecondary,
                ),
              ),
            ],
          ),
          SizedBox(height: 10.h),

          // 2. Badges Row (Clean Wrap underneath title)
          _buildBadgesRow(colors),
          SizedBox(height: 12.h),

          // Keep the visit time ahead of secondary room specifications.
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
            decoration: BoxDecoration(
              color: colors.surfaceSunken,
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(
                color: colors.accent.withValues(alpha: 0.2),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.calendar_today_rounded,
                  color: colors.accent,
                  size: 15.sp,
                ),
                SizedBox(width: 6.w),
                Flexible(
                  child: AppText(
                    text: widget.booking.date.toAppDateString(
                      locale: context.locale.languageCode,
                    ),
                    fontSize: 12.sp,
                    color: colors.ink,
                    fontWeight: FontWeight.w600,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                SizedBox(width: 12.w),
                Icon(
                  Icons.access_time_filled_rounded,
                  color: colors.accent,
                  size: 15.sp,
                ),
                SizedBox(width: 6.w),
                AppText(
                  text: widget.booking.startDateTime.toAppTimeString(
                    locale: context.locale.languageCode,
                  ),
                  fontSize: 12.sp,
                  color: colors.ink,
                  fontWeight: FontWeight.bold,
                ),
              ],
            ),
          ),
          BookingActivitySummary(booking: widget.booking),
          SizedBox(height: 10.h),
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
            decoration: BoxDecoration(
              color: colors.surfaceSunken,
              borderRadius: BorderRadius.circular(10.r),
              border: Border.all(color: colors.border),
            ),
            child: AppText(
              text: roomSpecsText,
              fontSize: 12.sp,
              color: colors.inkSecondary,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),

          _buildCancellationReasonBanner(colors),

          if (isUpcoming) ...[
            SizedBox(height: 12.h),
            _buildCountdownBanner(colors),
            SizedBox(height: 10.h),
            _buildLatePolicyBanner(colors),
            SizedBox(height: 14.h),

            _buildActions(true, colors),
          ] else ...[
            SizedBox(height: 14.h),
            _buildActions(false, colors),
          ],
        ],
      ),
    );
  }

  Widget _buildActions(bool upcoming, PlaySpotColors colors) {
    final directions = DirectionsButton(
      lat: widget.booking.lat,
      lng: widget.booking.lng,
      height: 48,
      isPrimary: upcoming,
    );
    final showDirections =
        upcoming ||
        widget.booking.mapsLink != null ||
        widget.booking.lat != null;
    final action = upcoming
        ? AppButton(
            content: ButtonContent(label: AppStrings.cancel.tr()),
            behavior: ButtonBehavior.tap(
              isEnabled: !widget.isCancelling,
              isLoading: widget.isCancelling,
              onTap: widget.onCancel,
            ),
            buttonConfig: ButtonConfig(
              height: 48,
              borderRadius: 12,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              backgroundColor: colors.dangerSoft,
              borderColor: colors.danger.withValues(alpha: .35),
              textStyle: TextStyle(
                color: colors.danger,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          )
        : AppButton(
            content: ButtonContent(
              label: AppStrings.rebook.tr(),
              icon: Icon(
                Icons.refresh_rounded,
                size: 18,
                color: colors.onAccent,
              ),
            ),
            behavior: ButtonBehavior.tap(
              onTap: () => QuickRebookBottomSheet.show(context, widget.booking),
            ),
            buttonConfig: ButtonConfig(
              height: 48,
              gradient: colors.primaryGradient,
              borderRadius: 12,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              textStyle: TextStyle(
                color: colors.onAccent,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          );
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        if (constraints.maxWidth < 280 * scale) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showDirections) ...[directions, const SizedBox(height: 8)],
              action,
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: _buildReceiptButton(isPrimary: upcoming, colors: colors),
              ),
            ],
          );
        }
        return Row(
          children: [
            if (showDirections) ...[
              Expanded(child: directions),
              const SizedBox(width: 8),
            ],
            _buildReceiptButton(isPrimary: upcoming, colors: colors),
            const SizedBox(width: 8),
            Expanded(child: action),
          ],
        );
      },
    );
  }

  Widget _buildBadgesRow(PlaySpotColors colors) {
    final method = widget.booking.paymentMethod?.toLowerCase();
    final paymentMethodText = switch (method) {
      'cash' => AppStrings.cashAtLounge.tr(),
      'mixed' => AppStrings.mixedPayment.tr(),
      _ => AppStrings.manualTransfer.tr(),
    };

    return Wrap(
      spacing: 6.w,
      runSpacing: 6.h,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _buildStatusBadge(colors),
        _buildPaymentStatusBadge(colors),
        Container(
          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
          decoration: BoxDecoration(
            color: colors.surfaceSunken,
            borderRadius: BorderRadius.circular(8.r),
            border: Border.all(color: colors.border),
          ),
          child: AppText(
            text: paymentMethodText,
            fontSize: 10.sp,
            color: colors.inkSecondary,
          ),
        ),
        if (widget.booking.isFirstBooking == true) ...[
          Container(
            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
            decoration: BoxDecoration(
              color: colors.secondaryAccentSoft,
              borderRadius: BorderRadius.circular(8.r),
              border: Border.all(
                color: colors.secondaryAccent.withValues(alpha: 0.3),
              ),
            ),
            child: AppText(
              text: AppStrings.firstBooking.tr(),
              fontSize: 10.sp,
              fontWeight: FontWeight.bold,
              color: colors.secondaryAccent,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPaymentStatusBadge(PlaySpotColors colors) {
    final paymentStatus = widget.booking.paymentStatus.toLowerCase();
    Color color;
    String text;
    IconData? icon;

    switch (paymentStatus) {
      case 'paid':
        color = colors.success;
        text = AppStrings.paid.tr();
        icon = Icons.check_circle_outline;
        break;
      case 'partial':
      case 'partially_paid':
        color = colors.accent;
        text = AppStrings.partiallyPaid.tr();
        icon = Icons.timelapse;
        break;
      case 'refunded':
        color = colors.secondaryAccent;
        text = AppStrings.refunded.tr();
        icon = Icons.replay;
        break;
      case 'pending':
        color = colors.warning;
        text = AppStrings.verificationPending.tr();
        icon = Icons.hourglass_top_rounded;
        break;
      case 'unpaid':
      default:
        color = colors.warning;
        text = AppStrings.unpaid.tr();
        icon = Icons.pending_outlined;
        break;
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11.sp, color: color),
          SizedBox(width: 4.w),
          AppText(
            text: text,
            fontSize: 10.sp,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ],
      ),
    );
  }

  Widget _buildCancellationReasonBanner(PlaySpotColors colors) {
    final reason =
        widget.booking.rejectionReason ?? widget.booking.cancellationReason;
    if (reason == null || reason.trim().isEmpty) {
      return const SizedBox.shrink();
    }
    final isRejection =
        widget.booking.rejectionReason != null &&
        widget.booking.rejectionReason!.trim().isNotEmpty;

    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(top: 10.h),
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: colors.dangerSoft,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: colors.danger.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText(
            text: isRejection
                ? AppStrings.rejectionReason.tr()
                : AppStrings.cancellationReason.tr(),
            fontSize: 12.sp,
            fontWeight: FontWeight.bold,
            color: colors.danger,
          ),
          SizedBox(height: 4.h),
          AppText(
            text: reason,
            fontSize: 11.5.sp,
            color: colors.ink,
            height: 1.3,
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(PlaySpotColors colors) {
    Color color;
    String text;

    switch (widget.booking.status) {
      case BookingStatus.upcoming:
        color = colors.success;
        text = AppStrings.bookingStatusUpcoming.tr();
        break;
      case BookingStatus.pending:
        color = colors.warning;
        text = AppStrings.bookingStatusPending.tr();
        break;
      case BookingStatus.cancelled:
        color = colors.danger;
        text = AppStrings.bookingStatusCancelled.tr();
        break;
      default:
        color = colors.inkSecondary;
        text = AppStrings.bookingStatusCompleted.tr();
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: AppText(
        text: text,
        fontSize: 10.sp,
        fontWeight: FontWeight.bold,
        color: color,
      ),
    );
  }

  Widget _buildCountdownBanner(PlaySpotColors colors) {
    final now = DateTime.now();
    final diff = widget.booking.startDateTime.difference(now);
    final hours = diff.inHours;
    final mins = diff.inMinutes % 60;
    final timeFormatted = diff.isNegative
        ? AppStrings.today.tr()
        : [
            if (hours > 0) "$hours ${AppStrings.hoursShort.tr()}",
            "$mins ${AppStrings.minutesShort.tr()}",
          ].join(' ');

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(vertical: 8.h),
      decoration: BoxDecoration(
        color: colors.surfaceSunken,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppText(
            text: "${AppStrings.startsIn.tr()} ",
            fontSize: 12.sp,
            color: colors.inkSecondary,
          ),
          AppText(
            text: timeFormatted,
            fontSize: 12.sp,
            fontWeight: FontWeight.bold,
            color: colors.accent,
          ),
        ],
      ),
    );
  }

  Widget _buildLatePolicyBanner(PlaySpotColors colors) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: colors.warningSoft,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: colors.warning.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                color: colors.warning,
                size: 16.sp,
              ),
              SizedBox(width: 6.w),
              Expanded(
                child: AppText(
                  text: AppStrings.lateArrivalPolicyTitle.tr(),
                  fontSize: 12.sp,
                  fontWeight: FontWeight.bold,
                  color: colors.warning,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          SizedBox(height: 4.h),
          AppText(
            text: AppStrings.lateArrivalPolicyDesc.tr(),
            fontSize: 11.sp,
            color: colors.inkSecondary,
            height: 1.3,
            overflow: TextOverflow.visible,
          ),
          if (widget.booking.status == BookingStatus.pending) ...[
            SizedBox(height: 8.h),
            Container(
              padding: EdgeInsets.all(8.w),
              decoration: BoxDecoration(
                color: colors.accentSoft,
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.check_circle_outline_rounded,
                    color: colors.accent,
                    size: 14.sp,
                  ),
                  SizedBox(width: 6.w),
                  Expanded(
                    child: AppText(
                      text: AppStrings.bookingStatusPendingDesc.tr(),
                      fontSize: 11.sp,
                      color: colors.accent,
                      overflow: TextOverflow.visible,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildReceiptButton({
    required bool isPrimary,
    required PlaySpotColors colors,
  }) {
    final hasProofImage =
        widget.booking.proofImageUrl != null &&
        widget.booking.proofImageUrl!.trim().isNotEmpty;

    return Tooltip(
      message: AppStrings.bookingDetailsAndReceipt.tr(),
      child: InkWell(
        onTap: () => BookingReceiptDialog.show(context, widget.booking),
        borderRadius: BorderRadius.circular(12.r),
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: isPrimary ? colors.accentSoft : colors.surfaceSunken,
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(
              color: isPrimary
                  ? colors.accent.withValues(alpha: 0.4)
                  : colors.border,
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                Icons.receipt_long_rounded,
                color: isPrimary ? colors.accent : colors.inkSecondary,
                size: 22.sp,
              ),
              if (hasProofImage)
                Positioned(
                  top: 7.h,
                  right: 7.w,
                  child: Container(
                    width: 8.w,
                    height: 8.w,
                    decoration: BoxDecoration(
                      color: colors.success,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
