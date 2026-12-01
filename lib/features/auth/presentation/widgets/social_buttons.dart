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
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w),
      child: Column(
        children: [
          const SizedBox(height: 20.0),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: _socialMediaContainer(
                  colors: colors,
                  image: AssetsManager.google,
                  onTap: googleOnTap,
                ),
              ),
              SizedBox(width: 8.0.w),
              Expanded(
                child: _socialMediaContainer(
                  colors: colors,
                  image: AssetsManager.facebook,
                  onTap: facebookOnTap,
                ),
              ),
              if (!kIsWeb && Platform.isIOS) ...[
                SizedBox(width: 8.0.w),
                Expanded(
                  child: _socialMediaContainer(
                    colors: colors,
                    image: AssetsManager.appleDark,
                    onTap: appleOnTap,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 20.0),
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 1,
                  color: colors.border,
                ),
              ),
              SizedBox(width: 10.0.w),
              AppText(
                text: AppStrings.or.tr(),
                color: colors.inkSecondary,
                fontSize: 12.0.sp,
              ),
              SizedBox(width: 10.0.w),
              Expanded(
                child: Container(
                  height: 1,
                  color: colors.border,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _socialMediaContainer({
    required PlaySpotColors colors,
    String? image,
    void Function()? onTap,
  }) {
    return GestureDetector(
      onTap: onTap ?? () {},
      child: Container(
        height: 50.0.h,
        decoration: BoxDecoration(
          color: colors.isDark ? Colors.transparent : colors.surface,
          borderRadius: BorderRadius.circular(12.0),
          border: Border.all(
            color: colors.border,
            width: colors.isDark ? 0.5 : 1.0,
          ),
          boxShadow: colors.isDark ? const [] : colors.cardShadow,
        ),
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: SvgIconWidget(
            path: image ?? "",
            height: 20.h,
            width: 20.w,
            matchTextDirection: false,
          ),
        ),
      ),
    );
  }
}
