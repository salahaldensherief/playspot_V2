import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../../art_core/app_strings.dart';
import '../../../../../art_core/theme/play_spot_theme.dart';
import '../../../../../art_core/widgets/text/app_text.dart';
import '../quick_rebook_cubit.dart';
import '../quick_rebook_state.dart';

class QuickRebookAddonsSection extends StatelessWidget {
  final QuickRebookState state;

  const QuickRebookAddonsSection({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    if (state.availableExtras.isEmpty) {
      return const SizedBox.shrink();
    }

    final colors = PlaySpotColors.of(context);
    final isArabic = context.locale.languageCode == 'ar';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText(
          text: AppStrings.previousAddons.tr(),
          fontSize: 13.sp,
          fontWeight: FontWeight.bold,
          color: colors.ink,
        ),
        SizedBox(height: 10.h),
        Container(
          padding: EdgeInsets.all(14.w),
          decoration: BoxDecoration(
            color: colors.surfaceSubtle,
            borderRadius: BorderRadius.circular(18.r),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            children: state.availableExtras.map((extra) {
              final quantity = state.selectedAddonQuantities[extra.id] ?? 0;
              final name = isArabic ? extra.nameAr : extra.nameEn;

              return Padding(
                padding: EdgeInsets.symmetric(vertical: 4.h),
                child: Row(
                  children: [
                    Icon(
                      Icons.local_cafe_outlined,
                      color: colors.inkSecondary,
                      size: 16.sp,
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppText(
                            text: name,
                            fontSize: 12.sp,
                            color: colors.ink,
                          ),
                          AppText(
                            text:
                                '${extra.price.toStringAsFixed(0)} ${AppStrings.egp.tr()}',
                            fontSize: 10.sp,
                            color: colors.inkSecondary,
                          ),
                        ],
                      ),
                    ),
                    if (quantity > 0) ...[
                      _buildQuantityButton(
                        colors,
                        icon: Icons.remove,
                        onTap: () => context
                            .read<QuickRebookCubit>()
                            .updateAddonQuantity(extra.id, quantity - 1),
                      ),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6.w),
                        child: AppText(
                          text: quantity.toString(),
                          fontSize: 12.sp,
                          fontWeight: FontWeight.bold,
                          color: colors.ink,
                        ),
                      ),
                    ],
                    _buildQuantityButton(
                      colors,
                      icon: Icons.add,
                      isPrimary: true,
                      onTap: () => context
                          .read<QuickRebookCubit>()
                          .updateAddonQuantity(extra.id, quantity + 1),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildQuantityButton(
    PlaySpotColors colors, {
    required IconData icon,
    required VoidCallback onTap,
    bool isPrimary = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        child: Center(
          child: Container(
            padding: EdgeInsets.all(6.w),
            decoration: BoxDecoration(
              color: isPrimary ? colors.accentSoft : colors.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: isPrimary
                    ? colors.accent.withValues(alpha: 0.3)
                    : colors.border,
              ),
            ),
            child: Icon(
              icon,
              color: isPrimary ? colors.accent : colors.ink,
              size: 14.sp,
            ),
          ),
        ),
      ),
    );
  }
}
