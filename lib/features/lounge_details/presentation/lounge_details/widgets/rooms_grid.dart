import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/app_sizes.dart';
import 'package:playspot/art_core/widgets/layout/app_state_view.dart';
import 'package:playspot/art_core/widgets/shimmer/room_card_shimmer.dart';
import '../lounge_details_cubit.dart';
import '../lounge_details_state.dart';
import 'room_card/room_card.dart';

class RoomsGrid extends StatelessWidget {
  const RoomsGrid({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LoungeDetailsCubit, LoungeDetailsState>(
      buildWhen: (previous, current) =>
          previous.status != current.status ||
          previous.isDateLoading != current.isDateLoading ||
          previous.availabilityLoadFailed != current.availabilityLoadFailed ||
          previous.rooms != current.rooms ||
          previous.selectedCategory != current.selectedCategory ||
          previous.discoverySelectionCleared !=
              current.discoverySelectionCleared ||
          previous.lounge?.discoveryActivityIds !=
              current.lounge?.discoveryActivityIds ||
          previous.selectedSpaceType != current.selectedSpaceType ||
          previous.deviceCategories != current.deviceCategories,
      builder: (context, state) {
        if (state.status == LoungeDetailsStatus.loading ||
            state.isDateLoading) {
          return SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: AppSizes.screenPadding),
            sliver: SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: AppSizes.w12,
                mainAxisSpacing: AppSizes.s12,
                mainAxisExtent: 130.h,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) => const RoomCardShimmer(),
                childCount: 4,
              ),
            ),
          );
        }

        if (state.status == LoungeDetailsStatus.error ||
            state.availabilityLoadFailed) {
          return SliverAppStateView(
            type: AppStateViewType.error,
            title: state.availabilityLoadFailed
                ? AppStrings.roomAvailabilityUnavailable
                : AppStrings.errorLoadingRooms,
            onRetry: () => context.read<LoungeDetailsCubit>().getLoungeDetails(
              state.lounge?.id ?? "",
            ),
          );
        }

        if (state.rooms.isEmpty || state.filteredRooms.isEmpty) {
          return SliverAppStateView(
            type: AppStateViewType.empty,
            title: AppStrings.loungeNoMatchingRooms,
            onRetry: () => context.read<LoungeDetailsCubit>().getLoungeDetails(
              state.lounge?.id ?? '',
            ),
          );
        }

        final filteredRooms = state.filteredRooms;

        return SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: AppSizes.screenPadding),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) => RoomCard(
                key: ValueKey(filteredRooms[index].id),
                room: filteredRooms[index],
              ),
              childCount: filteredRooms.length,
            ),
          ),
        );
      },
    );
  }
}
