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
    final colors = PlaySpotColors.of(context);
    return AnimatedBuilder(
      animation: ThemeModeController.instance,
      builder: (context, _) {
        final mode = ThemeModeController.instance.mode;
        return Container(
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(20.r),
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
                      fontSize: 13.sp,
                      fontWeight: FontWeight.bold,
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
                    fontSize: 11.sp,
                    color: colors.inkSecondary,
                  ),
                ],
              ),
              SizedBox(height: 10.h),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<ThemeMode>(
                  showSelectedIcon: false,
                  style: ButtonStyle(
                    backgroundColor: WidgetStateProperty.resolveWith((states) {
                      if (states.contains(WidgetState.selected)) {
                        return colors.accentSoft;
                      }
                      return colors.surfaceSunken;
                    }),
                    foregroundColor: WidgetStateProperty.resolveWith((states) {
                      if (states.contains(WidgetState.selected)) {
                        return colors.accent;
                      }
                      return colors.inkSecondary;
                    }),
                    side: WidgetStatePropertyAll(
                      BorderSide(color: colors.border),
                    ),
                  ),
                  segments: [
                    ButtonSegment(
                      value: ThemeMode.system,
                      icon: const Icon(Icons.brightness_auto_outlined, size: 16),
                      label: AppText(
                        text: AppStrings.themeSystem.tr(),
                        fontSize: 11.sp,
                        color: mode == ThemeMode.system
                            ? colors.accent
                            : colors.inkSecondary,
                      ),
                    ),
                    ButtonSegment(
                      value: ThemeMode.light,
                      icon: const Icon(Icons.light_mode_outlined, size: 16),
                      label: AppText(
                        text: AppStrings.themeLight.tr(),
                        fontSize: 11.sp,
                        color: mode == ThemeMode.light
                            ? colors.accent
                            : colors.inkSecondary,
                      ),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      icon: const Icon(Icons.dark_mode_outlined, size: 16),
                      label: AppText(
                        text: AppStrings.themeDark.tr(),
                        fontSize: 11.sp,
                        color: mode == ThemeMode.dark
                            ? colors.accent
                            : colors.inkSecondary,
                      ),
                    ),
                  ],
                  selected: {mode},
                  onSelectionChanged: (selection) =>
                      ThemeModeController.instance.setMode(selection.first),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
