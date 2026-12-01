import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:go_router/go_router.dart';

import '../../../../art_core/app_strings.dart';
import '../../../../art_core/router/router_keys.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/badges/play_spot_status_pill.dart';
import '../../../../art_core/widgets/buttons/back_button_widget.dart';
import '../../../../art_core/widgets/cards/play_spot_surface_card.dart';
import '../../../../art_core/widgets/layout/app_loader.dart';
import '../../../../art_core/widgets/layout/app_refresh_indicator.dart';
import '../../../../art_core/widgets/layout/app_state_view.dart';
import '../../../../art_core/widgets/text/app_text.dart';
import 'tournament_history_cubit.dart';
import 'tournament_history_state.dart';

class TournamentHistoryScreen extends StatefulWidget {
  const TournamentHistoryScreen({super.key});

  @override
  State<TournamentHistoryScreen> createState() =>
      _TournamentHistoryScreenState();
}

class _TournamentHistoryScreenState extends State<TournamentHistoryScreen> {
  @override
  void initState() {
    super.initState();
    context.read<TournamentHistoryCubit>().loadHistory();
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
          text: AppStrings.myTournamentHistory.tr(),
          style: TextStyle(
            color: colors.ink,
            fontSize: 18.sp,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: BlocBuilder<TournamentHistoryCubit, TournamentHistoryState>(
          buildWhen: (prev, curr) =>
              prev.status != curr.status ||
              prev.participations != curr.participations ||
              prev.errorMessage != curr.errorMessage,
          builder: (context, state) {
            if (state.status == TournamentHistoryStatus.loading) {
              return const Center(child: AppLoader(size: 40));
            }

            if (state.status == TournamentHistoryStatus.failure) {
              return AppStateView.error(
                title: state.errorMessage ?? AppStrings.somethingWentWrong.tr(),
                onRetry: () =>
                    context.read<TournamentHistoryCubit>().loadHistory(),
              );
            }

            if (state.participations.isEmpty) {
              return LayoutBuilder(
                builder: (context, constraints) => AppRefreshIndicator(
                  onRefresh: () async {
                    await context.read<TournamentHistoryCubit>().loadHistory();
                  },
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      SizedBox(
                        height: constraints.maxHeight,
                        child: AppStateView.empty(
                          title: AppStrings.noResults,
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
                await context.read<TournamentHistoryCubit>().loadHistory();
              },
              child: ListView.separated(
                padding: EdgeInsets.all(16.w),
                itemCount: state.participations.length,
                separatorBuilder: (context, index) => SizedBox(height: 12.h),
                itemBuilder: (context, index) {
                  final item = state.participations[index];
                  final participant = item.participant;
                  final tournament = item.tournament;

                  final String tournamentTitle =
                      tournament?.title ?? AppStrings.tournaments.tr();
                  final String loungeName = tournament?.loungeName ?? '-';
                  final String gameName = tournament?.game ?? '-';
                  final DateTime? date =
                      participant.createdAt ?? tournament?.startDate;
                  final String formattedDate = date != null
                      ? DateFormat('yyyy-MM-dd').format(date)
                      : '-';

                  return PlaySpotSurfaceCard(
                    padding: EdgeInsets.all(16.w),
                    borderRadius: 16,
                    onTap: () {
                      if (tournament != null) {
                        context.pushNamed(
                          RouterKeys.tournamentDetails,
                          pathParameters: {'id': tournament.id},
                        );
                      }
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: AppText(
                                text: tournamentTitle,
                                color: colors.ink,
                                fontWeight: FontWeight.bold,
                                fontSize: 16.sp,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            SizedBox(width: 8.w),
                            PlaySpotStatusPill(
                              label: participant.paymentStatus
                                  .toLocalizedName(),
                              foregroundColor: colors.accent,
                              backgroundColor: colors.accentSoft,
                              fontSize: 11,
                            ),
                          ],
                        ),
                        SizedBox(height: 8.h),
                        Row(
                          children: [
                            Icon(
                              TablerIcons.device_gamepad,
                              size: 14.sp,
                              color: colors.inkMuted,
                            ),
                            SizedBox(width: 4.w),
                            Flexible(
                              child: AppText(
                                text: gameName,
                                color: colors.inkSecondary,
                                fontSize: 13.sp,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            SizedBox(width: 16.w),
                            Icon(
                              TablerIcons.building,
                              size: 14.sp,
                              color: colors.inkMuted,
                            ),
                            SizedBox(width: 4.w),
                            Flexible(
                              child: AppText(
                                text: loungeName,
                                color: colors.inkSecondary,
                                fontSize: 13.sp,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 8.h),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: AppText(
                                text:
                                    '${AppStrings.bookingDate.tr()}: $formattedDate',
                                color: colors.inkMuted,
                                fontSize: 12.sp,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            SizedBox(width: 8.w),
                            PlaySpotStatusPill(
                              label: participant.status.toLocalizedName(),
                              foregroundColor: colors.success,
                              backgroundColor: colors.successSoft,
                              fontSize: 11,
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}
