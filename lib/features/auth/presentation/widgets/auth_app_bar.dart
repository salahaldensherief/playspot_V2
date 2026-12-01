import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/app_colors.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/back_button_widget.dart';
import 'package:playspot/art_core/widgets/buttons/language_toggle_widget.dart';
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
          ? const SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.light,
              statusBarBrightness: Brightness.dark,
              systemNavigationBarColor: AppColors.scaffoldBackground,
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
          padding: EdgeInsets.only(top: 8.h),
          child: SizedBox(
            height: 180.h,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Background Glow
                Positioned.directional(
                  textDirection: Directionality.of(context),
                  top: -70.h,
                  start: 150.w,
                  end: 0,
                  child: Center(
                    child: Container(
                      width: 350.w,
                      height: 300.h,
                      decoration: BoxDecoration(
                        boxShadow: [
                          BoxShadow(
                            color: colors.isDark
                                ? AppColors.neonBlue
                                : colors.accent.withValues(alpha: 0.14),
                            blurRadius: 100.r,
                            spreadRadius: 30.r,
                          ),
                          BoxShadow(
                            color: colors.isDark
                                ? AppColors.neonPurple
                                : colors.secondaryAccent.withValues(
                                    alpha: 0.10,
                                  ),
                            blurRadius: 100.r,
                            spreadRadius: 30.r,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Back Button on start side
                if (canPop)
                  Positioned.directional(
                    textDirection: Directionality.of(context),
                    top: 16.h,
                    start: 16.w,
                    child: const BackButtonWidget(),
                  ),

                // Language Toggle on end side
                if (showLanguageToggle)
                  Positioned.directional(
                    textDirection: Directionality.of(context),
                    top: 16.h,
                    end: 16.w,
                    child: const LanguageToggleWidget(isCompact: true),
                  ),

                // Title & Subtitle Section
                Positioned.directional(
                  textDirection: Directionality.of(context),
                  bottom: 0,
                  start: 16.w,
                  end: 16.w,
                  child: Column(
                    children: [
                      AppText(
                        text: title ?? AppStrings.createAnAcc.tr(),
                        textAlign: TextAlign.center,
                        color: colors.ink,
                        fontSize: 28.sp,
                        fontWeight: FontWeight.bold,
                      ),
                      if (subTitle != null) ...[
                        SizedBox(height: 12.h),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 24.w),
                          child: AppText(
                            text: subTitle!,
                            textAlign: TextAlign.center,
                            color: colors.inkSecondary,
                            fontSize: 14.sp,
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
      ),
    );
  }
}
