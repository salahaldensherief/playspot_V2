import 'package:cached_network_image/cached_network_image.dart';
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
import '../../domain/entities/tournament_entity.dart';
import '../bracket/tournament_bracket_view.dart';
import '../widgets/tournament_status_badge.dart';
import 'tournament_details_cubit.dart';
import 'tournament_details_state.dart';
import 'widgets/tournament_overview_card.dart';
import 'widgets/tournament_participants_card.dart';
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

        return Scaffold(
          backgroundColor: colors.canvas,
          body: NestedScrollView(
            headerSliverBuilder: (context, innerBoxIsScrolled) => [
              SliverAppBar(
                expandedHeight: 220.h,
                pinned: true,
                backgroundColor: colors.canvas,
                elevation: 0,
                leading: const BackButtonWidget(),
                actions: [
                  if (state.userParticipant != null &&
                      state.userParticipant?.status !=
                          ParticipantStatus.withdrawn &&
                      state.userParticipant?.status !=
                          ParticipantStatus.cancelled &&
                      state.userParticipant?.status !=
                          ParticipantStatus.eliminated)
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 12.w,
                        vertical: 10.h,
                      ),
                      child: PlaySpotStatusPill(
                        label: state.userParticipant?.checkedIn == true
                            ? AppStrings.checkedIn.tr()
                            : AppStrings.confirmed.tr(),
                        foregroundColor: const Color(0xFF6EE7B7),
                        backgroundColor: const Color(0xCC0F172A),
                        borderColor: const Color(0xFF10B981)
                            .withValues(alpha: 0.6),
                        icon: TablerIcons.circle_check,
                        fontSize: 11,
                      ),
                    ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (tournament.imageUrl?.isNotEmpty == true)
                        CachedNetworkImage(
                          imageUrl: tournament.imageUrl ?? '',
                          fit: BoxFit.cover,
                          memCacheWidth: 800,
                          memCacheHeight: 500,
                          placeholder: (context, url) => Container(
                            decoration: BoxDecoration(
                              gradient: colors.metallicHeaderGradient,
                            ),
                          ),
                          errorWidget: (context, url, error) => Container(
                            decoration: BoxDecoration(
                              gradient: colors.metallicHeaderGradient,
                            ),
                          ),
                        )
                      else
                        Container(
                          decoration: BoxDecoration(
                            gradient: colors.metallicHeaderGradient,
                          ),
                        ),
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              const Color(0xFF0F172A).withValues(alpha: 0.3),
                              const Color(0xFF0F172A).withValues(alpha: 0.88),
                            ],
                          ),
                        ),
                      ),
                      PositionedDirectional(
                        bottom: 16.h,
                        start: 16.w,
                        end: 16.w,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TournamentStatusBadge(
                              status: tournament.status,
                              onDarkMedia: true,
                            ),
                            SizedBox(height: 8.h),
                            AppText(
                              text: tournament.title,
                              color: colors.onDarkSurface,
                              fontSize: 20.sp,
                              fontWeight: FontWeight.bold,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverPersistentHeader(
                pinned: true,
                delegate: _SliverTabBarDelegate(
                  backgroundColor: colors.canvas,
                  borderColor: colors.border,
                  tabBar: TabBar(
                    controller: _tabController,
                    indicatorColor: colors.accent,
                    indicatorWeight: 3,
                    labelColor: colors.accent,
                    unselectedLabelColor: colors.inkSecondary,
                    labelStyle: TextStyle(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w700,
                    ),
                    unselectedLabelStyle: TextStyle(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w500,
                    ),
                    tabs: [
                      Tab(text: AppStrings.tournamentRules.tr()),
                      Tab(text: AppStrings.tournamentPrizes.tr()),
                      Tab(text: AppStrings.tournamentBracket.tr()),
                    ],
                  ),
                ),
              ),
            ],
            body: TabBarView(
              controller: _tabController,
              children: [
                SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.all(16.w),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TournamentOverviewCard(tournament: tournament),
                      SizedBox(height: 16.h),
                      TournamentParticipantsCard(tournament: tournament),
                      SizedBox(height: 16.h),
                      TournamentRulesCard(tournament: tournament),
                      if (_buildActionButtons(context, state, colors)
                          case final actionButtons?) ...[
                        SizedBox(height: 20.h),
                        actionButtons,
                      ],
                    ],
                  ),
                ),
                TournamentPrizesTab(prizes: state.prizes),
                Padding(
                  padding: EdgeInsets.only(top: 16.h),
                  child: TournamentBracketView(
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
                ),
              ],
            ),
          ),
        );
      },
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
        return PlaySpotSurfaceCard(
          padding: EdgeInsets.all(16.w),
          borderRadius: 16,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: double.infinity,
                padding: EdgeInsets.symmetric(vertical: 8.h, horizontal: 12.w),
                decoration: BoxDecoration(
                  color: colors.dangerSoft,
                  borderRadius: BorderRadius.circular(10.r),
                  border: Border.all(
                    color: colors.danger.withValues(alpha: 0.3),
                  ),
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
                      fontSize: 13.sp,
                    ),
                  ],
                ),
              ),
              SizedBox(height: 12.h),
              AppButton(
                buttonConfig: ButtonConfig.gradient(
                  gradient: colors.primaryGradient,
                  glowColor: colors.accent,
                  width: double.infinity,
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
          ),
        );
      } else {
        return PlaySpotSurfaceCard(
          padding: EdgeInsets.all(16.w),
          borderRadius: 16,
          child: Center(
            child: AppText(
              text: participant.status == ParticipantStatus.withdrawn
                  ? AppStrings.withdrawSuccess.tr()
                  : participant.status.name.tr(),
              color: colors.danger,
              fontWeight: FontWeight.bold,
              fontSize: 14.sp,
            ),
          ),
        );
      }
    }

    if (state.canCheckIn) {
      return PlaySpotSurfaceCard(
        padding: EdgeInsets.all(16.w),
        borderRadius: 16,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppButton(
              buttonConfig: ButtonConfig.gradient(
                gradient: colors.primaryGradient,
                glowColor: colors.accent,
                width: double.infinity,
              ),
              content: ButtonContent(label: AppStrings.checkIn.tr()),
              behavior: TapBehavior(
                isLoading: state.isCheckingIn,
                onTap: () => context.read<TournamentDetailsCubit>().checkIn(),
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
        ),
      );
    }

    if (participant != null && participant.checkedIn) {
      return PlaySpotSurfaceCard(
        padding: EdgeInsets.all(16.w),
        borderRadius: 16,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  TablerIcons.circle_check,
                  color: colors.success,
                  size: 20.sp,
                ),
                SizedBox(width: 8.w),
                AppText(
                  text: AppStrings.checkedIn.tr(),
                  color: colors.success,
                  fontWeight: FontWeight.bold,
                  fontSize: 15.sp,
                ),
              ],
            ),
            SizedBox(height: 12.h),
            Row(
              children: [
                Expanded(child: _buildDirectionsButton(context, tournament)),
                SizedBox(width: 8.w),
                Expanded(child: _buildWithdrawButton(context, state, colors)),
              ],
            ),
          ],
        ),
      );
    }

    if (participant != null &&
        participant.paymentStatus == PaymentStatus.rejected) {
      return PlaySpotSurfaceCard(
        padding: EdgeInsets.all(16.w),
        borderRadius: 16,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: colors.dangerSoft,
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(
                  color: colors.danger.withValues(alpha: 0.4),
                ),
              ),
              child: Column(
                children: [
                  AppText(
                    text: AppStrings.paymentRejected.tr(),
                    color: colors.danger,
                    fontWeight: FontWeight.bold,
                    fontSize: 14.sp,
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
            SizedBox(height: 12.h),
            AppButton(
              buttonConfig: ButtonConfig.gradient(
                gradient: colors.primaryGradient,
                glowColor: colors.accent,
                width: double.infinity,
              ),
              content: ButtonContent(label: AppStrings.uploadReceipt.tr()),
              behavior: TapBehavior(
                isLoading: state.isSubmittingPayment,
                onTap: () =>
                    _openPaymentModal(context, tournament, isRetry: true),
              ),
            ),
          ],
        ),
      );
    }

    if (participant != null &&
        participant.paymentStatus == PaymentStatus.pending) {
      return PlaySpotSurfaceCard(
        padding: EdgeInsets.all(16.w),
        borderRadius: 16,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: colors.warningSoft,
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(
                  color: colors.warning.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    TablerIcons.clock,
                    color: colors.warning,
                    size: 18.sp,
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: AppText(
                      text: AppStrings.manualTransfer.tr(),
                      color: colors.warning,
                      fontWeight: FontWeight.bold,
                      fontSize: 13.sp,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 12.h),
            Row(
              children: [
                Expanded(child: _buildDirectionsButton(context, tournament)),
                SizedBox(width: 8.w),
                Expanded(child: _buildWithdrawButton(context, state, colors)),
              ],
            ),
          ],
        ),
      );
    }

    if (participant == null &&
        tournament.status == TournamentStatus.registrationOpen &&
        !isRegistrationClosed) {
      return PlaySpotSurfaceCard(
        padding: EdgeInsets.all(16.w),
        borderRadius: 16,
        child: AppButton(
          buttonConfig: ButtonConfig.gradient(
            gradient: colors.primaryGradient,
            glowColor: colors.accent,
            width: double.infinity,
          ),
          content: ButtonContent(label: AppStrings.registerForTournament.tr()),
          behavior: TapBehavior(
            isLoading: state.isRegistering,
            onTap: () {
              if (tournament.entryFee > 0) {
                _openPaymentModal(context, tournament);
              } else {
                context.read<TournamentDetailsCubit>().registerForTournament();
              }
            },
          ),
        ),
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
      height: 45.h,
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
        height: 45.h,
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

class _SliverTabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  final Color backgroundColor;
  final Color borderColor;

  _SliverTabBarDelegate({
    required this.tabBar,
    required this.backgroundColor,
    required this.borderColor,
  });

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: backgroundColor,
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(_SliverTabBarDelegate oldDelegate) =>
      backgroundColor != oldDelegate.backgroundColor ||
      borderColor != oldDelegate.borderColor;
}
