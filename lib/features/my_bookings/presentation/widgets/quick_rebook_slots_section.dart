import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import '../quick_rebook_cubit.dart';
import '../quick_rebook_state.dart';

class QuickRebookSlotsSection extends StatelessWidget {
  final QuickRebookState state;

  const QuickRebookSlotsSection({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final today = DateTime.now();
    final firstDate = DateTime(today.year, today.month, today.day);
    final lastDate = DateTime(today.year, today.month, today.day + 30);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppButton(
          content: ButtonContent(
            label: DateFormat.yMMMEd(
              context.locale.languageCode,
            ).format(state.selectedDate),
            icon: Icon(
              Icons.calendar_month_outlined,
              size: 18.sp,
              color: colors.accent,
            ),
          ),
          buttonConfig: ButtonConfig(
            height: 46.h,
            backgroundColor: colors.surfaceSubtle,
            borderColor: colors.border,
            borderRadius: 999,
            textStyle: TextStyle(
              color: colors.ink,
              fontSize: 13.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          behavior: ButtonBehavior.tap(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: state.selectedDate,
                firstDate: firstDate,
                lastDate: lastDate,
              );
              if (picked != null && context.mounted) {
                await context.read<QuickRebookCubit>().changeDate(picked);
              }
            },
          ),
        ),
        SizedBox(height: 10.h),
        if (state.suggestedDates.length > 1) ...[
          AppText(
            text: AppStrings.suggestedAlternativeDates.tr(),
            fontSize: 12.sp,
            fontWeight: FontWeight.w600,
            color: colors.inkSecondary,
          ),
          SizedBox(height: 8.h),
          SizedBox(
            height: 40.h,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: state.suggestedDates.length,
              separatorBuilder: (_, _) => SizedBox(width: 8.w),
              itemBuilder: (context, index) {
                final date = state.suggestedDates[index];
                final isSelected =
                    date.year == state.selectedDate.year &&
                    date.month == state.selectedDate.month &&
                    date.day == state.selectedDate.day;
                final dateStr = DateFormat('E, d MMM').format(date);

                return GestureDetector(
                  onTap: () =>
                      context.read<QuickRebookCubit>().changeDate(date),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: EdgeInsets.symmetric(
                      horizontal: 12.w,
                      vertical: 6.h,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? colors.accentSoft
                          : colors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: isSelected ? colors.accent : colors.border,
                      ),
                    ),
                    child: Center(
                      child: AppText(
                        text: dateStr,
                        fontSize: 11.sp,
                        fontWeight: isSelected
                            ? FontWeight.bold
                            : FontWeight.normal,
                        color: isSelected ? colors.accent : colors.inkSecondary,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          SizedBox(height: 12.h),
        ],
        AppText(
          text: AppStrings.quickRebookNearestSlots.tr(),
          fontSize: 13.sp,
          fontWeight: FontWeight.bold,
          color: colors.ink,
        ),
        SizedBox(height: 10.h),
        if (state.availableSlots.isEmpty)
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(12.w),
            decoration: BoxDecoration(
              color: colors.surfaceSubtle,
              borderRadius: BorderRadius.circular(14.r),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.schedule_rounded,
                  color: colors.inkSecondary,
                  size: 16.sp,
                ),
                SizedBox(width: 8.w),
                Expanded(
                  child: AppText(
                    text: AppStrings.quickRebookNoSlots.tr(),
                    fontSize: 11.sp,
                    color: colors.inkSecondary,
                  ),
                ),
              ],
            ),
          )
        else
          SizedBox(
            height: 44.h,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: state.availableSlots.length,
              separatorBuilder: (_, _) => SizedBox(width: 8.w),
              itemBuilder: (context, index) {
                final slot = state.availableSlots[index];
                final isSelected = state.selectedSlot == slot;

                return GestureDetector(
                  onTap: () =>
                      context.read<QuickRebookCubit>().selectSlot(slot),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: EdgeInsets.symmetric(
                      horizontal: 14.w,
                      vertical: 8.h,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? colors.accentSoft
                          : colors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(14.r),
                      border: Border.all(
                        color: isSelected ? colors.accent : colors.border,
                      ),
                    ),
                    child: Center(
                      child: AppText(
                        text: slot.format(context),
                        fontSize: 12.sp,
                        fontWeight: isSelected
                            ? FontWeight.bold
                            : FontWeight.normal,
                        color: isSelected ? colors.accent : colors.ink,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
