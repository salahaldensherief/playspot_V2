import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/animations/play_spot_entrance.dart';
import 'package:playspot/art_core/widgets/buttons/back_button_widget.dart';
import 'package:playspot/art_core/widgets/buttons/language_toggle_widget.dart';
import 'package:playspot/art_core/widgets/logo/logo_widget.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';

class AuthAppBar extends StatelessWidget {
  const AuthAppBar({
    super.key,
    this.title,
    this.subTitle,
    this.showBackButton = true,
    this.showLanguageToggle = true,
  });

  final String? title;
  final String? subTitle;
  final bool showBackButton;
  final bool showLanguageToggle;

  @override
  Widget build(BuildContext context) {
    EasyLocalization.of(context);
    final colors = PlaySpotColors.of(context);
    final canPop = showBackButton && context.canPop();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: colors.isDark
          ? SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.light,
              statusBarBrightness: Brightness.dark,
              systemNavigationBarColor: colors.canvas,
              systemNavigationBarIconBrightness: Brightness.light,
            )
          : SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.dark,
              statusBarBrightness: Brightness.light,
              systemNavigationBarColor: colors.canvas,
              systemNavigationBarIconBrightness: Brightness.dark,
            ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 6.h),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (canPop)
                    const BackButtonWidget()
                  else
                    SizedBox(width: 40.w),
                  if (showLanguageToggle)
                    const LanguageToggleWidget(isCompact: true)
                  else
                    SizedBox(width: 40.w),
                ],
              ),
              SizedBox(height: 14.h),
              PlaySpotEntrance(
                offsetY: 10,
                child: Column(
                  children: [
                    LogoWidget(
                      showWordmark: false,
                      width: 62.w,
                    ),
                    SizedBox(height: 14.h),
                    AppText(
                      text: title ?? AppStrings.createAnAcc.tr(),
                      textAlign: TextAlign.center,
                      fontSize: 24.sp,
                      fontWeight: FontWeight.w900,
                      color: colors.ink,
                    ),
                    if (subTitle case final String resolvedSub
                        when resolvedSub.isNotEmpty) ...[
                      SizedBox(height: 6.h),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12.w),
                        child: AppText(
                          text: resolvedSub,
                          textAlign: TextAlign.center,
                          fontSize: 13.5.sp,
                          fontWeight: FontWeight.w500,
                          color: colors.inkSecondary,
                          maxLines: 2,
                        ),
                      ),
                    ],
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
