import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/widgets/layout/app_loader.dart';
import 'package:playspot/art_core/presentation/locale_cubit.dart';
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
            height: 60.h,
            child: const Center(child: AppLoader(size: 28)),
          );
        }

        if (state.categories.isEmpty) {
          return const SizedBox.shrink();
        }
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: 16.w),
          child: Row(
            children: [
              for (final category in state.categories)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: CategoryItem(
                    name: category.getName(isArabic),
                    icon: category.icon,
                    isSelected: state.selectedCategoryIds.contains(category.id),
                    onTap: () =>
                        context.read<HomeCubit>().toggleCategory(category.id),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
