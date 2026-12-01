import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/app_sizes.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/features/lounge_details/data/models/room_model.dart';

class BookingRoomsChips extends StatelessWidget {
  final List<RoomModel> rooms;

  const BookingRoomsChips({super.key, required this.rooms});

  @override
  Widget build(BuildContext context) {
    if (rooms.isEmpty) return const SizedBox.shrink();

    final colors = PlaySpotColors.of(context);
    final isArabic = context.locale.languageCode == 'ar';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        12.verticalSpace,
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: rooms.map((r) {
              final hasPromo = r.hasActivePromo && r.promoDiscountValue > 0;
              final promoTag =
                  r.getPromoTag(isArabic) ??
                  AppStrings.bookingPromoFallback.tr();

              return Container(
                margin: EdgeInsetsDirectional.only(end: 10.w),
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(AppSizes.r12),
                  border: Border.all(
                    color: hasPromo
                        ? colors.warning
                        : colors.accent.withValues(alpha: 0.4),
                    width: hasPromo ? 1.2 : 1.0,
                  ),
                  boxShadow: colors.cardShadow,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.meeting_room_outlined,
                      size: 16.sp,
                      color: hasPromo ? colors.warning : colors.accent,
                    ),
                    8.horizontalSpace,
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            AppText(
                              text: r.getDisplayTitle(isArabic),
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w600,
                              color: colors.ink,
                            ),
                            if (hasPromo) ...[
                              6.horizontalSpace,
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 6.w,
                                  vertical: 2.h,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.warning,
                                  borderRadius: BorderRadius.circular(6.r),
                                ),
                                child: AppText(
                                  text: promoTag,
                                  fontSize: 8.sp,
                                  fontWeight: FontWeight.w900,
                                  color: colors.isDark
                                      ? Colors.black
                                      : Colors.white,
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (hasPromo) ...[
                          2.verticalSpace,
                          Row(
                            children: [
                              AppText(
                                text:
                                    "${r.hourlyRateSingle.toInt()} ${AppStrings.egp.tr()}",
                                style: TextStyle(
                                  color: colors.inkMuted,
                                  fontSize: 10.sp,
                                  fontWeight: FontWeight.bold,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                              6.horizontalSpace,
                              AppText(
                                text:
                                    "${r.effectivePriceSingle.toInt()} ${AppStrings.egp.tr()}",
                                fontSize: 11.sp,
                                fontWeight: FontWeight.bold,
                                color: colors.success,
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
        20.verticalSpace,
      ],
    );
  }
}
