import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/presentation/locale_cubit.dart';
import 'package:playspot/art_core/widgets/animations/play_spot_entrance.dart';
import 'package:playspot/art_core/widgets/layout/app_loader.dart';

import '../home_cubit.dart';
import '../home_state.dart';
import 'category_item.dart';

class ActivityCategories extends StatelessWidget {
  const ActivityCategories({super.key});

  @override
  Widget build(BuildContext context) {
    context.watch<LocaleCubit>();
    final isArabic = context.locale.languageCode == 'ar';
    return BlocBuilder<HomeCubit, HomeState>(
      buildWhen: (previous, current) =>
          previous.isCategoriesLoading != current.isCategoriesLoading ||
          previous.categories != current.categories ||
          previous.selectedCategoryIds != current.selectedCategoryIds,
      builder: (context, state) {
        if (state.categories.isEmpty && state.isCategoriesLoading) {
          return SizedBox(
            height: 118.h,
            child: const Center(child: AppLoader(size: 28)),
          );
        }

        if (state.categories.isEmpty) {
          return const SizedBox.shrink();
        }

        // Client-side guard: deduplicate games/activities by normalized name
        final seen = <String>{};
        final uniqueCategories = state.categories.where((cat) {
          final key = cat.getName(isArabic).trim().toLowerCase();
          return seen.add(key);
        }).toList();

        return SizedBox(
          height: 122.h,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: 16.w),
            itemCount: uniqueCategories.length,
            separatorBuilder: (_, _) => SizedBox(width: 10.w),
            itemBuilder: (context, index) {
              final category = uniqueCategories[index];
              return PlaySpotEntrance(
                index: index,
                offsetY: 10,
                child: CategoryItem(
                  name: category.getName(isArabic),
                  icon: category.icon,
                  imageUrl: category.imageUrl,
                  isSelected: state.selectedCategoryIds.contains(category.id),
                  onTap: () =>
                      context.read<HomeCubit>().toggleCategory(category.id),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
