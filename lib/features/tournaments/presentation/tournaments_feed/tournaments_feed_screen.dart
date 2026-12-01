import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:go_router/go_router.dart';

import '../../../../art_core/app_strings.dart';
import '../../../../art_core/router/router_keys.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/buttons/app_button.dart';
import '../../../../art_core/widgets/buttons/back_button_widget.dart';
import '../../../../art_core/widgets/buttons/res/button_behavior.dart';
import '../../../../art_core/widgets/buttons/res/button_content.dart';
import '../../../../art_core/widgets/buttons/res/button_style_config.dart';
import '../../../../art_core/widgets/chips/play_spot_filter_pill.dart';
import '../../../../art_core/widgets/layout/app_loader.dart';
import '../../../../art_core/widgets/layout/app_refresh_indicator.dart';
import '../../../../art_core/widgets/layout/app_state_view.dart';
import '../../../../art_core/widgets/text/app_text.dart';
import '../../../../art_core/widgets/text_field/app_text_field.dart';
import '../widgets/tournament_card.dart';
import 'tournaments_feed_cubit.dart';
import 'tournaments_feed_state.dart';

class TournamentsFeedScreen extends StatefulWidget {
  const TournamentsFeedScreen({super.key});

  @override
  State<TournamentsFeedScreen> createState() => _TournamentsFeedScreenState();
}

class _TournamentsFeedScreenState extends State<TournamentsFeedScreen> {
  final TextEditingController _searchController = TextEditingController();

  static const List<String> _statusFilters = [
    'All',
    'registration_open',
    'check_in_open',
    'in_progress',
    'completed',
  ];

