import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/art_core/theme/play_spot_icons.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/cards/play_spot_surface_card.dart';
import 'package:playspot/art_core/widgets/svg_icon/play_spot_svg_icon.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/features/my_bookings/data/models/booking_model.dart';
import 'package:qr_flutter/qr_flutter.dart';

class BookingConfirmedDialog extends StatelessWidget {
  final BookingModel booking;

  const BookingConfirmedDialog({super.key, required this.booking});

  static Future<void> show(BuildContext context, BookingModel booking) {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => BookingConfirmedDialog(booking: booking),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: 24.w),
      child: PlaySpotSurfaceCard(
        borderRadius: 24,
        padding: EdgeInsets.all(24.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: EdgeInsets.all(16.w),
              decoration: BoxDecoration(
                color: colors.successSoft,
                shape: BoxShape.circle,
              ),
              child: PlaySpotSvgIcon(
                PlaySpotIcons.bookingCal,
                size: 52.sp,
              ),
            ),
            SizedBox(height: 16.h),
            AppText(
              text: AppStrings.bookingConfirmedTitle.tr(),
              fontSize: 20.sp,
              fontWeight: FontWeight.bold,
              color: colors.ink,
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 8.h),
            AppText(
              text: AppStrings.bookingPaymentApprovedQrHint.tr(),
              fontSize: 13.sp,
              color: colors.inkSecondary,
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 20.h),

            Container(
              padding: EdgeInsets.all(16.w),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20.r),
                border: Border.all(color: colors.border),
              ),
              child: QrImageView(
                data: 'playspot://booking/${booking.id}',
                version: QrVersions.auto,
                size: 180.w,
                gapless: false,
              ),
            ),
            SizedBox(height: 16.h),

            AppText(
              text: '${booking.loungeName} · ${booking.roomName}',
              fontSize: 14.sp,
              fontWeight: FontWeight.bold,
              color: colors.accent,
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 4.h),
            AppText(
              text: AppStrings.bookingIdLabel.tr(
                namedArgs: {'id': booking.id.toString()},
              ),
              fontSize: 12.sp,
              color: colors.inkSecondary,
            ),
            SizedBox(height: 24.h),

            AppButton(
              content: ButtonContent(label: AppStrings.viewMyBookings.tr()),
              buttonConfig: ButtonConfig(
                height: 48.h,
                gradient: colors.primaryGradient,
                borderRadius: 12.r,
              ),
              behavior: ButtonBehavior.tap(
                onTap: () {
                  Navigator.pop(context);
                  context.goNamed(RouterKeys.myBookings);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
