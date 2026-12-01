import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:go_router/go_router.dart';
import '../../../../art_core/app_strings.dart';
import '../../../../art_core/router/router_keys.dart';
import '../../../../art_core/theme/app_colors.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/buttons/back_button_widget.dart';
import '../../../../art_core/widgets/layout/app_loader.dart';
import '../../../../art_core/widgets/layout/app_state_view.dart';
import '../../../../art_core/widgets/layout/app_refresh_indicator.dart';
import '../../../../art_core/widgets/layout/glass_container.dart';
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
              return AppRefreshIndicator(
                onRefresh: () async {
                  await context.read<TournamentHistoryCubit>().loadHistory();
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(height: 120.h),
                    Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            TablerIcons.trophy_off,
                            size: 64.sp,
                            color: AppColors.textSecondary.withValues(
                              alpha: 0.5,
                            ),
                          ),
                          SizedBox(height: 16.h),
                          AppText(
                            text: AppStrings.noResults.tr(),
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 16.sp,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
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

                  return InkWell(
                    onTap: () {
                      if (tournament != null) {
                        context.pushNamed(
                          RouterKeys.tournamentDetails,
                          pathParameters: {'id': tournament.id},
                        );
                      }
                    },
                    borderRadius: BorderRadius.circular(16.r),
                    child: GlassContainer(
                      padding: EdgeInsets.all(16.w),
                      borderRadius: 16,
                      blur: 10,
                      borderColor: AppColors.neonPurple.withValues(alpha: 0.35),
                      color: AppColors.cardBackground.withValues(alpha: 0.5),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: AppText(
                                  text: tournamentTitle,
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16.sp,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              SizedBox(width: 8.w),
                              GlassContainer(
                                borderRadius: 20,
                                blur: 8,
                                padding: EdgeInsets.symmetric(
                                  horizontal: 10.w,
                                  vertical: 4.h,
                                ),
                                borderColor: AppColors.neonBlue.withValues(
                                  alpha: 0.4,
                                ),
                                color: AppColors.neonBlue.withValues(
                                  alpha: 0.15,
                                ),
                                child: AppText(
                                  text: participant.paymentStatus
                                      .toLocalizedName(),
                                  color: AppColors.neonBlue,
                                  fontSize: 11.sp,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 8.h),
                          Row(
                            children: [
                              Icon(
                                TablerIcons.device_gamepad,
                                size: 14.sp,
                                color: AppColors.textSecondary,
                              ),
                              SizedBox(width: 4.w),
                              Flexible(
                                child: AppText(
                                  text: gameName,
                                  color: AppColors.textSecondary,
                                  fontSize: 13.sp,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              SizedBox(width: 16.w),
                              Icon(
                                TablerIcons.building,
                                size: 14.sp,
                                color: AppColors.textSecondary,
                              ),
                              SizedBox(width: 4.w),
                              Flexible(
                                child: AppText(
                                  text: loungeName,
                                  color: AppColors.textSecondary,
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
                                  color: AppColors.textSecondary,
                                  fontSize: 12.sp,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              SizedBox(width: 8.w),
                              AppText(
                                text: participant.status.toLocalizedName(),
                                color: AppColors.success,
                                fontWeight: FontWeight.bold,
                                fontSize: 12.sp,
                              ),
                            ],
                          ),
                        ],
                      ),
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
