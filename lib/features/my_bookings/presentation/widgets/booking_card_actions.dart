import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/directions_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import '../../data/models/booking_model.dart';
import 'booking_receipt_dialog.dart';
import 'quick_rebook_bottom_sheet.dart';

class BookingCardActions extends StatelessWidget {
  final BookingModel booking;
  final bool isUpcoming;
  final bool isCancelling;
  final VoidCallback? onCancel;

  const BookingCardActions({
    super.key,
    required this.booking,
    required this.isUpcoming,
    required this.isCancelling,
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final directions = DirectionsButton(
      lat: booking.lat,
      lng: booking.lng,
      height: 48,
      isPrimary: isUpcoming,
    );
    final showDirections =
        isUpcoming || booking.mapsLink != null || booking.lat != null;
    final action = isUpcoming
        ? AppButton(
            content: ButtonContent(label: AppStrings.cancel.tr()),
            behavior: ButtonBehavior.tap(
              isEnabled: !isCancelling,
              isLoading: isCancelling,
              onTap: onCancel,
            ),
            buttonConfig: ButtonConfig(
              height: 48,
              borderRadius: 999,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              backgroundColor: colors.dangerSoft,
              borderColor: colors.danger.withValues(alpha: 0.28),
              textStyle: TextStyle(
                color: colors.danger,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          )
        : AppButton(
            content: ButtonContent(
              label: AppStrings.rebook.tr(),
              icon: Icon(
                Icons.refresh_rounded,
                size: 17,
                color: colors.onAccent,
              ),
            ),
            behavior: ButtonBehavior.tap(
              onTap: () => QuickRebookBottomSheet.show(context, booking),
            ),
            buttonConfig: ButtonConfig(
              height: 48,
              gradient: colors.primaryGradient,
              borderRadius: 999,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              textStyle: TextStyle(
                color: colors.onAccent,
                fontWeight: FontWeight.w700,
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
                child: _buildReceiptButton(context, isPrimary: isUpcoming),
              ),
            ],
          );
        }
        return Row(
          children: [
            if (showDirections) ...[
              Expanded(flex: 3, child: directions),
              const SizedBox(width: 8),
            ],
            _buildReceiptButton(context, isPrimary: isUpcoming),
            const SizedBox(width: 8),
            Expanded(flex: 2, child: action),
          ],
        );
      },
    );
  }

  Widget _buildReceiptButton(
    BuildContext context, {
    required bool isPrimary,
  }) {
    final colors = PlaySpotColors.of(context);
    final proofUrl = booking.proofImageUrl;
    final hasProofImage = proofUrl != null && proofUrl.trim().isNotEmpty;

    return Tooltip(
      message: AppStrings.bookingDetailsAndReceipt.tr(),
      child: InkWell(
        onTap: () => BookingReceiptDialog.show(context, booking),
        customBorder: const CircleBorder(),
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: isPrimary ? colors.accentSoft : colors.surfaceSunken,
            shape: BoxShape.circle,
            border: Border.all(
              color: isPrimary
                  ? colors.accent.withValues(alpha: 0.32)
                  : colors.border,
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                Icons.receipt_long_rounded,
                color: isPrimary
                    ? (colors.isDark ? colors.secondaryAccent : colors.accent)
                    : colors.inkSecondary,
                size: 19.sp,
              ),
              if (hasProofImage)
                PositionedDirectional(
                  top: 8.h,
                  end: 8.w,
                  child: Container(
                    width: 8.w,
                    height: 8.w,
                    decoration: BoxDecoration(
                      color: colors.success,
                      shape: BoxShape.circle,
                      border: Border.all(color: colors.surface, width: 1.5),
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
