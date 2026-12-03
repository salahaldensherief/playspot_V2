import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../art_core/app_strings.dart';
import '../../../../art_core/theme/play_spot_icons.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/buttons/app_button.dart';
import '../../../../art_core/widgets/buttons/res/button_behavior.dart';
import '../../../../art_core/widgets/buttons/res/button_content.dart';
import '../../../../art_core/widgets/buttons/res/button_style_config.dart';
import '../../../../art_core/widgets/layout/app_loader.dart';
import '../../../../art_core/widgets/layout/app_refresh_indicator.dart';
import '../../../../art_core/widgets/svg_icon/play_spot_svg_icon.dart';
import '../../../../art_core/widgets/text/app_text.dart';
import '../../domain/entities/active_session.dart';
import '../active_session_cubit.dart';
import '../active_session_state.dart';
import 'active_session_action_bar.dart';
import 'billing_breakdown.dart';
import 'lounge_review_bottom_sheet.dart';
import 'extend_session_button.dart';
import 'session_summary_card.dart';
import 'station_info.dart';
import 'timer_section.dart';
import 'upsell_suggestion_banner.dart';

class ActiveSessionBody extends StatelessWidget {
  const ActiveSessionBody({super.key});

  void _showReviewBottomSheet(BuildContext context, ActiveSession session) {
    final cubit = context.read<ActiveSessionCubit>();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      enableDrag: false,
      isDismissible: false,
      builder: (context) => LoungeReviewBottomSheet(
        loungeName: session.loungeName,
        onSubmit: (rating, comment) => cubit.submitReview(
          rating: rating,
          comment: comment,
          reviewSession: session,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ActiveSessionCubit, ActiveSessionState>(
      buildWhen: (prev, curr) =>
          prev.status != curr.status ||
          prev.session != curr.session ||
          prev.completedSession != curr.completedSession ||
          prev.errorMessage != curr.errorMessage,
      builder: (context, state) {
        final colors = PlaySpotColors.of(context);
        if (state.status == ActiveSessionStatus.loading ||
            state.status == ActiveSessionStatus.initial) {
          return const AppLoader(size: 40);
        }

        if (state.status == ActiveSessionStatus.error) {
          return Center(
            child: Padding(
              padding: EdgeInsets.all(20.w),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    color: colors.danger,
                    size: 48.sp,
                  ),
                  SizedBox(height: 16.h),
                  AppText(
                    text:
                        state.errorMessage ??
                        AppStrings.somethingWentWrong.tr(),
                    color: colors.ink,
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 16.h),
                  AppButton(
                    content: ButtonContent(label: AppStrings.retry.tr()),
                    behavior: ButtonBehavior.tap(
                      onTap: () => context
                          .read<ActiveSessionCubit>()
                          .loadActiveSession(),
                    ),
                    buttonConfig: ButtonConfig.gradient(
                      gradient: colors.primaryGradient,
                      glowColor: colors.accent,
                      height: 48.h,
                      padding: EdgeInsets.symmetric(horizontal: 24.w),
                      borderRadius: 999,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        final completed = state.completedSession;
        if (state.status == ActiveSessionStatus.empty && completed != null) {
          return SessionSummaryCard(
            session: completed,
            onRateExperience: () => _showReviewBottomSheet(context, completed),
          );
        }

        final session = state.session;
        if (state.status == ActiveSessionStatus.empty || session == null) {
          return AppRefreshIndicator(
            onRefresh: () =>
                context.read<ActiveSessionCubit>().loadActiveSession(),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Container(
                constraints: BoxConstraints(minHeight: 0.7.sh),
                padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 32.h),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: EdgeInsets.all(24.w),
                      decoration: BoxDecoration(
                        color: colors.accentSoft,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: colors.accent.withValues(alpha: 0.2),
                          width: 1.5,
                        ),
                      ),
                      child: PlaySpotSvgIcon(
                        PlaySpotIcons.gamepad,
                        size: 56.sp,
                      ),
                    ),
                    SizedBox(height: 24.h),
                    AppText(
                      text: AppStrings.noUpcomingBookings.tr(),
                      fontSize: 18.sp,
                      fontWeight: FontWeight.bold,
                      textAlign: TextAlign.center,
                      color: colors.ink,
                    ),
                    SizedBox(height: 8.h),
                    AppText(
                      text: AppStrings.noActiveSessionMsg.tr(),
                      fontSize: 13.sp,
                      color: colors.inkSecondary,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return AppRefreshIndicator(
          onRefresh: () =>
              context.read<ActiveSessionCubit>().loadActiveSession(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.all(20.w),
            child: Column(
              children: [
                const TimerSection(),
                SizedBox(height: 20.h),
                _buildPendingExtensionBanner(context, session),
                StationInfo(session: session),
                SizedBox(height: 16.h),
                const UpsellSuggestionBanner(),
                SizedBox(height: 8.h),
                if (!session.isOpenTime) const ExtendSessionButton(),
                SizedBox(height: 24.h),
                const ActiveSessionActionBar(),
                SizedBox(height: 24.h),
                BillingBreakdownWidget(session: session),
                SizedBox(height: 32.h),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPendingExtensionBanner(
    BuildContext context,
    ActiveSession session,
  ) {
    final colors = PlaySpotColors.of(context);
    final mins = session.requestedExtensionMinutes ?? 0;

    if (!session.isExtensionPending) {
      return const SizedBox.shrink();
    }

    final displayMins = mins > 0 ? mins : 30;

    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(bottom: 20.h),
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: colors.warningSoft,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(
          color: colors.warning.withValues(alpha: 0.35),
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(8.w),
            decoration: BoxDecoration(
              color: colors.warning.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.hourglass_top_rounded,
              color: colors.warning,
              size: 20.sp,
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  text: AppStrings.extensionPendingTitle.tr(),
                  fontSize: 13.5.sp,
                  fontWeight: FontWeight.bold,
                  color: colors.warning,
                ),
                SizedBox(height: 3.h),
                AppText(
                  text: AppStrings.extensionPendingSubtitle.tr(
                    args: [displayMins.toString()],
                  ),
                  fontSize: 11.5.sp,
                  color: colors.inkSecondary,
                  height: 1.3,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
