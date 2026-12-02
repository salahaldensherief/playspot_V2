import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../art_core/app_strings.dart';
import '../../../../art_core/router/router_keys.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/badges/play_spot_status_pill.dart';
import '../../../../art_core/widgets/bottom_sheets/manual_payment_bottom_sheet.dart';
import '../../../../art_core/widgets/buttons/app_button.dart';
import '../../../../art_core/widgets/buttons/back_button_widget.dart';
import '../../../../art_core/widgets/buttons/directions_button.dart';
import '../../../../art_core/widgets/buttons/res/button_behavior.dart';
import '../../../../art_core/widgets/buttons/res/button_content.dart';
import '../../../../art_core/widgets/buttons/res/button_style_config.dart';
import '../../../../art_core/widgets/cards/play_spot_surface_card.dart';
import '../../../../art_core/widgets/layout/app_dialog.dart';
import '../../../../art_core/widgets/layout/app_loader.dart';
import '../../../../art_core/widgets/layout/app_state_view.dart';
import '../../../../art_core/widgets/text/app_text.dart';
import '../../../../art_core/widgets/text/font_manager.dart';
import '../../domain/entities/tournament_entity.dart';
import '../bracket/tournament_bracket_view.dart';
import '../widgets/tournament_status_badge.dart';
import 'tournament_details_cubit.dart';
import 'tournament_details_state.dart';
import 'widgets/tournament_overview_card.dart';
import 'widgets/tournament_participants_card.dart';
import 'widgets/tournament_prize_podium_card.dart';
import 'widgets/tournament_prizes_tab.dart';
import 'widgets/tournament_rules_card.dart';

class TournamentDetailsScreen extends StatefulWidget {
  final String tournamentId;

  const TournamentDetailsScreen({super.key, required this.tournamentId});

  @override
  State<TournamentDetailsScreen> createState() =>
      _TournamentDetailsScreenState();
}

