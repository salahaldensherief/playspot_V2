import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/theme/app_colors.dart';
import 'package:playspot/art_core/theme/theme_mode_controller.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';

/// Explicit, persisted appearance control. The selected theme is applied by the
/// app root; this widget never holds a second copy of the setting.
class ThemeModeSelector extends StatelessWidget {
  const ThemeModeSelector({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: ThemeModeController.instance,
      builder: (context, _) {
        final mode = ThemeModeController.instance.mode;
        return Container(
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
          decoration: BoxDecoration(
            color: colors.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(20.r),
            border: Border.all(color: colors.outlineVariant),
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
                    color: AppColors.primary,
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: AppText(
                      text: AppStrings.appearance.tr(),
                      fontSize: 13.sp,
                      fontWeight: FontWeight.bold,
                      color: colors.onSurface,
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
                    color: colors.onSurfaceVariant,
                  ),
                ],
              ),
              SizedBox(height: 10.h),
              SegmentedButton<ThemeMode>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: ThemeMode.system,
                    icon: Icon(Icons.brightness_auto_outlined, size: 16),
                    label: AppText(text: AppStrings.themeSystem.tr()),
                  ),
                  ButtonSegment(
                    value: ThemeMode.light,
                    icon: Icon(Icons.light_mode_outlined, size: 16),
                    label: AppText(text: AppStrings.themeLight.tr()),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    icon: Icon(Icons.dark_mode_outlined, size: 16),
                    label: AppText(text: AppStrings.themeDark.tr()),
                  ),
                ],
                selected: {mode},
                onSelectionChanged: (selection) =>
                    ThemeModeController.instance.setMode(selection.first),
              ),
            ],
          ),
        );
      },
    );
  }
}
