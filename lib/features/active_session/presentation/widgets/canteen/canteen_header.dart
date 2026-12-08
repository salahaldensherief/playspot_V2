import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../../art_core/app_strings.dart';
import '../../../../../art_core/theme/play_spot_theme.dart';
import '../../../../../art_core/widgets/text/app_text.dart';

class CanteenHeader extends StatelessWidget {
  final String? stationSubtitle;
  final VoidCallback onClose;

  const CanteenHeader({
    super.key,
    required this.stationSubtitle,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final subtitle = stationSubtitle;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(height: 10.h),
        Center(
          child: Container(
            width: 44.w,
            height: 4.5.h,
            decoration: BoxDecoration(
              color: colors.borderStrong,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
        SizedBox(height: 12.h),
        Padding(
          padding: EdgeInsetsDirectional.symmetric(horizontal: 18.w),
          child: Row(
            children: [
              Container(
                width: 44.w,
                height: 44.w,
                decoration: BoxDecoration(
                  gradient: colors.primaryGradient,
                  borderRadius: BorderRadius.circular(14.r),
                  boxShadow: colors.accentButtonShadow,
                ),
                child: Center(
                  child: Icon(
                    Icons.restaurant_menu_rounded,
                    color: colors.onAccent,
                    size: 24.sp,
                  ),
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: AppText(
                            text: AppStrings.canteenMenu.tr(),
                            fontSize: 18.sp,
                            fontWeight: FontWeight.bold,
                            color: colors.ink,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 2.h),
                    AppText(
                      text: (subtitle != null && subtitle.isNotEmpty)
                          ? subtitle
                          : AppStrings.orderExtras.tr(),
                      fontSize: 11.5.sp,
                      color: colors.inkSecondary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: onClose,
                  child: Container(
                    width: 48.w,
                    height: 48.w,
                    alignment: Alignment.center,
                    child: Container(
                      width: 36.w,
                      height: 36.w,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.surfaceSubtle,
                        border: Border.all(color: colors.border),
                      ),
                      child: Icon(
                        Icons.close_rounded,
                        color: colors.inkSecondary,
                        size: 20.sp,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