class _TournamentDetailsScreenState extends State<TournamentDetailsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    context.read<TournamentDetailsCubit>().init(widget.tournamentId);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return BlocConsumer<TournamentDetailsCubit, TournamentDetailsState>(
      listenWhen: (previous, current) =>
          previous.errorMessage != current.errorMessage ||
          previous.successMessage != current.successMessage,
      listener: (context, state) {
        final errorMsg = state.errorMessage;
        if (errorMsg != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: AppText(text: errorMsg, color: colors.onAccent),
              backgroundColor: colors.danger,
            ),
          );
        }
        final successMsg = state.successMessage;
        if (successMsg != null) {
          if (successMsg == 'registeredSuccessfully') {
            final tournament = state.tournament;
            if (tournament != null) {
              _showRegistrationSuccessDialog(context, tournament);
            }
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: AppText(text: successMsg.tr(), color: colors.onAccent),
                backgroundColor: colors.success,
              ),
            );
          }
        }
      },
      builder: (context, state) {
        if (state.status == TournamentDetailsStatus.loading &&
            state.tournament == null) {
          return Scaffold(
            backgroundColor: colors.canvas,
            body: const Center(child: AppLoader(size: 40)),
          );
        }

        if (state.status == TournamentDetailsStatus.failure &&
            state.tournament == null) {
          return Scaffold(
            backgroundColor: colors.canvas,
            appBar: AppBar(
              backgroundColor: colors.canvas,
              elevation: 0,
              leading: const BackButtonWidget(),
            ),
            body: AppStateView.error(
              title: state.errorMessage ?? AppStrings.somethingWentWrong.tr(),
              onRetry: () => context
                  .read<TournamentDetailsCubit>()
                  .init(widget.tournamentId),
            ),
          );
        }

        final tournament = state.tournament;
        if (tournament == null) {
          return Scaffold(
            backgroundColor: colors.canvas,
            body: const SizedBox.shrink(),
          );
        }

        final totalPrize = state.prizes.fold<double>(
          0.0,
          (sum, p) => sum + p.amount,
        );
        final prizeLabel = totalPrize > 0
            ? '${totalPrize.toStringAsFixed(0)} ${AppStrings.egp.tr()}'
            : '—';
        final feeLabel = tournament.entryFee > 0
            ? '${tournament.entryFee.toStringAsFixed(0)} ${AppStrings.egp.tr()}'
            : AppStrings.freeEntry.tr();
        final slotsLabel =
            '${tournament.registeredParticipantsCount} / ${tournament.bracketSize}';

        final metaParts = <String>[];
        final loungeName = tournament.loungeName?.trim();
        if (loungeName != null && loungeName.isNotEmpty) {
          metaParts.add(loungeName);
        }
        if (tournament.startDate case final startDate?) {
          metaParts.add(
            DateFormat.MMMd(context.locale.toString()).add_jm().format(startDate),
          );
        }

        final hasDirections =
            (tournament.mapsLink?.trim().isNotEmpty ?? false) ||
            (tournament.latitude != null && tournament.longitude != null);

        return Scaffold(
          backgroundColor: colors.canvas,
          body: Column(
            children: [
              // 1. Metallic Hero Header (1:1 with Screen 02 of Design Board 51885)
              Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.topStart,
                    end: AlignmentDirectional.bottomEnd,
                    colors: [
                      Color(0xFF111827),
                      Color(0xFF1E293B),
                      Color(0xFF0F172A),
                    ],
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 18.h),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            InkWell(
                              onTap: () => context.pop(),
                              borderRadius: BorderRadius.circular(999),
                              child: SizedBox(
                                width: 48,
                                height: 48,
                                child: Center(
                                  child: Container(
                                    width: 38.w,
                                    height: 38.w,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.14,
                                      ),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.16,
                                        ),
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.arrow_back_rounded,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            TournamentStatusBadge(
                              status: tournament.status,
                              compact: true,
                              onDarkMedia: true,
                            ),
                            if (hasDirections)
                              InkWell(
                                onTap: () => _openVenueMap(tournament),
                                borderRadius: BorderRadius.circular(999),
                                child: SizedBox(
                                  width: 48,
                                  height: 48,
                                  child: Center(
                                    child: Container(
                                      width: 38.w,
                                      height: 38.w,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.14,
                                        ),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white.withValues(
                                            alpha: 0.16,
                                          ),
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.location_on_rounded,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                ),
                              )
                            else if (state.userParticipant != null &&
                                state.userParticipant?.status !=
                                    ParticipantStatus.withdrawn &&
                                state.userParticipant?.status !=
                                    ParticipantStatus.cancelled &&
                                state.userParticipant?.status !=
                                    ParticipantStatus.eliminated)
                              PlaySpotStatusPill(
                                label: state.userParticipant?.checkedIn == true
                                    ? AppStrings.checkedIn.tr()
                                    : AppStrings.confirmed.tr(),
                                foregroundColor: const Color(0xFF34D399),
                                backgroundColor: const Color(
                                  0xFF10B981,
                                ).withValues(alpha: 0.2),
                                fontSize: 10.5,
                              )
                            else
                              const SizedBox(width: 48),
                          ],
                        ),
                        SizedBox(height: 14.h),
                        AppText(
                          text:
                              '${tournament.game.toUpperCase()} · ${AppStrings.singleElimination.tr().toUpperCase()}',
                          color: colors.onDarkMuted,
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        SizedBox(height: 4.h),
                        AppText(
                          text: tournament.title,
                          color: colors.onDarkSurface,
                          fontSize: 20.sp,
                          fontWeight: FontWeight.w800,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (metaParts.isNotEmpty) ...[
                          SizedBox(height: 4.h),
                          AppText(
                            text: metaParts.join(' · '),
                            color: const Color(0xFFCBD5E1),
                            fontSize: 12.sp,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        SizedBox(height: 14.h),

                        // 3-Column Translucent Stat Tiles
                        Row(
                          children: [
                            Expanded(
                              child: _buildHeroStatTile(
                                label: AppStrings.tournamentPrizes
                                    .tr()
                                    .toUpperCase(),
                                value: prizeLabel,
                                valueColor: const Color(0xFFFBBF24),
                              ),
                            ),
                            SizedBox(width: 8.w),
                            Expanded(
                              child: _buildHeroStatTile(
                                label: AppStrings.entryFee.tr().toUpperCase(),
                                value: feeLabel,
                                valueColor: colors.onDarkSurface,
                              ),
                            ),
                            SizedBox(width: 8.w),
                            Expanded(
                              child: _buildHeroStatTile(
                                label: AppStrings.tournamentSlots
                                    .tr()
                                    .toUpperCase(),
                                value: slotsLabel,
                                valueColor: colors.onDarkSurface,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // 2. Segmented Pill Tabs (1:1 with Screen 02 of Design Board 51885)
              Container(
                margin: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 8.h),
                padding: EdgeInsets.all(4.w),
                decoration: BoxDecoration(
                  color: colors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: TabBar(
                  controller: _tabController,
                  splashBorderRadius: BorderRadius.circular(999),
                  indicator: BoxDecoration(
                    color: colors.isDark ? colors.accent : colors.surface,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: colors.isDark ? const [] : colors.cardShadow,
                  ),
                  indicatorSize: TabBarIndicatorSize.tab,
                  dividerColor: Colors.transparent,
                  labelColor: colors.isDark ? colors.onAccent : colors.ink,
                  unselectedLabelColor: colors.inkSecondary,
                  labelStyle: TextStyle(
                    fontSize: 12.5.sp,
                    fontWeight: FontWeight.w700,
                    fontFamily: FontsManager.getFontFamily(context),
                  ),
                  unselectedLabelStyle: TextStyle(
                    fontSize: 12.5.sp,
                    fontWeight: FontWeight.w600,
                    fontFamily: FontsManager.getFontFamily(context),
                  ),
                  tabs: [
                    Tab(height: 34.h, text: AppStrings.tournamentOverview.tr()),
                    Tab(height: 34.h, text: AppStrings.tournamentBracket.tr()),
                    Tab(height: 34.h, text: AppStrings.tournamentPrizes.tr()),
                  ],
                ),
              ),

              // 3. Tab Contents
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 24.h),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TournamentOverviewCard(tournament: tournament),
                          SizedBox(height: 14.h),
                          TournamentParticipantsCard(tournament: tournament),
                          SizedBox(height: 14.h),
                          TournamentRulesCard(tournament: tournament),
                        ],
                      ),
                    ),
                    SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: EdgeInsets.only(top: 10.h, bottom: 24.h),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TournamentBracketView(
                            matches: state.matches,
                            onMatchTap: (match) {
                              context.pushNamed(
                                RouterKeys.tournamentMatch,
                                pathParameters: {
                                  'id': tournament.id,
                                  'matchId': match.id,
                                },
                              );
                            },
                          ),
                          if (state.prizes.isNotEmpty) ...[
                            SizedBox(height: 16.h),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 16.w),
                              child: TournamentPrizePodiumCard(
                                prizes: state.prizes,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    TournamentPrizesTab(prizes: state.prizes),
                  ],
                ),
              ),

              // 4. Sticky Bottom Action Bar (1:1 with Screen 02 of Design Board 51885)
              if (_buildActionButtons(context, state, colors)
                  case final actionBar?)
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 16.h),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border(top: BorderSide(color: colors.border)),
                  ),
                  child: SafeArea(top: false, child: actionBar),
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openVenueMap(TournamentEntity tournament) async {
    final link = tournament.mapsLink?.trim();
    final Uri? uri = (link != null && link.isNotEmpty)
        ? Uri.tryParse(link)
        : (tournament.latitude != null && tournament.longitude != null)
            ? Uri.parse(
                'https://www.google.com/maps/search/?api=1&query=${tournament.latitude},${tournament.longitude}',
              )
            : null;
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Widget _buildHeroStatTile({
    required String label,
    required String value,
    required Color valueColor,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 9.h),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Column(
        children: [
          AppText(
            text: label,
            color: const Color(0xFF94A3B8),
            fontSize: 9.5.sp,
            fontWeight: FontWeight.w700,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          SizedBox(height: 3.h),
          AppText(
            text: value,
            color: valueColor,
            fontSize: 13.sp,
            fontWeight: FontWeight.w800,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget? _buildActionButtons(
    BuildContext context,
    TournamentDetailsState state,
    PlaySpotColors colors,
  ) {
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
              Expanded(child: _buildDirectionsButton(context, tournament)),
              SizedBox(width: 8.w),
              Expanded(child: _buildWithdrawButton(context, state, colors)),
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
              Expanded(child: _buildDirectionsButton(context, tournament)),
              SizedBox(width: 8.w),
              Expanded(child: _buildWithdrawButton(context, state, colors)),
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
              onTap: () =>
                  _openPaymentModal(context, tournament, isRetry: true),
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
              Expanded(child: _buildDirectionsButton(context, tournament)),
              SizedBox(width: 8.w),
              Expanded(child: _buildWithdrawButton(context, state, colors)),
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
                height: 46.h,
              ),
              content: ButtonContent(
                label: AppStrings.registerForTournament.tr(),
              ),
              behavior: TapBehavior(
                isLoading: state.isRegistering,
                onTap: () {
                  if (tournament.entryFee > 0) {
                    _openPaymentModal(context, tournament);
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

  Widget _buildDirectionsButton(
    BuildContext context,
    TournamentEntity tournament,
  ) {
    return DirectionsButton(
      lat: tournament.latitude,
      lng: tournament.longitude,
      height: 44.h,
      isPrimary: false,
    );
  }

  Widget _buildWithdrawButton(
    BuildContext context,
    TournamentDetailsState state,
    PlaySpotColors colors,
  ) {
    return AppButton(
      buttonConfig: ButtonConfig(
        backgroundColor: Colors.transparent,
        borderColor: colors.danger.withValues(alpha: 0.5),
        isOutlined: true,
        height: 44.h,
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
        onTap: () => _confirmWithdrawal(context),
      ),
    );
  }

  void _openPaymentModal(
    BuildContext context,
    TournamentEntity tournament, {
    bool isRetry = false,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalContext) => ManualPaymentBottomSheet(
        amount: tournament.entryFee,
        loungeName: tournament.loungeName ?? AppStrings.playSpot,
        onConfirm: (method, receiptFile, senderAccount, transactionReference) {
          context.read<TournamentDetailsCubit>().submitPayment(
            paymentMethod: method,
            receiptFile: receiptFile,
          );
        },
      ),
    );
  }

  void _confirmWithdrawal(BuildContext context) {
    AppDialog.show(
      context,
      type: AppDialogType.confirm,
      title: AppStrings.withdrawFromTournament,
      description: AppStrings.withdrawConfirmation,
      confirmText: AppStrings.withdrawFromTournament,
      cancelText: AppStrings.cancel,
      onConfirm: () =>
          context.read<TournamentDetailsCubit>().withdrawFromTournament(),
    );
  }

  void _showRegistrationSuccessDialog(
    BuildContext context,
    TournamentEntity tournament,
  ) {
    AppDialog.show(
      context,
      barrierDismissible: false,
      type: AppDialogType.success,
      title: AppStrings.registeredSuccessfully,
      description: tournament.title,
      confirmText: AppStrings.close,
    );
  }
}
