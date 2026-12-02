import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/theme/theme_mode_controller.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';

/// Explicit, persisted appearance control. The selected theme is applied by the
/// app root; this widget never holds a second copy of the setting.
class ThemeModeSelector extends StatelessWidget {
  const ThemeModeSelector({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ThemeModeController.instance,
      builder: (context, _) {
        final colors = PlaySpotColors.of(context);
        final mode = ThemeModeController.instance.mode;
        return Container(
          padding: EdgeInsets.all(15.w),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(18.r),
            border: Border.all(color: colors.border),
            boxShadow: colors.cardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.contrast_rounded,
                    size: 18.sp,
                    color: colors.accent,
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: AppText(
                      text: AppStrings.appearance.tr(),
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.w700,
                      color: colors.ink,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  SizedBox(width: 8.w),
                  AppText(
                    text: switch (mode) {
                      ThemeMode.system => AppStrings.themeSystem.tr(),
                      ThemeMode.light => AppStrings.themeLight.tr(),
                      ThemeMode.dark => AppStrings.themeDark.tr(),
                    },
                    fontSize: 11.5.sp,
                    color: colors.inkSecondary,
                  ),
                ],
              ),
              SizedBox(height: 12.h),
              Container(
                padding: EdgeInsets.all(4.w),
                decoration: BoxDecoration(
                  color: colors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  children: [
                    for (final option in [
                      (
                        mode: ThemeMode.system,
                        label: AppStrings.themeSystem.tr(),
                        icon: Icons.brightness_auto_outlined,
                      ),
                      (
                        mode: ThemeMode.light,
                        label: AppStrings.themeLight.tr(),
                        icon: Icons.light_mode_outlined,
                      ),
                      (
                        mode: ThemeMode.dark,
                        label: AppStrings.themeDark.tr(),
                        icon: Icons.dark_mode_outlined,
                      ),
                    ])
                      Expanded(
                        child: GestureDetector(
                          onTap: () =>
                              ThemeModeController.instance.setMode(option.mode),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            constraints: const BoxConstraints(minHeight: 40),
                            padding: EdgeInsets.symmetric(
                              horizontal: 8.w,
                              vertical: 8.h,
                            ),
                            decoration: BoxDecoration(
                              color: mode == option.mode
                                  ? (colors.isDark
                                        ? colors.accent
                                        : colors.surface)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(999),
                              boxShadow: mode == option.mode && !colors.isDark
                                  ? colors.cardShadow
                                  : const [],
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  option.icon,
                                  size: 14.sp,
                                  color: mode == option.mode
                                      ? (colors.isDark
                                            ? colors.onAccent
                                            : colors.ink)
                                      : colors.inkSecondary,
                                ),
                                SizedBox(width: 4.w),
                                Flexible(
                                  child: AppText(
                                    text: option.label,
                                    fontSize: 11.5.sp,
                                    fontWeight: mode == option.mode
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: mode == option.mode
                                        ? (colors.isDark
                                              ? colors.onAccent
                                              : colors.ink)
                                        : colors.inkSecondary,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
