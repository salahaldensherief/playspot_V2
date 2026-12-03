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
import '../../domain/entities/tournament_entity.dart';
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
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: const BackButtonWidget(),
        title: AppText(
          text: AppStrings.myTournamentHistory.tr(),
          style: TextStyle(
            color: colors.ink,
            fontSize: 18.sp,
            fontWeight: FontWeight.w800,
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

            final totalCount = state.participations.length;
            final checkedInCount = state.participations
                .where(
                  (p) =>
                      p.participant.checkedIn ||
                      p.participant.status == ParticipantStatus.confirmed,
                )
                .length;
            final completedCount = state.participations
                .where(
                  (p) => p.tournament?.status == TournamentStatus.completed,
                )
                .length;

            return AppRefreshIndicator(
              onRefresh: () async {
                await context.read<TournamentHistoryCubit>().loadHistory();
              },
              child: ListView.builder(
                padding: EdgeInsets.all(16.w),
                itemCount: state.participations.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return Column(
                      children: [
                        // 3-Column Stats Trio — 1:1 with Screen 04 of Design Board 51885
                        Row(
                          children: [
                            Expanded(
                              child: PlaySpotSurfaceCard(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 8.w,
                                  vertical: 12.h,
                                ),
                                borderRadius: 18,
                                child: Column(
                                  children: [
                                    AppText(
                                      text: '$totalCount',
                                      color: colors.ink,
                                      fontSize: 18.sp,
                                      fontWeight: FontWeight.w800,
                                    ),
                                    SizedBox(height: 2.h),
                                    AppText(
                                      text: AppStrings.tournaments.tr(),
                                      color: colors.inkMuted,
                                      fontSize: 10.5.sp,
                                      fontWeight: FontWeight.w600,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(width: 8.w),
                            Expanded(
                              child: PlaySpotSurfaceCard(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 8.w,
                                  vertical: 12.h,
                                ),
                                borderRadius: 18,
                                child: Column(
                                  children: [
                                    AppText(
                                      text: '$checkedInCount',
                                      color: colors.warning,
                                      fontSize: 18.sp,
                                      fontWeight: FontWeight.w800,
                                    ),
                                    SizedBox(height: 2.h),
                                    AppText(
                                      text: AppStrings.confirmed.tr(),
                                      color: colors.inkMuted,
                                      fontSize: 10.5.sp,
                                      fontWeight: FontWeight.w600,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(width: 8.w),
                            Expanded(
                              child: PlaySpotSurfaceCard(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 8.w,
                                  vertical: 12.h,
                                ),
                                borderRadius: 18,
                                child: Column(
                                  children: [
                                    AppText(
                                      text: '$completedCount',
                                      color: colors.success,
                                      fontSize: 18.sp,
                                      fontWeight: FontWeight.w800,
                                    ),
                                    SizedBox(height: 2.h),
                                    AppText(
                                      text: AppStrings.tournamentCompleted.tr(),
                                      color: colors.inkMuted,
                                      fontSize: 10.5.sp,
                                      fontWeight: FontWeight.w600,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 14.h),
                      ],
                    );
                  }
                  final item = state.participations[index - 1];
                  return Padding(
                    padding: EdgeInsets.only(bottom: 12.h),
                    child: _buildHistoryCard(context, colors, item),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHistoryCard(
    BuildContext context,
    PlaySpotColors colors,
    dynamic item,
  ) {
    final participant = item.participant;
    final tournament = item.tournament;
    final String tournamentTitle =
        tournament?.title ?? AppStrings.tournaments.tr();
    final String loungeName = tournament?.loungeName ?? '';
    final String gameName = tournament?.game ?? '';
    final DateTime? date = participant.createdAt ?? tournament?.startDate;
    final String formattedDate = date != null
        ? DateFormat.yMMMd(context.locale.toString()).format(date)
        : '—';
    final meta = [
      if (loungeName.isNotEmpty) loungeName,
      if (gameName.isNotEmpty) gameName,
    ].join(' · ');

    final bool isChampion =
        tournament?.championParticipantId != null &&
        tournament?.championParticipantId == participant.id;
    final bool isActiveOrConfirmed =
        participant.status == ParticipantStatus.confirmed ||
        participant.status == ParticipantStatus.checkedIn;
    final bool isNeutralStatus =
        participant.status == ParticipantStatus.eliminated ||
        participant.status == ParticipantStatus.withdrawn ||
        participant.status == ParticipantStatus.cancelled ||
        participant.status == ParticipantStatus.expired ||
        participant.status == ParticipantStatus.noShow;
    final Color linkColor = colors.isDark
        ? colors.secondaryAccent
        : colors.accent;

    return PlaySpotSurfaceCard(
      padding: EdgeInsets.all(15.w),
      borderRadius: 18,
      borderColor: isChampion ? colors.warning.withValues(alpha: 0.45) : null,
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
              PlaySpotStatusPill(
                label: isChampion
                    ? AppStrings.championBadge.tr()
                    : participant.status.toLocalizedName(),
                icon: isChampion ? Icons.emoji_events_rounded : null,
                foregroundColor: isChampion
                    ? colors.warning
                    : isActiveOrConfirmed
                        ? colors.success
                        : isNeutralStatus
                            ? colors.inkSecondary
                            : colors.warning,
                backgroundColor: isChampion
                    ? colors.warningSoft
                    : isActiveOrConfirmed
                        ? colors.successSoft
                        : isNeutralStatus
                            ? colors.surfaceSubtle
                            : colors.warningSoft,
                fontSize: 10.5,
              ),
              AppText(
                text: formattedDate,
                color: colors.inkMuted,
                fontSize: 11.sp,
                fontWeight: FontWeight.w600,
              ),
            ],
          ),
          SizedBox(height: 10.h),
          AppText(
            text: tournamentTitle,
            color: colors.ink,
            fontWeight: FontWeight.w800,
            fontSize: 15.5.sp,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (meta.isNotEmpty) ...[
            SizedBox(height: 3.h),
            AppText(
              text: meta,
              color: colors.inkSecondary,
              fontSize: 12.sp,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          SizedBox(height: 10.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              PlaySpotStatusPill(
                label: participant.paymentStatus.toLocalizedName(),
                foregroundColor:
                    participant.paymentStatus == PaymentStatus.approved
                        ? colors.success
                        : linkColor,
                backgroundColor:
                    participant.paymentStatus == PaymentStatus.approved
                        ? colors.successSoft
                        : colors.accentSoft,
                fontSize: 10.5,
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppText(
                    text: AppStrings.viewBracket.tr(),
                    color: linkColor,
                    fontSize: 11.5.sp,
                    fontWeight: FontWeight.w700,
                  ),
                  SizedBox(width: 4.w),
                  Icon(
                    Icons.arrow_forward_rounded,
                    color: linkColor,
                    size: 13.sp,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