  @override
  void initState() {
    super.initState();
    context.read<TournamentsFeedCubit>().loadTournaments();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(
        backgroundColor: colors.canvas,
        elevation: 0,
        leading: const BackButtonWidget(),
        title: AppText(
          text: AppStrings.tournaments.tr(),
          style: TextStyle(
            color: colors.ink,
            fontSize: 20.sp,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          BlocSelector<TournamentsFeedCubit, TournamentsFeedState, String?>(
            selector: (state) => state.selectedStatus,
            builder: (context, selectedStatus) => PopupMenuButton<String>(
              tooltip: AppStrings.filterByStatus.tr(),
              icon: Icon(
                Icons.filter_list,
                color: selectedStatus == null
                    ? colors.inkSecondary
                    : colors.accent,
              ),
              color: colors.surface,
              onSelected: (status) => context
                  .read<TournamentsFeedCubit>()
                  .filterByStatus(status == 'All' ? null : status),
              itemBuilder: (context) => _statusFilters.map((status) {
                final selected = (selectedStatus ?? 'All') == status;
                return PopupMenuItem<String>(
                  value: status,
                  child: Row(
                    children: [
                      Expanded(
                        child: AppText(
                          text: _getLocalizedStatus(status),
                          color: selected ? colors.accent : colors.ink,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                      if (selected)
                        Icon(Icons.check, color: colors.accent, size: 18.sp),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
          Padding(
            padding: EdgeInsetsDirectional.only(end: 12.w),
            child: Center(
              child: Tooltip(
                message: AppStrings.myTournamentHistory.tr(),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12.r),
                  onTap: () {
                    context.pushNamed(RouterKeys.tournamentHistory);
                  },
                  child: Container(
                    width: 40.w,
                    height: 40.w,
                    decoration: BoxDecoration(
                      color: colors.accentSoft,
                      borderRadius: BorderRadius.circular(12.r),
                      border: Border.all(
                        color: colors.accent.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Center(
                      child: Icon(
                        TablerIcons.history,
                        color: colors.accent,
                        size: 20.sp,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
        centerTitle: false,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Location Prompt Banner
            BlocSelector<TournamentsFeedCubit, TournamentsFeedState, bool>(
              selector: (state) => state.isLocationDisabled,
              builder: (context, isLocationDisabled) {
                if (!isLocationDisabled) return const SizedBox.shrink();
                return Container(
                  width: double.infinity,
                  margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 4.h),
                  padding: EdgeInsets.symmetric(
                    horizontal: 12.w,
                    vertical: 10.h,
                  ),
                  decoration: BoxDecoration(
                    color: colors.accentSoft,
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(
                      color: colors.accent.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        TablerIcons.location_off,
                        color: colors.accent,
                        size: 20.sp,
                      ),
                      SizedBox(width: 10.w),
                      Expanded(
                        child: AppText(
                          text: AppStrings.enableLocationForNearbyTournaments
                              .tr(),
                          style: TextStyle(
                            color: colors.ink,
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),

            // Search Input
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: _searchController,
                builder: (context, value, child) {
                  return AppTextField(
                    controller: _searchController,
                    hint: AppStrings.searchTournamentsHint.tr(),
                    prefixIcon: TablerIcons.search,
                    suffixIcon: value.text.isNotEmpty
                        ? IconButton(
                            icon: Icon(
                              Icons.clear,
                              color: colors.inkSecondary,
                              size: 18.sp,
                            ),
                            onPressed: () {
                              _searchController.clear();
                              context
                                  .read<TournamentsFeedCubit>()
                                  .onSearchChanged('');
                            },
                          )
                        : null,
                    onChanged: context
                        .read<TournamentsFeedCubit>()
                        .onSearchChanged,
                  );
                },
              ),
            ),

            // Game Filter Pills
            BlocBuilder<TournamentsFeedCubit, TournamentsFeedState>(
              buildWhen: (before, after) =>
                  before.availableGames != after.availableGames ||
                  before.selectedGame != after.selectedGame,
              builder: (context, state) {
                if (state.availableGames.isEmpty) {
                  return const SizedBox.shrink();
                }
                final List<String?> games = [null, ...state.availableGames];
                return SizedBox(
                  height: 44.h,
                  child: ListView.separated(
                    padding: EdgeInsets.symmetric(horizontal: 16.w),
                    scrollDirection: Axis.horizontal,
                    itemCount: games.length,
                    separatorBuilder: (context, index) => SizedBox(width: 8.w),
                    itemBuilder: (context, index) {
                      final game = games[index];
                      final isSelected = state.selectedGame == game;
                      return PlaySpotFilterPill(
                        label: game ?? AppStrings.all.tr(),
                        selected: isSelected,
                        onTap: () {
                          context.read<TournamentsFeedCubit>().filterByGame(
                            game,
                          );
                        },
                      );
                    },
                  ),
                );
              },
            ),
            SizedBox(height: 8.h),

            // Results Count & Clear Filters
            BlocBuilder<TournamentsFeedCubit, TournamentsFeedState>(
              buildWhen: (before, after) =>
                  before.tournaments != after.tournaments ||
                  before.selectedGame != after.selectedGame ||
                  before.selectedStatus != after.selectedStatus ||
                  before.searchQuery != after.searchQuery,
              builder: (context, state) =>
                  state.tournaments.isEmpty &&
                      state.selectedGame == null &&
                      state.selectedStatus == null &&
                      state.searchQuery.isEmpty
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: EdgeInsetsDirectional.fromSTEB(
                        16.w,
                        2.h,
                        16.w,
                        4.h,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: AppText(
                              text: AppStrings.tournamentResultsCount.tr(
                                namedArgs: {
                                  'count': '${state.tournaments.length}',
                                },
                              ),
                              color: colors.inkSecondary,
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (state.selectedGame != null ||
                              state.selectedStatus != null ||
                              state.searchQuery.isNotEmpty)
                            AppButton(
                              content: ButtonContent(
                                label: AppStrings.clearTournamentFilters.tr(),
                              ),
                              behavior: TapBehavior(
                                onTap: () {
                                  _searchController.clear();
                                  context
                                      .read<TournamentsFeedCubit>()
                                      .clearFilters();
                                },
                              ),
                              buttonConfig: ButtonConfig(
                                width: 112.w,
                                height: 34.h,
                                backgroundColor: Colors.transparent,
                                textStyle: TextStyle(
                                  color: colors.accent,
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
            ),

            // Tournaments List / Loader / Empty / Error
            Expanded(
              child: BlocBuilder<TournamentsFeedCubit, TournamentsFeedState>(
                buildWhen: (previous, current) =>
                    previous.status != current.status ||
                    previous.tournaments != current.tournaments ||
                    previous.errorMessage != current.errorMessage,
                builder: (context, state) {
                  if (state.status == TournamentsFeedStatus.loading &&
                      state.tournaments.isEmpty) {
                    return const Center(child: AppLoader(size: 40));
                  }

                  if (state.status == TournamentsFeedStatus.failure &&
                      state.tournaments.isEmpty) {
                    return AppStateView.error(
                      title:
                          state.errorMessage ??
                          AppStrings.somethingWentWrong.tr(),
                      onRetry: () {
                        context.read<TournamentsFeedCubit>().loadTournaments(
                          isRefresh: true,
                        );
                      },
                    );
                  }

                  if (state.tournaments.isEmpty) {
                    return LayoutBuilder(
                      builder: (context, constraints) => AppRefreshIndicator(
                        onRefresh: () => context
                            .read<TournamentsFeedCubit>()
                            .loadTournaments(isRefresh: true),
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            SizedBox(
                              height: constraints.maxHeight,
                              child: AppStateView.empty(
                                title: AppStrings.noTournamentsFound,
                                icon: TablerIcons.trophy_off,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return AppRefreshIndicator(
                    onRefresh: () async {
                      await context
                          .read<TournamentsFeedCubit>()
                          .loadTournaments(isRefresh: true);
                    },
                    child: ListView.builder(
                      padding: EdgeInsets.symmetric(
                        horizontal: 16.w,
                        vertical: 8.h,
                      ),
                      itemCount: state.tournaments.length,
                      itemBuilder: (context, index) {
                        final tournament = state.tournaments[index];
                        return TournamentCard(
                          tournament: tournament,
                          onTap: () {
                            context.pushNamed(
                              RouterKeys.tournamentDetails,
                              pathParameters: {'id': tournament.id},
                            );
                          },
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getLocalizedStatus(String key) {
    switch (key) {
      case 'All':
        return AppStrings.all.tr();
      case 'registration_open':
        return AppStrings.registrationOpen.tr();
      case 'check_in_open':
        return AppStrings.checkInOpen.tr();
      case 'in_progress':
        return AppStrings.tournamentInProgress.tr();
      case 'completed':
        return AppStrings.tournamentCompleted.tr();
      default:
        return key;
    }
  }
}
