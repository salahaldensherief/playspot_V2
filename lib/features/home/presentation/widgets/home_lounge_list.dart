import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/cards/lounge_card.dart';
import 'package:playspot/art_core/widgets/layout/app_loader.dart';
import 'package:playspot/art_core/widgets/layout/app_state_view.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/features/home/presentation/home_cubit.dart';
import 'package:playspot/features/home/presentation/home_state.dart';

class HomeLoungeList extends StatelessWidget {
  const HomeLoungeList({super.key});

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final colors = PlaySpotColors.of(context);

    return BlocBuilder<HomeCubit, HomeState>(
      buildWhen: (previous, current) =>
          previous.isLoungesLoading != current.isLoungesLoading ||
          previous.status != current.status ||
          previous.nearestLounges != current.nearestLounges ||
          previous.sortType != current.sortType ||
          previous.layoutMode != current.layoutMode ||
          previous.selectedCity != current.selectedCity ||
          previous.selectedCategoryIds != current.selectedCategoryIds ||
          previous.hasLocation != current.hasLocation ||
          previous.searchRadiusKm != current.searchRadiusKm,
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

        // L-03: Only show the full-screen error view when there are no cached
        // lounges to display. If lounges are already loaded, keep rendering
        // them below an inline retry banner.
        if (state.status == HomeStatus.failure && lounges.isEmpty) {
          return SliverAppStateView(
            type: AppStateViewType.error,
            title: AppStrings.somethingWentWrong,
            onRetry: () => context.read<HomeCubit>().getHomeData(),
          );
        }

        if (lounges.isEmpty) {
          final hasAreaFilter =
              (state.selectedCity != null && state.selectedCity!.isNotEmpty) ||
              state.hasLocation;
          final hasRadiusFilter =
              state.hasLocation &&
              (state.selectedCity == null || state.selectedCity!.isEmpty) &&
              state.searchRadiusKm != null;
          final hasCategoryFilter = state.selectedCategoryIds.isNotEmpty;

          // L-02 & L-08: Distinguish radius-bounded empty state, area-filtered
          // empty state, and unfiltered empty state.
          final String emptyTitle;
          final String actionLabel;
          final VoidCallback onAction;

          if (hasRadiusFilter) {
            emptyTitle = AppStrings.noLoungesWithinRadius.tr(
              args: [state.searchRadiusKm!.toInt().toString()],
            );
            actionLabel = AppStrings.searchFurther.tr();
            onAction = () => context.read<HomeCubit>().widenSearchRadius();
          } else if (hasAreaFilter || hasCategoryFilter) {
            emptyTitle = AppStrings.noLoungesFound.tr();
            actionLabel = AppStrings.allLounges.tr();
            onAction = () => context.read<HomeCubit>().clearFilters();
          } else {
            emptyTitle = AppStrings.noLoungesAvailable.tr();
            actionLabel = AppStrings.retry.tr();
            onAction = () => context.read<HomeCubit>().getHomeData();
          }

          return SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 40.h),
              child: AppStateView.empty(
                icon: Icons.search_off_rounded,
                title: emptyTitle,
                actionLabel: actionLabel,
                onAction: onAction,
              ),
            ),
          );
        }

        final showInlineFailureBanner = state.status == HomeStatus.failure;
        final isGrid = state.layoutMode == LoungeLayoutMode.grid;
        final crossAxisCount = isGrid ? (screenWidth >= 900 ? 3 : 2) : 1;

        final Widget listSliver;
        if (crossAxisCount == 1) {
          listSliver = SliverPadding(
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
        } else {
          listSliver = SliverPadding(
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
        }

        if (!showInlineFailureBanner) return listSliver;

        return SliverMainAxisGroup(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 12.h),
                child: Container(
                  key: const Key('home_refresh_failure_banner'),
                  padding: EdgeInsets.symmetric(
                    horizontal: 12.w,
                    vertical: 10.h,
                  ),
                  decoration: BoxDecoration(
                    color: colors.dangerSoft,
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(
                      color: colors.danger.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.wifi_off_rounded,
                        size: 18.sp,
                        color: colors.danger,
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: AppText(
                          text: AppStrings.refreshFailedBanner.tr(),
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w600,
                          color: colors.ink,
                        ),
                      ),
                      InkWell(
                        onTap: () => context.read<HomeCubit>().getHomeData(),
                        borderRadius: BorderRadius.circular(8.r),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 8.w,
                            vertical: 6.h,
                          ),
                          child: AppText(
                            text: AppStrings.retry.tr(),
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w700,
                            color: colors.danger,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            listSliver,
          ],
        );
      },
    );
  }
}
