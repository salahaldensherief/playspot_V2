import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/core/constants/booking_status.dart';
import '../../data/models/booking_model.dart';
import 'booking_activity_summary.dart';
import 'booking_card_actions.dart';
import 'booking_card_notice_callout.dart';
import 'booking_card_schedule_strip.dart';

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
    final location = widget.booking.loungeLocation.trim();
    final playMode = widget.booking.playMode;
    final spaceType = widget.booking.spaceType?.trim();
    final roomName = widget.booking.roomName.trim();
    final screenSize = widget.booking.screenSize.trim();
    final roomSpecsParts = <String>[
      if (spaceType != null && spaceType.isNotEmpty) spaceType,
      if (roomName.isNotEmpty) roomName,
      if (playMode != null)
        '(${playMode == 'single' ? AppStrings.singlePlay.tr() : AppStrings.multiPlay.tr()})',
      if (widget.booking.controllersCount > 0)
        '${widget.booking.controllersCount} ${AppStrings.controllers.tr()}',
      if (screenSize.isNotEmpty) screenSize,
    ];
    final roomSpecsText = roomSpecsParts.join(' · ');

    return AnimatedContainer(
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      padding: EdgeInsets.all(15.w),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(
          color: _showHighlight ? colors.accent : colors.border,
          width: _showHighlight ? 1.5 : 1.0,
        ),
        boxShadow: _showHighlight
            ? [
                BoxShadow(
                  color: colors.accent.withValues(alpha: 0.22),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ]
            : colors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      text: widget.booking.loungeName,
                      fontSize: 17.sp,
                      fontWeight: FontWeight.w800,
                      color: colors.ink,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (location.isNotEmpty) ...[
                      SizedBox(height: 3.h),
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            color: colors.inkMuted,
                            size: 13.5.sp,
                          ),
                          SizedBox(width: 4.w),
                          Expanded(
                            child: AppText(
                              text: location,
                              fontSize: 12.sp,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              color: colors.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(width: 10.w),
              _buildStatusBadge(colors),
            ],
          ),

          SizedBox(height: 10.h),
          _buildPaymentMetaLine(colors),
          SizedBox(height: 12.h),

          BookingCardScheduleStrip(
            booking: widget.booking,
            isUpcoming: isUpcoming,
          ),

          BookingActivitySummary(booking: widget.booking),

          if (roomSpecsText.isNotEmpty) ...[
            SizedBox(height: 10.h),
            Row(
              children: [
                Icon(
                  Icons.sports_esports_outlined,
                  size: 15.sp,
                  color: colors.inkMuted,
                ),
                SizedBox(width: 7.w),
                Expanded(
                  child: AppText(
                    text: roomSpecsText,
                    fontSize: 12.5.sp,
                    color: colors.inkSecondary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],

          _buildCancellationReasonBanner(colors),

          if (isUpcoming) ...[
            SizedBox(height: 12.h),
            BookingCardNoticeCallout(booking: widget.booking),
            SizedBox(height: 14.h),
          ] else
            SizedBox(height: 14.h),

          BookingCardActions(
            booking: widget.booking,
            isUpcoming: isUpcoming,
            isCancelling: widget.isCancelling,
            onCancel: widget.onCancel,
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentMetaLine(PlaySpotColors colors) {
    final paymentStatus = widget.booking.paymentStatus.toLowerCase();
    final (Color payColor, String payText) = switch (paymentStatus) {
      'paid' => (colors.success, AppStrings.paid.tr()),
      'partial' || 'partially_paid' => (
        colors.accent,
        AppStrings.partiallyPaid.tr(),
      ),
      'refunded' => (colors.secondaryAccent, AppStrings.refunded.tr()),
      'pending' => (colors.warning, AppStrings.verificationPending.tr()),
      _ => (colors.warning, AppStrings.unpaid.tr()),
    };

    final method = widget.booking.paymentMethod?.toLowerCase();
    final paymentMethodText = switch (method) {
      'cash' => AppStrings.cashAtLounge.tr(),
      'mixed' => AppStrings.mixedPayment.tr(),
      _ => AppStrings.manualTransfer.tr(),
    };

    return Wrap(
      spacing: 8.w,
      runSpacing: 6.h,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7.w,
              height: 7.w,
              decoration: BoxDecoration(
                color: payColor,
                shape: BoxShape.circle,
              ),
            ),
            SizedBox(width: 6.w),
            AppText(
              text: payText,
              fontSize: 12.sp,
              fontWeight: FontWeight.w600,
              color: payColor,
            ),
          ],
        ),
        AppText(text: '·', fontSize: 12.sp, color: colors.inkMuted),
        AppText(
          text: paymentMethodText,
          fontSize: 12.sp,
          color: colors.inkSecondary,
        ),
        if (widget.booking.isFirstBooking == true)
          Container(
            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
            decoration: BoxDecoration(
              color: colors.accentSoft,
              borderRadius: BorderRadius.circular(999),
            ),
            child: AppText(
              text: AppStrings.firstBooking.tr(),
              fontSize: 10.5.sp,
              fontWeight: FontWeight.w700,
              color: colors.accent,
            ),
          ),
      ],
    );
  }

  Widget _buildCancellationReasonBanner(PlaySpotColors colors) {
    final rejectionReason = widget.booking.rejectionReason?.trim();
    final cancellationReason = widget.booking.cancellationReason?.trim();
    final reason = (rejectionReason != null && rejectionReason.isNotEmpty)
        ? rejectionReason
        : cancellationReason;
    if (reason == null || reason.isEmpty) {
      return const SizedBox.shrink();
    }
    final isRejection =
        rejectionReason != null && rejectionReason.isNotEmpty;

    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(top: 10.h),
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: colors.dangerSoft,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: colors.danger.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText(
            text: isRejection
                ? AppStrings.rejectionReason.tr()
                : AppStrings.cancellationReason.tr(),
            fontSize: 12.sp,
            fontWeight: FontWeight.w700,
            color: colors.danger,
          ),
          SizedBox(height: 4.h),
          AppText(
            text: reason,
            fontSize: 11.5.sp,
            color: colors.ink,
            height: 1.35,
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(PlaySpotColors colors) {
    final (Color color, String text) = switch (widget.booking.status) {
      BookingStatus.upcoming => (
        colors.success,
        AppStrings.bookingStatusUpcoming.tr(),
      ),
      BookingStatus.pending => (
        colors.warning,
        AppStrings.bookingStatusPending.tr(),
      ),
      BookingStatus.cancelled => (
        colors.danger,
        AppStrings.bookingStatusCancelled.tr(),
      ),
      _ => (colors.inkSecondary, AppStrings.bookingStatusCompleted.tr()),
    };

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: colors.isDark ? 0.16 : 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: AppText(
        text: text,
        fontSize: 11.sp,
        fontWeight: FontWeight.w700,
        color: color,
      ),
    );
  }
}
