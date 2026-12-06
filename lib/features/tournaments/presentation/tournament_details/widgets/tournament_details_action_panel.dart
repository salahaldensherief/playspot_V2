import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../../../art_core/app_strings.dart';
import '../../../../../art_core/theme/play_spot_theme.dart';
import '../../../../../art_core/widgets/buttons/app_button.dart';
import '../../../../../art_core/widgets/buttons/directions_button.dart';
import '../../../../../art_core/widgets/buttons/res/button_behavior.dart';
import '../../../../../art_core/widgets/buttons/res/button_content.dart';
import '../../../../../art_core/widgets/buttons/res/button_style_config.dart';
import '../../../../../art_core/widgets/cards/play_spot_surface_card.dart';
import '../../../../../art_core/widgets/text/app_text.dart';
import '../../../domain/entities/tournament_entity.dart';
import '../tournament_details_cubit.dart';
import '../tournament_details_state.dart';

/// Sticky bottom action bar handling registration, payment retry, check-in, and withdrawal.
class TournamentDetailsActionPanel extends StatelessWidget {
  final TournamentDetailsState state;
  final ValueChanged<bool> onOpenPaymentModal;
  final VoidCallback onConfirmWithdrawal;

  const TournamentDetailsActionPanel({
    super.key,
    required this.state,
    required this.onOpenPaymentModal,
    required this.onConfirmWithdrawal,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final actionBar = _buildActionContent(context, colors);
    if (actionBar == null) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 16.h),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: SafeArea(top: false, child: actionBar),
    );
  }

  Widget? _buildActionContent(BuildContext context, PlaySpotColors colors) {
    final tournament = state.tournament;
    final participant = state.userParticipant;
    if (tournament == null) return null;

    final regClosesAt = tournament.registrationClosesAt;
    final isRegistrationClosed =
        (regClosesAt != null && DateTime.now().isAfter(regClosesAt)) ||
        tournament.status == TournamentStatus.registrationClosed ||
        tournament.status == TournamentStatus.completed ||
        tournament.status == TournamentStatus.cancelled;

    if (participant != null &&
        (participant.status == ParticipantStatus.expired ||
            participant.status == ParticipantStatus.withdrawn ||
            participant.status == ParticipantStatus.cancelled ||
            participant.status == ParticipantStatus.eliminated ||
            participant.status == ParticipantStatus.noShow)) {
      if (tournament.status == TournamentStatus.registrationOpen &&
          !isRegistrationClosed) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(vertical: 7.h, horizontal: 12.w),
              decoration: BoxDecoration(
                color: colors.dangerSoft,
                borderRadius: BorderRadius.circular(10.r),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    TablerIcons.info_circle,
                    color: colors.danger,
                    size: 16.sp,
                  ),
                  SizedBox(width: 8.w),
                  AppText(
                    text: participant.status == ParticipantStatus.withdrawn
                        ? AppStrings.withdrawSuccess.tr()
                        : participant.status.name.tr(),
                    color: colors.danger,
                    fontWeight: FontWeight.bold,
                    fontSize: 12.5.sp,
                  ),
                ],
              ),
            ),
            SizedBox(height: 10.h),
            AppButton(
              buttonConfig: ButtonConfig.gradient(
                gradient: colors.primaryGradient,
                glowColor: colors.accent,
                width: double.infinity,
                borderRadius: 999,
              ),
              content: ButtonContent(
                label: AppStrings.registerForTournament.tr(),
              ),
              behavior: TapBehavior(
                isLoading: state.isRegistering,
                onTap: () => context
                    .read<TournamentDetailsCubit>()
                    .registerForTournament(),
              ),
            ),
          ],
        );
      }
      return Center(
        child: AppText(
          text: participant.status == ParticipantStatus.withdrawn
              ? AppStrings.withdrawSuccess.tr()
              : participant.status.name.tr(),
          color: colors.danger,
          fontWeight: FontWeight.bold,
          fontSize: 13.5.sp,
        ),
      );
    }

    if (state.canCheckIn) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppButton(
            buttonConfig: ButtonConfig.gradient(
              gradient: colors.primaryGradient,
              glowColor: colors.accent,
              width: double.infinity,
              borderRadius: 999,
            ),
            content: ButtonContent(label: AppStrings.checkIn.tr()),
            behavior: TapBehavior(
              isLoading: state.isCheckingIn,
              onTap: () => context.read<TournamentDetailsCubit>().checkIn(),
            ),
          ),
          SizedBox(height: 8.h),
          Row(
            children: [
              Expanded(child: _buildDirectionsButton(tournament)),
              SizedBox(width: 8.w),
              Expanded(child: _buildWithdrawButton(colors)),
            ],
          ),
        ],
      );
    }

    if (participant != null && participant.checkedIn) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                TablerIcons.circle_check,
                color: colors.success,
                size: 18.sp,
              ),
              SizedBox(width: 6.w),
              AppText(
                text: AppStrings.checkedIn.tr(),
                color: colors.success,
                fontWeight: FontWeight.bold,
                fontSize: 14.sp,
              ),
            ],
          ),
          SizedBox(height: 10.h),
          Row(
            children: [
              Expanded(child: _buildDirectionsButton(tournament)),
              SizedBox(width: 8.w),
              Expanded(child: _buildWithdrawButton(colors)),
            ],
          ),
        ],
      );
    }

    if (participant != null &&
        participant.paymentStatus == PaymentStatus.rejected) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PlaySpotSurfaceCard(
            padding: EdgeInsets.all(10.w),
            borderRadius: 12,
            backgroundColor: colors.dangerSoft,
            borderColor: colors.danger.withValues(alpha: 0.35),
            elevated: false,
            child: Column(
              children: [
                AppText(
                  text: AppStrings.paymentRejected.tr(),
                  color: colors.danger,
                  fontWeight: FontWeight.bold,
                  fontSize: 13.sp,
                ),
                if (participant.paymentRejectionReason case final reason?
                    when reason.isNotEmpty) ...[
                  SizedBox(height: 4.h),
                  AppText(
                    text: AppStrings.paymentRejectedReason.tr(args: [reason]),
                    color: colors.inkSecondary,
                    fontSize: 12.sp,
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
          SizedBox(height: 10.h),
          AppButton(
            buttonConfig: ButtonConfig.gradient(
              gradient: colors.primaryGradient,
              glowColor: colors.accent,
              width: double.infinity,
              borderRadius: 999,
            ),
            content: ButtonContent(label: AppStrings.uploadReceipt.tr()),
            behavior: TapBehavior(
              isLoading: state.isSubmittingPayment,
              onTap: () => onOpenPaymentModal(true),
            ),
          ),
        ],
      );
    }

    if (participant != null &&
        participant.paymentStatus == PaymentStatus.pending) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PlaySpotSurfaceCard(
            padding: EdgeInsets.all(10.w),
            borderRadius: 12,
            backgroundColor: colors.warningSoft,
            borderColor: colors.warning.withValues(alpha: 0.35),
            elevated: false,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(TablerIcons.clock, color: colors.warning, size: 17.sp),
                SizedBox(width: 8.w),
                Expanded(
                  child: AppText(
                    text: AppStrings.manualTransfer.tr(),
                    color: colors.warning,
                    fontWeight: FontWeight.bold,
                    fontSize: 12.5.sp,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 10.h),
          Row(
            children: [
              Expanded(child: _buildDirectionsButton(tournament)),
              SizedBox(width: 8.w),
              Expanded(child: _buildWithdrawButton(colors)),
            ],
          ),
        ],
      );
    }

    if (participant == null &&
        tournament.status == TournamentStatus.registrationOpen &&
        !isRegistrationClosed) {
      final feeLabel = tournament.entryFee > 0
          ? '${tournament.entryFee.toStringAsFixed(0)} ${AppStrings.egp.tr()}'
          : AppStrings.freeEntry.tr();
      return Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              AppText(
                text: feeLabel,
                color: colors.ink,
                fontSize: 16.sp,
                fontWeight: FontWeight.w800,
              ),
              AppText(
                text: AppStrings.entryFee.tr(),
                color: colors.inkMuted,
                fontSize: 11.sp,
              ),
            ],
          ),
          SizedBox(width: 14.w),
          Expanded(
            child: AppButton(
              buttonConfig: ButtonConfig.gradient(
                gradient: colors.primaryGradient,
                glowColor: colors.accent,
                borderRadius: 999,
                height: 48.h,
              ),
              content: ButtonContent(
                label: AppStrings.registerForTournament.tr(),
              ),
              behavior: TapBehavior(
                isLoading: state.isRegistering,
                onTap: () {
                  if (tournament.entryFee > 0) {
                    onOpenPaymentModal(false);
                  } else {
                    context
                        .read<TournamentDetailsCubit>()
                        .registerForTournament();
                  }
                },
              ),
            ),
          ),
        ],
      );
    }

    return null;
  }

  Widget _buildDirectionsButton(TournamentEntity tournament) {
    return DirectionsButton(
      lat: tournament.latitude,
      lng: tournament.longitude,
      height: 48.h,
      isPrimary: false,
    );
  }

  Widget _buildWithdrawButton(PlaySpotColors colors) {
    return AppButton(
      buttonConfig: ButtonConfig(
        backgroundColor: Colors.transparent,
        borderColor: colors.danger.withValues(alpha: 0.5),
        isOutlined: true,
        height: 48.h,
        borderRadius: 999,
        textStyle: TextStyle(
          color: colors.danger,
          fontWeight: FontWeight.w700,
          fontSize: 13.sp,
        ),
      ),
      content: ButtonContent(label: AppStrings.withdrawFromTournament.tr()),
      behavior: TapBehavior(
        isLoading: state.isWithdrawing,
        onTap: onConfirmWithdrawal,
      ),
    );
  }
}
