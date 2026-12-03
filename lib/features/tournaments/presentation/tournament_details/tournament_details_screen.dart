import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../art_core/app_strings.dart';
import '../../../../art_core/router/router_keys.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/badges/play_spot_status_pill.dart';
import '../../../../art_core/widgets/bottom_sheets/manual_payment_bottom_sheet.dart';
import '../../../../art_core/widgets/buttons/back_button_widget.dart';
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
import 'widgets/tournament_details_action_panel.dart';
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
      buildWhen: (previous, current) =>
          previous.status != current.status ||
          previous.tournament != current.tournament ||
          previous.userParticipant != current.userParticipant ||
          previous.prizes != current.prizes ||
          previous.matches != current.matches ||
          previous.isRegistering != current.isRegistering ||
          previous.isSubmittingPayment != current.isSubmittingPayment ||
          previous.isCheckingIn != current.isCheckingIn ||
          previous.isWithdrawing != current.isWithdrawing,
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
              TournamentDetailsActionPanel(
                state: state,
                onOpenPaymentModal: (isRetry) => _openPaymentModal(
                  context,
                  tournament,
                  isRetry: isRetry,
                ),
                onConfirmWithdrawal: () => _confirmWithdrawal(context),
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
