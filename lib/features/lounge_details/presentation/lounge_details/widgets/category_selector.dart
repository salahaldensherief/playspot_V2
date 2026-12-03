import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/app_sizes.dart';
import 'package:playspot/art_core/widgets/chips/play_spot_filter_pill.dart';
import 'package:playspot/art_core/widgets/shimmer/category_shimmer.dart';

import '../lounge_details_cubit.dart';
import '../lounge_details_state.dart';

class CategorySelector extends StatelessWidget {
  const CategorySelector({super.key});

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Container(
        height: 52 * MediaQuery.textScalerOf(context).scale(1),
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: BlocBuilder<LoungeDetailsCubit, LoungeDetailsState>(
          buildWhen: (previous, current) =>
              previous.status != current.status ||
              previous.deviceCategories != current.deviceCategories ||
              previous.selectedCategory != current.selectedCategory,
          builder: (context, state) {
            if (state.status == LoungeDetailsStatus.loading) {
              return const CategoryShimmer();
            }
            if (state.deviceCategories.isEmpty) return const SizedBox.shrink();

            final isArabic = context.locale.languageCode == 'ar';
            final itemCount = state.deviceCategories.length + 1;

            return ListView.separated(
              padding: EdgeInsets.symmetric(horizontal: AppSizes.screenPadding),
              scrollDirection: Axis.horizontal,
              itemCount: itemCount,
              separatorBuilder: (context, index) =>
                  SizedBox(width: AppSizes.w8),
              itemBuilder: (context, index) {
                final bool isAll = index == 0;
                final String id = isAll
                    ? ''
                    : state.deviceCategories[index - 1].id;
                final String name = isAll
                    ? AppStrings.all.tr()
                    : (isArabic
                          ? state.deviceCategories[index - 1].nameAr
                          : state.deviceCategories[index - 1].nameEn);

                final isSelected =
                    state.selectedCategory == id &&
                    (!isAll ||
                        state.discoverySelectionCleared ||
                        state.lounge?.discoveryActivityIds == null);

                return PlaySpotFilterPill(
                  label: name,
                  selected: isSelected,
                  onTap: () =>
                      context.read<LoungeDetailsCubit>().setCategory(id),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
