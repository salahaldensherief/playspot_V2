import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:go_router/go_router.dart';

import '../../../../art_core/app_strings.dart';
import '../../../../art_core/router/router_keys.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/animations/play_spot_entrance.dart';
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
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: const BackButtonWidget(),
        title: AppText(
          text: AppStrings.tournaments.tr(),
          style: TextStyle(
            color: colors.ink,
            fontSize: 19.sp,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          Padding(
            padding: EdgeInsetsDirectional.only(end: 14.w),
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
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(12.r),
                      border: Border.all(color: colors.border),
                      boxShadow: colors.cardShadow,
                    ),
                    child: Center(
                      child: Icon(
                        TablerIcons.history,
                        color: colors.ink,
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
            // Location Banner
            BlocSelector<TournamentsFeedCubit, TournamentsFeedState, bool>(
              selector: (state) => state.isLocationDisabled,
              builder: (context, isLocationDisabled) {
                if (!isLocationDisabled) return const SizedBox.shrink();
                return Container(
                  width: double.infinity,
                  margin: EdgeInsets.fromLTRB(16.w, 4.h, 16.w, 8.h),
                  padding: EdgeInsets.symmetric(
                    horizontal: 12.w,
                    vertical: 10.h,
                  ),
                  decoration: BoxDecoration(
                    color: colors.accentSoft,
                    borderRadius: BorderRadius.circular(14.r),
                    border: Border.all(
                      color: colors.accent.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        TablerIcons.location_off,
                        color: colors.accent,
                        size: 18.sp,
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

            // Full-Pill Search Bar (1:1 with Design Board 51885)
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 10.h),
              child: Container(
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: colors.border),
                  boxShadow: colors.cardShadow,
                ),
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _searchController,
                  builder: (context, value, child) {
                    return TextField(
                      controller: _searchController,
                      onChanged: context
                          .read<TournamentsFeedCubit>()
                          .onSearchChanged,
                      style: TextStyle(
                        color: colors.ink,
                        fontSize: 13.5.sp,
                        fontWeight: FontWeight.w500,
                      ),
                      decoration: InputDecoration(
                        hintText: AppStrings.searchTournamentsHint.tr(),
                        hintStyle: TextStyle(
                          color: colors.inkMuted,
                          fontSize: 13.5.sp,
                        ),
                        prefixIcon: Icon(
                          TablerIcons.search,
                          color: colors.inkMuted,
                          size: 18.sp,
                        ),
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
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 16.w,
                          vertical: 12.h,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

            // Status Filter Pills Row (1:1 with Design Board 51885)
            BlocSelector<TournamentsFeedCubit, TournamentsFeedState, String?>(
              selector: (state) => state.selectedStatus,
              builder: (context, selectedStatus) {
                return SizedBox(
                  height: 38.h,
                  child: ListView.separated(
                    padding: EdgeInsets.symmetric(horizontal: 16.w),
                    scrollDirection: Axis.horizontal,
                    itemCount: _statusFilters.length,
                    separatorBuilder: (context, index) => SizedBox(width: 8.w),
                    itemBuilder: (context, index) {
                      final status = _statusFilters[index];
                      final isSelected = (selectedStatus ?? 'All') == status;
                      return PlaySpotFilterPill(
                        label: _getLocalizedStatus(status),
                        selected: isSelected,
                        onTap: () {
                          context.read<TournamentsFeedCubit>().filterByStatus(
                            status == 'All' ? null : status,
                          );
                        },
                      );
                    },
                  ),
                );
              },
            ),

            // Game Filter Pills (when available)
            BlocBuilder<TournamentsFeedCubit, TournamentsFeedState>(
              buildWhen: (before, after) =>
                  before.availableGames != after.availableGames ||
                  before.selectedGame != after.selectedGame,
              builder: (context, state) {
                if (state.availableGames.isEmpty) {
                  return SizedBox(height: 8.h);
                }
                final List<String?> games = [null, ...state.availableGames];
                return Padding(
                  padding: EdgeInsets.only(top: 8.h, bottom: 4.h),
                  child: SizedBox(
                    height: 36.h,
                    child: ListView.separated(
                      padding: EdgeInsets.symmetric(horizontal: 16.w),
                      scrollDirection: Axis.horizontal,
                      itemCount: games.length,
                      separatorBuilder: (context, index) =>
                          SizedBox(width: 8.w),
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
                  ),
                );
              },
            ),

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
                        4.h,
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

            // Feed List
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
                      padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 24.h),
                      itemCount: state.tournaments.length,
                      itemBuilder: (context, index) {
                        final tournament = state.tournaments[index];
                        return PlaySpotEntrance(
                          index: index,
                          child: TournamentCard(
                            tournament: tournament,
                            isFeatured: index == 0,
                            onTap: () {
                              context.pushNamed(
                                RouterKeys.tournamentDetails,
                                pathParameters: {'id': tournament.id},
                              );
                            },
                          ),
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
