import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../art_core/app_strings.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/badges/play_spot_status_pill.dart';
import '../../../../art_core/widgets/buttons/app_button.dart';
import '../../../../art_core/widgets/buttons/back_button_widget.dart';
import '../../../../art_core/widgets/buttons/res/button_behavior.dart';
import '../../../../art_core/widgets/buttons/res/button_content.dart';
import '../../../../art_core/widgets/buttons/res/button_style_config.dart';
import '../../../../art_core/widgets/cards/play_spot_surface_card.dart';
import '../../../../art_core/widgets/layout/app_loader.dart';
import '../../../../art_core/widgets/layout/app_state_view.dart';
import '../../../../art_core/widgets/notifications/game_hud_toast.dart';
import '../../../../art_core/widgets/text/app_text.dart';
import '../../domain/entities/tournament_entity.dart';
import '../widgets/match_countdown_timer.dart';
import 'tournament_match_cubit.dart';
import 'tournament_match_state.dart';

class TournamentMatchScreen extends StatefulWidget {
  final String tournamentId;
  final String matchId;

  const TournamentMatchScreen({
    super.key,
    required this.tournamentId,
    required this.matchId,
  });

  @override
  State<TournamentMatchScreen> createState() => _TournamentMatchScreenState();
}

class _TournamentMatchScreenState extends State<TournamentMatchScreen> {
  final TextEditingController _disputeReasonController =
      TextEditingController();
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    context.read<TournamentMatchCubit>().loadMatch(
      tournamentId: widget.tournamentId,
      matchId: widget.matchId,
    );
  }

  @override
  void dispose() {
    _disputeReasonController.dispose();
    super.dispose();
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'P';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts[1].substring(0, 1))
        .toUpperCase();
  }

  Future<void> _pickProofImage(ImageSource source) async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1200,
      );

      if (picked != null && mounted) {
        context.read<TournamentMatchCubit>().setProofFile(File(picked.path));
      }
    } catch (e) {
      if (mounted) {
        GameHudToast.show(
          context,
          AppStrings.errorPickingImage.tr(args: ['$e']),
          type: ToastType.error,
        );
      }
    }
  }

  void _showDisputeDialog() {
    _disputeReasonController.clear();
    final colors = PlaySpotColors.of(context);
    showDialog(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18.r),
          side: BorderSide(color: colors.danger.withValues(alpha: 0.4)),
        ),
        child: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.all(20.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  text: AppStrings.disputeResult.tr(),
                  style: TextStyle(
                    color: colors.danger,
                    fontWeight: FontWeight.bold,
                    fontSize: 16.sp,
                  ),
                ),
                SizedBox(height: 14.h),
                AppText(
                  text: AppStrings.disputeReason.tr(),
                  style: TextStyle(
                    color: colors.inkSecondary,
                    fontSize: 13.sp,
                  ),
                ),
                SizedBox(height: 8.h),
                TextField(
                  controller: _disputeReasonController,
                  maxLines: 3,
                  style: TextStyle(color: colors.ink, fontSize: 13.sp),
                  decoration: InputDecoration(
                    hintText: AppStrings.enterDisputeReason.tr(),
                    hintStyle: TextStyle(
                      color: colors.inkMuted,
                      fontSize: 12.sp,
                    ),
                    filled: true,
                    fillColor: colors.surfaceSunken,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12.r),
                      borderSide: BorderSide(color: colors.border),
                    ),
                  ),
                ),
                SizedBox(height: 18.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    AppButton(
                      buttonConfig: ButtonConfig(
                        backgroundColor: Colors.transparent,
                        borderColor: colors.borderStrong,
                        isOutlined: true,
                        width: 90.w,
                        borderRadius: 999,
                        textStyle: TextStyle(
                          color: colors.inkSecondary,
                          fontWeight: FontWeight.w600,
                          fontSize: 13.sp,
                        ),
                      ),
                      content: ButtonContent(label: AppStrings.close.tr()),
                      behavior: TapBehavior(
                        onTap: () => Navigator.pop(dialogContext),
                      ),
                    ),
                    SizedBox(width: 8.w),
                    AppButton(
                      buttonConfig: ButtonConfig(
                        backgroundColor: colors.danger,
                        width: 120.w,
                        borderRadius: 999,
                        textStyle: TextStyle(
                          color: colors.onAccent,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.sp,
                        ),
                      ),
                      content: ButtonContent(
                        label: AppStrings.disputeResult.tr(),
                      ),
                      behavior: TapBehavior(
                        onTap: () {
                          final reason = _disputeReasonController.text.trim();
                          if (reason.isEmpty) {
                            GameHudToast.show(
                              context,
                              AppStrings.enterDisputeReason.tr(),
                              type: ToastType.error,
                            );
                            return;
                          }
                          Navigator.pop(dialogContext);
                          context.read<TournamentMatchCubit>().disputeResult(
                            reason,
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return BlocConsumer<TournamentMatchCubit, TournamentMatchState>(
      listenWhen: (previous, current) =>
          previous.errorMessage != current.errorMessage ||
          previous.successMessage != current.successMessage,
      listener: (context, state) {
        if (state.errorMessage != null) {
          GameHudToast.show(
            context,
            state.errorMessage ?? '',
            type: ToastType.error,
          );
        }
        if (state.successMessage != null) {
          GameHudToast.show(
            context,
            (state.successMessage ?? '').tr(),
            type: ToastType.success,
          );
        }
      },
      builder: (context, state) {
        if (state.status == MatchScreenStatus.loading && state.match == null) {
          return Scaffold(
            backgroundColor: colors.canvas,
            body: const Center(child: AppLoader(size: 40)),
          );
        }

        final match = state.match;
        if (match == null) {
          return Scaffold(
            backgroundColor: colors.canvas,
            appBar: AppBar(
              backgroundColor: colors.canvas,
              elevation: 0,
              leading: const BackButtonWidget(),
            ),
            body: state.status == MatchScreenStatus.failure
                ? AppStateView.error(
                    title:
                        state.errorMessage ??
                        AppStrings.somethingWentWrong.tr(),
                    onRetry: () =>
                        context.read<TournamentMatchCubit>().loadMatch(
                          tournamentId: widget.tournamentId,
                          matchId: widget.matchId,
                        ),
                  )
                : AppStateView.empty(title: AppStrings.noResults),
          );
        }

        final isEditable =
            match.status == MatchStatus.inProgress ||
            match.status == MatchStatus.scheduled;
        final isLive = match.status == MatchStatus.inProgress;
        final p1Name = match.player1Name ?? AppStrings.player1.tr();
        final p2Name = match.player2Name ?? AppStrings.player2.tr();
        final roundTitle = match.roundNumber > 0
            ? '${AppStrings.round.tr()} ${match.roundNumber}'
            : AppStrings.matchDetails.tr();
        final isP1Winning = state.player1Score > state.player2Score;
        final isP2Winning = state.player2Score > state.player1Score;

        return Scaffold(
          backgroundColor: colors.canvas,
          appBar: AppBar(
            backgroundColor: colors.canvas,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            leading: const BackButtonWidget(),
            title: AppText(
              text: roundTitle,
              style: TextStyle(
                color: colors.ink,
                fontSize: 18.sp,
                fontWeight: FontWeight.w800,
              ),
            ),
            centerTitle: true,
            actions: [
              if (isLive)
                Padding(
                  padding: EdgeInsetsDirectional.only(end: 14.w),
                  child: Center(
                    child: PlaySpotStatusPill(
                      label: AppStrings.liveNow.tr(),
                      foregroundColor: colors.danger,
                      backgroundColor: colors.dangerSoft,
                      showDot: true,
                      fontSize: 10.5,
                    ),
                  ),
                ),
            ],
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Assigned Station & Countdown Strip (1:1 with Screen 03 of 51885)
                  if (match.stationNumber != null) ...[
                    PlaySpotSurfaceCard(
                      padding: EdgeInsets.symmetric(
                        horizontal: 15.w,
                        vertical: 12.h,
                      ),
                      borderRadius: 18,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AppText(
                                text: AppStrings.roomStation.tr().toUpperCase(),
                                color: colors.inkMuted,
                                fontSize: 10.sp,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                              ),
                              SizedBox(height: 2.h),
                              AppText(
                                text: '#${match.stationNumber}',
                                color: colors.ink,
                                fontSize: 14.5.sp,
                                fontWeight: FontWeight.w800,
                              ),
                            ],
                          ),
                          PlaySpotStatusPill(
                            label: isLive
                                ? AppStrings.liveNow.tr()
                                : AppStrings.matchDetails.tr(),
                            foregroundColor: colors.accent,
                            backgroundColor: colors.accentSoft,
                            icon: TablerIcons.device_tv,
                            fontSize: 11,
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 14.h),
                  ],

                  if (match.status == MatchStatus.pendingConfirmation &&
                      match.confirmationDeadline != null) ...[
                    MatchCountdownTimer(
                      deadline: match.confirmationDeadline ?? DateTime.now(),
                      onExpired: () {
                        context.read<TournamentMatchCubit>().confirmResult();
                      },
                    ),
                    SizedBox(height: 14.h),
                  ],

                  // 2. Metallic Dark VS Scoreboard Card (1:1 with Screen 03 of 51885)
                  Container(
                    padding: EdgeInsets.all(18.w),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: AlignmentDirectional.topStart,
                        end: AlignmentDirectional.bottomEnd,
                        colors: [
                          Color(0xFF111827),
                          Color(0xFF1E293B),
                          Color(0xFF0F172A),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(20.r),
                      border: Border.all(color: const Color(0xFF242F45)),
                      boxShadow: colors.cardShadow,
                    ),
                    child: Column(
                      children: [
                        AppText(
                          text: AppStrings.matchDetails.tr().toUpperCase(),
                          color: colors.onDarkMuted,
                          fontSize: 10.5.sp,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                        SizedBox(height: 14.h),
                        Row(
                          children: [
                            Expanded(
                              child: _buildScoreboardPlayer(
                                colors: colors,
                                name: p1Name,
                                avatarColor: colors.accent,
                                isEditable: isEditable,
                                onDecrement: () => context
                                    .read<TournamentMatchCubit>()
                                    .updatePlayer1Score(
                                      (state.player1Score - 1).clamp(0, 999),
                                    ),
                                onIncrement: () => context
                                    .read<TournamentMatchCubit>()
                                    .updatePlayer1Score(state.player1Score + 1),
                              ),
                            ),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 10.w),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AppText(
                                    text: '${state.player1Score}',
                                    color: colors.onDarkSurface,
                                    fontSize: 32.sp,
                                    fontWeight: FontWeight.w900,
                                  ),
                                  Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 6.w,
                                    ),
                                    child: AppText(
                                      text: ':',
                                      color: colors.onDarkMuted,
                                      fontSize: 28.sp,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  AppText(
                                    text: '${state.player2Score}',
                                    color: colors.onDarkSurface,
                                    fontSize: 32.sp,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: _buildScoreboardPlayer(
                                colors: colors,
                                name: p2Name,
                                avatarColor: const Color(0xFF334155),
                                isEditable: isEditable,
                                onDecrement: () => context
                                    .read<TournamentMatchCubit>()
                                    .updatePlayer2Score(
                                      (state.player2Score - 1).clamp(0, 999),
                                    ),
                                onIncrement: () => context
                                    .read<TournamentMatchCubit>()
                                    .updatePlayer2Score(state.player2Score + 1),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 16.h),

                  // 3. Report Match Result & Scoreboard Proof Card (1:1 with Screen 03 of 51885)
                  if (isEditable)
                    PlaySpotSurfaceCard(
                      padding: EdgeInsets.all(15.w),
                      borderRadius: 18,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AppText(
                            text: AppStrings.reportMatchResult.tr(),
                            color: colors.ink,
                            fontSize: 14.5.sp,
                            fontWeight: FontWeight.w800,
                          ),
                          SizedBox(height: 12.h),

                          // Quick Outcome Selector: I Won / I Lost (1:1 with Screen 03)
                          Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  onTap: () {
                                    final cubit = context
                                        .read<TournamentMatchCubit>();
                                    if (state.player1Score <=
                                        state.player2Score) {
                                      cubit.updatePlayer1Score(
                                        (state.player2Score + 1).clamp(1, 999),
                                      );
                                    }
                                  },
                                  borderRadius: BorderRadius.circular(14.r),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 160),
                                    padding: EdgeInsets.symmetric(
                                      vertical: 12.h,
                                      horizontal: 10.w,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isP1Winning
                                          ? colors.accentSoft
                                          : colors.surfaceSubtle,
                                      borderRadius: BorderRadius.circular(14.r),
                                      border: Border.all(
                                        color: isP1Winning
                                            ? (colors.isDark
                                                  ? colors.secondaryAccent
                                                  : colors.accent)
                                            : colors.border,
                                        width: isP1Winning ? 1.8 : 1,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.emoji_events_rounded,
                                          size: 16.sp,
                                          color: isP1Winning
                                              ? (colors.isDark
                                                    ? colors.secondaryAccent
                                                    : colors.accent)
                                              : colors.inkSecondary,
                                        ),
                                        SizedBox(width: 6.w),
                                        AppText(
                                          text: AppStrings.matchIWon.tr(),
                                          color: isP1Winning
                                              ? (colors.isDark
                                                    ? colors.secondaryAccent
                                                    : colors.accent)
                                              : colors.inkSecondary,
                                          fontSize: 13.sp,
                                          fontWeight: isP1Winning
                                              ? FontWeight.w800
                                              : FontWeight.w700,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(width: 8.w),
                              Expanded(
                                child: InkWell(
                                  onTap: () {
                                    final cubit = context
                                        .read<TournamentMatchCubit>();
                                    if (state.player2Score <=
                                        state.player1Score) {
                                      cubit.updatePlayer2Score(
                                        (state.player1Score + 1).clamp(1, 999),
                                      );
                                    }
                                  },
                                  borderRadius: BorderRadius.circular(14.r),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 160),
                                    padding: EdgeInsets.symmetric(
                                      vertical: 12.h,
                                      horizontal: 10.w,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isP2Winning
                                          ? colors.accentSoft
                                          : colors.surfaceSubtle,
                                      borderRadius: BorderRadius.circular(14.r),
                                      border: Border.all(
                                        color: isP2Winning
                                            ? (colors.isDark
                                                  ? colors.secondaryAccent
                                                  : colors.accent)
                                            : colors.border,
                                        width: isP2Winning ? 1.8 : 1,
                                      ),
                                    ),
                                    child: Center(
                                      child: AppText(
                                        text: AppStrings.matchILost.tr(),
                                        color: isP2Winning
                                            ? (colors.isDark
                                                  ? colors.secondaryAccent
                                                  : colors.accent)
                                            : colors.inkSecondary,
                                        fontSize: 13.sp,
                                        fontWeight: isP2Winning
                                            ? FontWeight.w800
                                            : FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 12.h),

                          if (state.proofFile case final proofFile?) ...[
                            Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(14.r),
                                  child: Image.file(
                                    proofFile,
                                    height: 180.h,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                PositionedDirectional(
                                  top: 8.h,
                                  end: 8.w,
                                  child: CircleAvatar(
                                    backgroundColor: const Color(0xCC0F172A),
                                    child: IconButton(
                                      icon: Icon(
                                        Icons.close,
                                        color: colors.onDarkSurface,
                                        size: 18.sp,
                                      ),
                                      onPressed: () => context
                                          .read<TournamentMatchCubit>()
                                          .setProofFile(null),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ] else ...[
                            CustomPaint(
                              painter: _DashedRRectPainter(
                                color: colors.borderStrong,
                                radius: 14.r,
                              ),
                              child: Container(
                                padding: EdgeInsets.all(18.w),
                                decoration: BoxDecoration(
                                  color: colors.surfaceSubtle,
                                  borderRadius: BorderRadius.circular(14.r),
                                ),
                                child: Column(
                                  children: [
                                    Icon(
                                      TablerIcons.camera_plus,
                                      color: colors.isDark
                                          ? colors.secondaryAccent
                                          : colors.accent,
                                      size: 28.sp,
                                    ),
                                    SizedBox(height: 8.h),
                                    AppText(
                                      text: AppStrings.uploadMatchProof.tr(),
                                      color: colors.ink,
                                      fontSize: 13.sp,
                                      fontWeight: FontWeight.w700,
                                      textAlign: TextAlign.center,
                                    ),
                                    SizedBox(height: 3.h),
                                    AppText(
                                      text: AppStrings.uploadProofHint.tr(),
                                      color: colors.inkMuted,
                                      fontSize: 11.sp,
                                      fontWeight: FontWeight.w500,
                                      textAlign: TextAlign.center,
                                    ),
                                    SizedBox(height: 8.h),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        InkWell(
                                          onTap: () => _pickProofImage(
                                            ImageSource.camera,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                          child: ConstrainedBox(
                                            constraints: const BoxConstraints(
                                              minHeight: 48,
                                            ),
                                            child: Center(
                                              child: PlaySpotStatusPill(
                                                label: AppStrings.camera.tr(),
                                                foregroundColor: colors.isDark
                                                    ? colors.secondaryAccent
                                                    : colors.accent,
                                                backgroundColor:
                                                    colors.accentSoft,
                                                icon: TablerIcons.camera,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ),
                                        ),
                                        SizedBox(width: 10.w),
                                        InkWell(
                                          onTap: () => _pickProofImage(
                                            ImageSource.gallery,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                          child: ConstrainedBox(
                                            constraints: const BoxConstraints(
                                              minHeight: 48,
                                            ),
                                            child: Center(
                                              child: PlaySpotStatusPill(
                                                label: AppStrings.gallery.tr(),
                                                foregroundColor:
                                                    colors.inkSecondary,
                                                backgroundColor:
                                                    colors.surfaceSubtle,
                                                borderColor: colors.border,
                                                icon: TablerIcons.photo,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],

                          SizedBox(height: 16.h),
                          AppButton(
                            buttonConfig: ButtonConfig.gradient(
                              gradient: colors.primaryGradient,
                              glowColor: colors.accent,
                              width: double.infinity,
                              borderRadius: 999,
                              height: 46.h,
                            ),
                            content: ButtonContent(
                              label: AppStrings.submitResult.tr(),
                            ),
                            behavior: TapBehavior(
                              isLoading: state.isSubmittingResult,
                              onTap: () => context
                                  .read<TournamentMatchCubit>()
                                  .submitResult(),
                            ),
                          ),
                          SizedBox(height: 10.h),
                          AppButton(
                            buttonConfig: ButtonConfig(
                              backgroundColor: colors.dangerSoft,
                              width: double.infinity,
                              borderRadius: 999,
                              height: 44.h,
                              textStyle: TextStyle(
                                color: colors.danger,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5.sp,
                              ),
                            ),
                            content: ButtonContent(
                              label: AppStrings.disputeResult.tr(),
                              icon: Icon(
                                Icons.warning_amber_rounded,
                                color: colors.danger,
                                size: 17.sp,
                              ),
                            ),
                            behavior: TapBehavior(
                              isLoading: state.isSubmittingDispute,
                              onTap: _showDisputeDialog,
                            ),
                          ),
                        ],
                      ),
                    ),

                  if (match.status == MatchStatus.pendingConfirmation) ...[
                    AppButton(
                      buttonConfig: ButtonConfig.gradient(
                        gradient: colors.primaryGradient,
                        glowColor: colors.accent,
                        width: double.infinity,
                        borderRadius: 999,
                        height: 46.h,
                      ),
                      content: ButtonContent(
                        label: AppStrings.confirmResult.tr(),
                      ),
                      behavior: TapBehavior(
                        isLoading: state.isConfirmingResult,
                        onTap: () => context
                            .read<TournamentMatchCubit>()
                            .confirmResult(),
                      ),
                    ),
                    SizedBox(height: 10.h),
                    AppButton(
                      buttonConfig: ButtonConfig(
                        backgroundColor: colors.dangerSoft,
                        width: double.infinity,
                        borderRadius: 999,
                        height: 44.h,
                        textStyle: TextStyle(
                          color: colors.danger,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5.sp,
                        ),
                      ),
                      content: ButtonContent(
                        label: AppStrings.disputeResult.tr(),
                      ),
                      behavior: TapBehavior(
                        isLoading: state.isSubmittingDispute,
                        onTap: _showDisputeDialog,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildScoreboardPlayer({
    required PlaySpotColors colors,
    required String name,
    required Color avatarColor,
    required bool isEditable,
    required VoidCallback onDecrement,
    required VoidCallback onIncrement,
  }) {
    return Column(
      children: [
        Container(
          width: 48.w,
          height: 48.w,
          decoration: BoxDecoration(
            color: avatarColor,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: AppText(
            text: _initials(name),
            color: Colors.white,
            fontSize: 15.sp,
            fontWeight: FontWeight.w800,
          ),
        ),
        SizedBox(height: 8.h),
        AppText(
          text: name,
          color: colors.onDarkSurface,
          fontSize: 12.5.sp,
          fontWeight: FontWeight.w700,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        SizedBox(height: 2.h),
        AppText(
          text: AppStrings.checkedIn.tr(),
          color: avatarColor == colors.accent
              ? const Color(0xFF34D399)
              : colors.onDarkMuted,
          fontSize: 10.sp,
          fontWeight: FontWeight.w600,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        if (isEditable) ...[
          SizedBox(height: 8.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _miniStepBtn(TablerIcons.minus, onDecrement),
              SizedBox(width: 8.w),
              _miniStepBtn(TablerIcons.plus, onIncrement, highlight: true),
            ],
          ),
        ],
      ],
    );
  }

  Widget _miniStepBtn(
    IconData icon,
    VoidCallback onTap, {
    bool highlight = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        width: 28.w,
        height: 28.w,
        decoration: BoxDecoration(
          color: highlight
              ? PlaySpotColors.of(context).accent
              : Colors.white.withValues(alpha: 0.12),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 15.sp),
      ),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  final Color color;
  final double radius;

  const _DashedRRectPainter({required this.color, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);

    const dashWidth = 5.0;
    const dashSpace = 4.0;
    for (final metric in path.computeMetrics()) {
      double distance = 0.0;
      while (distance < metric.length) {
        final next = (distance + dashWidth).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
