import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';

import '../../../features/home/data/models/lounge_model.dart';
import '../../app_strings.dart';
import '../../router/router_keys.dart';
import '../../theme/play_spot_theme.dart';
import '../badges/play_spot_status_pill.dart';
import '../images/app_images.dart';
import '../text/app_text.dart';

class SearchLoungeCard extends StatelessWidget {
  final LoungeModel lounge;
  const SearchLoungeCard({super.key, required this.lounge});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final isArabic = context.locale.languageCode == 'ar';
    final heroTag = 'lounge_${lounge.id}_search';
    final distance = lounge.getFormattedDistance(isArabic: isArabic);
    final location = lounge.city?.trim().isNotEmpty == true
        ? lounge.city!.trim()
        : (lounge.location?.trim() ?? '');
    final metaParts = <String>[
      if (location.isNotEmpty) location,
      if (lounge.rating > 0) lounge.rating.toStringAsFixed(1),
      if (distance.isNotEmpty) distance,
    ];
    final bool hasDiscount =
        lounge.isDiscountActive && lounge.discountPercentage > 0;
    final double discountedPrice = hasDiscount
        ? lounge.pricePerHour * (1 - (lounge.discountPercentage / 100))
        : lounge.pricePerHour;
    final discountLabel =
        lounge.getDiscountTitle(isArabic) ?? '-${lounge.discountPercentage.toInt()}%';
    final accentColor = colors.isDark ? colors.secondaryAccent : colors.accent;

    return GestureDetector(
      onTap: () {
        context.pushNamed(
          RouterKeys.loungeDetails,
          extra: {'lounge': lounge, 'heroTag': heroTag},
        );
      },
      child: Container(
        padding: EdgeInsets.all(10.w),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(18.r),
          border: Border.all(color: colors.border, width: 1),
          boxShadow: colors.cardShadow,
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Hero(
                tag: heroTag,
                child: AppImage(
                  urlImg: lounge.imageUrl,
                  width: 92.w,
                  height: 92.w,
                  fit: BoxFit.cover,
                  borderRadius: 12.r,
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: AppText(
                            text: lounge.name,
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w700,
                            color: colors.ink,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (hasDiscount) ...[
                          SizedBox(width: 6.w),
                          PlaySpotStatusPill(
                            label: discountLabel,
                            foregroundColor: colors.success,
                            backgroundColor: colors.successSoft,
                            fontSize: 10.5,
                          ),
                        ],
                      ],
                    ),
                    if (metaParts.isNotEmpty) ...[
                      SizedBox(height: 4.h),
                      Row(
                        children: [
                          if (lounge.rating > 0) ...[
                            Icon(
                              Icons.star_rounded,
                              color: colors.warning,
                              size: 13.sp,
                            ),
                            SizedBox(width: 3.w),
                          ],
                          Expanded(
                            child: AppText(
                              text: metaParts.join(' · '),
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w500,
                              color: colors.inkSecondary,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                    SizedBox(height: 6.h),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            if (hasDiscount) ...[
                              AppText(
                                text: '${lounge.pricePerHour.toInt()}',
                                style: TextStyle(
                                  fontSize: 11.sp,
                                  color: colors.inkMuted,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                              SizedBox(width: 4.w),
                            ],
                            AppText(
                              text:
                                  '${discountedPrice.toInt()} ${AppStrings.egp.tr()}',
                              fontSize: 14.sp,
                              fontWeight: FontWeight.w800,
                              color: hasDiscount ? colors.success : accentColor,
                            ),
                            SizedBox(width: 3.w),
                            AppText(
                              text: '/${AppStrings.hourUnit.tr()}',
                              fontSize: 11.sp,
                              fontWeight: FontWeight.w600,
                              color: colors.inkMuted,
                            ),
                          ],
                        ),
                        SizedBox(width: 6.w),
                        Flexible(
                          child: AppText(
                            text:
                                '${lounge.availableRooms} ${AppStrings.ps5RoomsAvailable.tr()}',
                            fontSize: 11.sp,
                            fontWeight: FontWeight.w600,
                            color: colors.inkMuted,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
