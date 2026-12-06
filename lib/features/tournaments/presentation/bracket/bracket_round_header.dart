import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_icons.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/svg_icon/play_spot_svg_icon.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';

class BracketRoundHeader extends StatelessWidget {
  final int roundsFromFinal;
  final int matchCountInRound;

  const BracketRoundHeader({
    super.key,
    required this.roundsFromFinal,
    required this.matchCountInRound,
  });

  String _label() {
    if (roundsFromFinal == 0) {
      return AppStrings.tournamentFinal.tr();
    }

    if (roundsFromFinal == 1) {
      return AppStrings.tournamentSemiFinal.tr();
    }

    if (roundsFromFinal == 2) {
      return AppStrings.tournamentQuarterFinal.tr();
    }

    return AppStrings.roundOf.tr(args: ['$matchCountInRound']);
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final isFinal = roundsFromFinal == 0;
    return Container(
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
      decoration: BoxDecoration(
        color: isFinal ? colors.goldSoft : colors.accentSoft,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isFinal
              ? colors.gold.withValues(alpha: 0.45)
              : colors.accent.withValues(alpha: 0.35),
        ),
      ),
      child: AppText(
        text: _label(),
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: isFinal ? colors.gold : colors.accent,
          fontWeight: FontWeight.bold,
          fontSize: 10,
        ),
      ),
    );
  }
}

class BracketEmptyState extends StatelessWidget {
  const BracketEmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const PlaySpotSvgIcon(
          PlaySpotIcons.bracket,
          size: 56,
        ),
        const SizedBox(height: 16),
        AppText(
          text: AppStrings.tournamentBracket.tr(),
          style: TextStyle(
            color: colors.inkSecondary,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
