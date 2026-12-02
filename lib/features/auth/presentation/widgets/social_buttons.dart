import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:easy_localization/easy_localization.dart';

import '../../../../art_core/app_strings.dart';
import '../../../../art_core/assets_manager.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/svg_icon/svg_icon_widget.dart';
import '../../../../art_core/widgets/text/app_text.dart';

class SocialButtons extends StatelessWidget {
  final void Function()? googleOnTap;
  final void Function()? facebookOnTap;
  final void Function()? appleOnTap;

  const SocialButtons({
    super.key,
    this.googleOnTap,
    this.appleOnTap,
    this.facebookOnTap,
  });

  @override
  Widget build(BuildContext context) {
    EasyLocalization.of(context);
    final colors = PlaySpotColors.of(context);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _socialMediaContainer(
                colors: colors,
                image: AssetsManager.google,
                label: AppStrings.googleLabel.tr(),
                onTap: googleOnTap,
              ),
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: _socialMediaContainer(
                colors: colors,
                image: AssetsManager.facebook,
                label: AppStrings.facebookLabel.tr(),
                onTap: facebookOnTap,
              ),
            ),
            if (!kIsWeb && Platform.isIOS) ...[
              SizedBox(width: 10.w),
              Expanded(
                child: _socialMediaContainer(
                  colors: colors,
                  image: AssetsManager.appleDark,
                  label: '',
                  onTap: appleOnTap,
                ),
              ),
            ],
          ],
        ),
        SizedBox(height: 14.h),
        Row(
          children: [
            Expanded(child: Container(height: 1, color: colors.border)),
            SizedBox(width: 10.w),
            AppText(
              text: AppStrings.or.tr(),
              color: colors.inkMuted,
              fontSize: 11.sp,
              fontWeight: FontWeight.w600,
            ),
            SizedBox(width: 10.w),
            Expanded(child: Container(height: 1, color: colors.border)),
          ],
        ),
      ],
    );
  }

  Widget _socialMediaContainer({
    required PlaySpotColors colors,
    required String label,
    String? image,
    void Function()? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14.r),
        child: Container(
          height: 46.h,
          padding: EdgeInsets.symmetric(horizontal: 10.w),
          decoration: BoxDecoration(
            color: colors.accentSoft,
            borderRadius: BorderRadius.circular(14.r),
            border: Border.all(color: colors.border),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SvgIconWidget(
                path: image ?? '',
                height: 18.w,
                width: 18.w,
                matchTextDirection: false,
              ),
              if (label.isNotEmpty) ...[
                SizedBox(width: 7.w),
                Flexible(
                  child: AppText(
                    text: label,
                    color: colors.isDark
                        ? colors.secondaryAccent
                        : colors.accent,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w700,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
