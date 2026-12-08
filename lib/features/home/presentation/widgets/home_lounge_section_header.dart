import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/presentation/locale_cubit.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/features/home/presentation/home_cubit.dart';
import 'package:playspot/features/home/presentation/home_state.dart';

class HomeLoungeSectionHeader extends StatelessWidget {
  const HomeLoungeSectionHeader({super.key});

  @override
  Widget build(BuildContext context) {
    context.watch<LocaleCubit>();
    final colors = PlaySpotColors.of(context);
    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
        child: Row(
          children: [
            Expanded(
              child: AppText(
                text: AppStrings.allLounges.tr(),
                fontSize: 16.sp,
                fontWeight: FontWeight.bold,
                color: colors.ink,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            SizedBox(width: 8.w),
            const _LayoutModeToggle(),
            SizedBox(width: 6.w),
            const _SortToggle(),
          ],
        ),
      ),
    );
  }
}

class _LayoutModeToggle extends StatelessWidget {
  const _LayoutModeToggle();

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return BlocBuilder<HomeCubit, HomeState>(
      buildWhen: (previous, current) =>
          previous.layoutMode != current.layoutMode,
      builder: (context, state) {
        return Container(
          padding: EdgeInsets.all(3.w),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: colors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _LayoutIconItem(
                icon: Icons.view_agenda_outlined,
                isSelected: state.layoutMode == LoungeLayoutMode.list,
                onTap: () => context.read<HomeCubit>().changeLayoutMode(
                  LoungeLayoutMode.list,
                ),
              ),
              _LayoutIconItem(
                icon: Icons.grid_view_rounded,
                isSelected: state.layoutMode == LoungeLayoutMode.grid,
                onTap: () => context.read<HomeCubit>().changeLayoutMode(
                  LoungeLayoutMode.grid,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _LayoutIconItem extends StatelessWidget {
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _LayoutIconItem({
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: EdgeInsets.symmetric(vertical: 6.h, horizontal: 9.w),
        decoration: BoxDecoration(
          color: isSelected ? colors.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          boxShadow: const [],
        ),
        child: Icon(
          icon,
          size: 15.sp,
          color: isSelected ? colors.onAccent : colors.inkSecondary,
        ),
      ),
    );
  }
}

class _SortToggle extends StatelessWidget {
  const _SortToggle();

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return BlocBuilder<HomeCubit, HomeState>(
      buildWhen: (previous, current) =>
          previous.sortType != current.sortType ||
          previous.hasLocation != current.hasLocation,
      builder: (context, state) {
        final nearestEnabled = state.hasLocation;
        final effectiveTopRated =
            !nearestEnabled || state.sortType == LoungeSortType.topRated;
        return Container(
          padding: EdgeInsets.all(3.w),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: colors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _SortItem(
                label: nearestEnabled
                    ? AppStrings.nearest.tr()
                    : AppStrings.nearestLocationOff.tr(),
                isSelected: nearestEnabled && !effectiveTopRated,
                enabled: nearestEnabled,
                onTap: () => context.read<HomeCubit>().changeSortType(
                  LoungeSortType.nearest,
                ),
              ),
              _SortItem(
                label: AppStrings.topRated.tr(),
                isSelected: effectiveTopRated,
                onTap: () => context.read<HomeCubit>().changeSortType(
                  LoungeSortType.topRated,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SortItem extends StatelessWidget {
  final String label;
  final bool isSelected;
  final bool enabled;
  final VoidCallback onTap;

  const _SortItem({
    required this.label,
    required this.isSelected,
    this.enabled = true,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.55,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: EdgeInsets.symmetric(vertical: 6.h, horizontal: 11.w),
          decoration: BoxDecoration(
            color: isSelected ? colors.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            boxShadow: const [],
          ),
          child: AppText(
            text: label,
            fontSize: 11.5.sp,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
            color: isSelected ? colors.onAccent : colors.inkSecondary,
          ),
        ),
      ),
    );
  }
}
