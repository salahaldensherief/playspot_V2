import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/art_core/widgets/cards/lounge_card.dart';
import 'package:playspot/art_core/widgets/layout/app_loader.dart';
import 'package:playspot/art_core/widgets/layout/app_state_view.dart';
import 'package:playspot/features/home/presentation/home_cubit.dart';
import 'package:playspot/features/home/presentation/home_state.dart';

class HomeLoungeList extends StatelessWidget {
  const HomeLoungeList({super.key});

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;

    return BlocBuilder<HomeCubit, HomeState>(
      buildWhen: (previous, current) =>
          previous.isLoungesLoading != current.isLoungesLoading ||
          previous.status != current.status ||
          previous.nearestLounges != current.nearestLounges ||
          previous.sortType != current.sortType ||
          previous.layoutMode != current.layoutMode,
      builder: (context, state) {
        if (state.isLoungesLoading ||
            (state.status == HomeStatus.loading &&
                state.nearestLounges.isEmpty)) {
          return const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: AppLoader(size: 40)),
            ),
          );
        }

        final lounges = state.nearestLounges;

        if (state.status == HomeStatus.failure) {
          return SliverAppStateView(
            type: AppStateViewType.error,
            title: AppStrings.somethingWentWrong,
            onRetry: () => context.read<HomeCubit>().getHomeData(),
          );
        }

        if (lounges.isEmpty) {
          final hasFilter =
              state.selectedCity != null ||
              state.selectedCategoryIds.isNotEmpty;
          return SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 40.h),
              child: AppStateView.empty(
                icon: Icons.search_off_rounded,
                title: AppStrings.noLoungesFound.tr(),
                actionLabel: hasFilter
                    ? AppStrings.allLounges.tr()
                    : AppStrings.retry.tr(),
                onAction: () {
                  if (hasFilter) {
                    context.read<HomeCubit>().clearFilters();
                  } else {
                    context.read<HomeCubit>().getHomeData();
                  }
                },
              ),
            ),
          );
        }

        final isGrid = state.layoutMode == LoungeLayoutMode.grid;
        final crossAxisCount = isGrid ? (screenWidth >= 900 ? 3 : 2) : 1;

        if (crossAxisCount == 1) {
          return SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: 16.w),
            sliver: SliverList.separated(
              itemCount: lounges.length,
              separatorBuilder: (context, index) => SizedBox(height: 16.h),
              itemBuilder: (context, index) {
                final lounge = lounges[index];
                final heroTag = 'lounge_${lounge.id}_main';
                return SizedBox(
                  height: 264.h,
                  child: LoungeCard(
                    key: ValueKey(lounge.id),
                    lounge: lounge,
                    heroTag: heroTag,
                    onTap: () {
                      context.pushNamed(
                        RouterKeys.loungeDetails,
                        extra: {'lounge': lounge, 'heroTag': heroTag},
                      );
                    },
                  ),
                );
              },
            ),
          );
        }

        return SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: 16.w),
          sliver: SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              crossAxisSpacing: 12.w,
              mainAxisSpacing: 12.h,
              mainAxisExtent: 204.h,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final lounge = lounges[index];
                final heroTag = 'lounge_${lounge.id}_main';
                return LoungeCard(
                  key: ValueKey(lounge.id),
                  lounge: lounge,
                  heroTag: heroTag,
                  compact: true,
                  onTap: () {
                    context.pushNamed(
                      RouterKeys.loungeDetails,
                      extra: {'lounge': lounge, 'heroTag': heroTag},
                    );
                  },
                );
              },
              childCount: lounges.length,
              findChildIndexCallback: (Key key) {
                if (key is ValueKey<String>) {
                  final index = lounges.indexWhere((l) => l.id == key.value);
                  return index != -1 ? index : null;
                }
                return null;
              },
            ),
          ),
        );
      },
    );
  }
}
