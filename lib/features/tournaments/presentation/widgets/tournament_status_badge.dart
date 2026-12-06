import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../../art_core/app_strings.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/badges/play_spot_status_pill.dart';
import '../../domain/entities/tournament_entity.dart';

class TournamentStatusBadge extends StatelessWidget {
  final TournamentStatus status;
  final bool compact;
  final bool onDarkMedia;

  const TournamentStatusBadge({
    super.key,
    required this.status,
    this.compact = false,
    this.onDarkMedia = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final config = _resolveConfig(colors, status);

    final bg = onDarkMedia
        ? const Color(0xCC0F172A)
        : config.backgroundColor;
    final fg = onDarkMedia && !colors.isDark
        ? _brightenForDarkMedia(colors, status, config.foregroundColor)
        : config.foregroundColor;

    return PlaySpotStatusPill(
      label: config.label,
      foregroundColor: fg,
      backgroundColor: bg,
      borderColor: fg.withValues(alpha: onDarkMedia ? 0.55 : 0.28),
      showDot: true,
      fontSize: compact ? 10 : 11,
    );
  }

  Color _brightenForDarkMedia(
    PlaySpotColors colors,
    TournamentStatus status,
    Color fallback,
  ) {
    switch (status) {
      case TournamentStatus.published:
      case TournamentStatus.registrationOpen:
        return const Color(0xFF93C5FD);
      case TournamentStatus.registrationClosed:
      case TournamentStatus.checkInOpen:
        return const Color(0xFFFCD34D);
      case TournamentStatus.drawCompleted:
      case TournamentStatus.inProgress:
        return const Color(0xFFFDA4AF);
      case TournamentStatus.completed:
        return const Color(0xFF6EE7B7);
      case TournamentStatus.cancelled:
        return const Color(0xFFFCA5A5);
      case TournamentStatus.draft:
      case TournamentStatus.checkInClosed:
        return colors.onDarkMuted;
    }
  }

  _TournamentBadgeConfig _resolveConfig(
    PlaySpotColors colors,
    TournamentStatus status,
  ) {
    switch (status) {
      case TournamentStatus.draft:
        return _TournamentBadgeConfig(
          label: AppStrings.draft.tr(),
          backgroundColor: colors.surfaceSunken,
          foregroundColor: colors.inkSecondary,
        );
      case TournamentStatus.published:
      case TournamentStatus.registrationOpen:
        return _TournamentBadgeConfig(
          label: AppStrings.registrationOpen.tr(),
          backgroundColor: colors.accentSoft,
          foregroundColor: colors.accent,
        );
      case TournamentStatus.registrationClosed:
        return _TournamentBadgeConfig(
          label: AppStrings.registrationClosed.tr(),
          backgroundColor: colors.warningSoft,
          foregroundColor: colors.warning,
        );
      case TournamentStatus.checkInOpen:
        return _TournamentBadgeConfig(
          label: AppStrings.checkInOpen.tr(),
          backgroundColor: colors.warningSoft,
          foregroundColor: colors.warning,
        );
      case TournamentStatus.checkInClosed:
        return _TournamentBadgeConfig(
          label: AppStrings.checkInClosed.tr(),
          backgroundColor: colors.surfaceSunken,
          foregroundColor: colors.inkSecondary,
        );
      case TournamentStatus.drawCompleted:
      case TournamentStatus.inProgress:
        return _TournamentBadgeConfig(
          label: AppStrings.tournamentInProgress.tr(),
          backgroundColor: colors.coralSoft,
          foregroundColor: colors.coral,
        );
      case TournamentStatus.completed:
        return _TournamentBadgeConfig(
          label: AppStrings.tournamentCompleted.tr(),
          backgroundColor: colors.successSoft,
          foregroundColor: colors.success,
        );
      case TournamentStatus.cancelled:
        return _TournamentBadgeConfig(
          label: AppStrings.tournamentCancelled.tr(),
          backgroundColor: colors.dangerSoft,
          foregroundColor: colors.danger,
        );
    }
  }
}

class _TournamentBadgeConfig {
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;

  const _TournamentBadgeConfig({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
  });
}
