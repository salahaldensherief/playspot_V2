import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../art_core/app_strings.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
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
          borderRadius: BorderRadius.circular(16.r),
          side: BorderSide(color: colors.danger.withValues(alpha: 0.5)),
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
                SizedBox(height: 16.h),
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
                  style: TextStyle(
                    color: colors.ink,
                    fontSize: 13.sp,
                  ),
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
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12.r),
                      borderSide: BorderSide(color: colors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12.r),
                      borderSide: BorderSide(color: colors.accent),
                    ),
                  ),
                ),
                SizedBox(height: 20.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    AppButton(
                      buttonConfig: ButtonConfig(
                        backgroundColor: Colors.transparent,
                        borderColor: colors.borderStrong,
                        isOutlined: true,
                        width: 90.w,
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

        return Scaffold(
          backgroundColor: colors.canvas,
          appBar: AppBar(
            backgroundColor: colors.canvas,
            elevation: 0,
            leading: const BackButtonWidget(),
            title: AppText(
              text: AppStrings.matchDetails.tr(),
              style: TextStyle(
                color: colors.ink,
                fontSize: 18.sp,
                fontWeight: FontWeight.bold,
              ),
            ),
            centerTitle: true,
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(20.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (match.status == MatchStatus.pendingConfirmation &&
                      match.confirmationDeadline != null) ...[
                    MatchCountdownTimer(
                      deadline: match.confirmationDeadline ?? DateTime.now(),
                      onExpired: () {
                        context.read<TournamentMatchCubit>().confirmResult();
                      },
                    ),
                    SizedBox(height: 20.h),
                  ],

                  if (match.stationNumber != null) ...[
                    PlaySpotSurfaceCard(
                      padding: EdgeInsets.symmetric(
                        horizontal: 16.w,
                        vertical: 8.h,
                      ),
                      borderRadius: 999,
                      borderColor: colors.accent.withValues(alpha: 0.35),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            TablerIcons.device_tv,
                            color: colors.accent,
                            size: 18.sp,
                          ),
                          SizedBox(width: 8.w),
                          AppText(
                            text:
                                '${AppStrings.roomStation.tr()}: ${match.stationNumber}',
                            style: TextStyle(
                              color: colors.ink,
                              fontWeight: FontWeight.bold,
                              fontSize: 13.sp,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 24.h),
                  ],

                  // Players Scoreboard Card
                  PlaySpotSurfaceCard(
                    padding: EdgeInsets.all(20.w),
                    borderRadius: 20,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        Expanded(
                          child: _buildPlayerScoreColumn(
                            colors: colors,
                            name: match.player1Name ?? AppStrings.player1.tr(),
                            score: state.player1Score,
                            onIncrement: () => context
                                .read<TournamentMatchCubit>()
                                .updatePlayer1Score(state.player1Score + 1),
                            onDecrement: () => context
                                .read<TournamentMatchCubit>()
                                .updatePlayer1Score(
                                  (state.player1Score - 1).clamp(0, 999),
                                ),
                            isEditable:
                                match.status == MatchStatus.inProgress ||
                                match.status == MatchStatus.scheduled,
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12.w),
                          child: AppText(
                            text: AppStrings.vs.tr(),
                            style: TextStyle(
                              color: colors.accent,
                              fontSize: 22.sp,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Expanded(
                          child: _buildPlayerScoreColumn(
                            colors: colors,
                            name: match.player2Name ?? AppStrings.player2.tr(),
                            score: state.player2Score,
                            onIncrement: () => context
                                .read<TournamentMatchCubit>()
                                .updatePlayer2Score(state.player2Score + 1),
                            onDecrement: () => context
                                .read<TournamentMatchCubit>()
                                .updatePlayer2Score(
                                  (state.player2Score - 1).clamp(0, 999),
                                ),
                            isEditable:
                                match.status == MatchStatus.inProgress ||
                                match.status == MatchStatus.scheduled,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 24.h),

                  // Proof Screenshot Section
                  if (match.status == MatchStatus.inProgress ||
                      match.status == MatchStatus.scheduled) ...[
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: AppText(
                        text: AppStrings.uploadMatchProof.tr(),
                        style: TextStyle(
                          color: colors.ink,
                          fontSize: 14.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    SizedBox(height: 8.h),

                    if (state.proofFile case final proofFile?) ...[
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12.r),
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
                              backgroundColor:
                                  const Color(0xFF0F172A).withValues(alpha: 0.75),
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
                      Row(
                        children: [
                          Expanded(
                            child: PlaySpotSurfaceCard(
                              padding: EdgeInsets.symmetric(vertical: 20.h),
                              borderRadius: 12,
                              backgroundColor: colors.surfaceSunken,
                              elevated: false,
                              onTap: () => _pickProofImage(ImageSource.gallery),
                              child: Column(
                                children: [
                                  Icon(
                                    TablerIcons.photo,
                                    color: colors.accent,
                                    size: 28.sp,
                                  ),
                                  SizedBox(height: 6.h),
                                  AppText(
                                    text: AppStrings.gallery.tr(),
                                    style: TextStyle(
                                      color: colors.inkSecondary,
                                      fontSize: 12.sp,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          SizedBox(width: 12.w),
                          Expanded(
                            child: PlaySpotSurfaceCard(
                              padding: EdgeInsets.symmetric(vertical: 20.h),
                              borderRadius: 12,
                              backgroundColor: colors.surfaceSunken,
                              elevated: false,
                              onTap: () => _pickProofImage(ImageSource.camera),
                              child: Column(
                                children: [
                                  Icon(
                                    TablerIcons.camera,
                                    color: colors.accent,
                                    size: 28.sp,
                                  ),
                                  SizedBox(height: 6.h),
                                  AppText(
                                    text: AppStrings.camera.tr(),
                                    style: TextStyle(
                                      color: colors.inkSecondary,
                                      fontSize: 12.sp,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    SizedBox(height: 28.h),

                    AppButton(
                      buttonConfig: ButtonConfig.gradient(
                        gradient: colors.primaryGradient,
                        glowColor: colors.accent,
                        width: double.infinity,
                      ),
                      content: ButtonContent(
                        label: AppStrings.submitResult.tr(),
                      ),
                      behavior: TapBehavior(
                        isLoading: state.isSubmittingResult,
                        onTap: () =>
                            context.read<TournamentMatchCubit>().submitResult(),
                      ),
                    ),
                  ],

                  if (match.status == MatchStatus.pendingConfirmation) ...[
                    Row(
                      children: [
                        Expanded(
                          child: AppButton(
                            buttonConfig: ButtonConfig.gradient(
                              gradient: colors.primaryGradient,
                              glowColor: colors.accent,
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
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: AppButton(
                            buttonConfig: ButtonConfig(
                              backgroundColor: colors.danger,
                              textStyle: TextStyle(
                                color: colors.onAccent,
                                fontWeight: FontWeight.w700,
                                fontSize: 14.sp,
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
                        ),
                      ],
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

  Widget _buildPlayerScoreColumn({
    required PlaySpotColors colors,
    required String name,
    required int score,
    required VoidCallback onIncrement,
    required VoidCallback onDecrement,
    required bool isEditable,
  }) {
    return Column(
      children: [
        AppText(
          text: name,
          style: TextStyle(
            color: colors.ink,
            fontWeight: FontWeight.bold,
            fontSize: 15.sp,
          ),
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        SizedBox(height: 12.h),
        Container(
          padding: EdgeInsets.all(12.w),
          decoration: BoxDecoration(
            color: colors.surfaceSunken,
            borderRadius: BorderRadius.circular(14.r),
            border: Border.all(
              color: colors.accent.withValues(alpha: 0.28),
            ),
          ),
          child: Column(
            children: [
              AppText(
                text: '$score',
                style: TextStyle(
                  color: colors.accent,
                  fontSize: 28.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (isEditable) ...[
                SizedBox(height: 8.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      icon: Icon(
                        TablerIcons.minus,
                        color: colors.inkSecondary,
                        size: 20.sp,
                      ),
                      onPressed: onDecrement,
                    ),
                    IconButton(
                      icon: Icon(
                        TablerIcons.plus,
                        color: colors.accent,
                        size: 20.sp,
                      ),
                      onPressed: onIncrement,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
