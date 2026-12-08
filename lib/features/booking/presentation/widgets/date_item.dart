import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../art_core/app_strings.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/text/app_text.dart';

class DateItem extends StatelessWidget {
  final DateTime date;
  final bool isSelected;
  final bool isToday;
  final VoidCallback onTap;

  const DateItem({
    super.key,
    required this.date,
    required this.isSelected,
    required this.isToday,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 96 * MediaQuery.textScalerOf(context).scale(1),
        decoration: BoxDecoration(
          color: isSelected
              ? (colors.isDark ? Colors.transparent : colors.accent)
              : colors.surface,
          borderRadius: BorderRadius.circular(15.r),
          border: Border.all(
            color: isSelected ? colors.accent : colors.border,
            width: isSelected ? 1.5 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: colors.accent.withValues(
                      alpha: colors.isDark ? 0.12 : 0.25,
                    ),
                    blurRadius: 10,
                    spreadRadius: 1,
                  ),
                ]
              : colors.cardShadow,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AppText(
              text: DateFormat(
                'EEE',
                context.locale.toLanguageTag(),
              ).format(date),
              fontSize: 12,
              color: isSelected
                  ? (colors.isDark
                        ? colors.ink
                        : colors.onAccent.withValues(alpha: 0.85))
                  : colors.inkSecondary,
            ),
            SizedBox(height: 4.h),
            AppText(
              text: date.day.toString(),
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: isSelected
                  ? (colors.isDark ? colors.accent : colors.onAccent)
                  : colors.ink,
            ),
            if (isToday) ...[
              SizedBox(height: 4.h),
              AppText(
                text: AppStrings.today.tr(),
                fontSize: 10,
                color: isSelected
                    ? (colors.isDark ? colors.accent : colors.onAccent)
                    : colors.accent,
                fontWeight: FontWeight.w600,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
