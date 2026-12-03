import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/features/tournaments/domain/entities/tournament_entity.dart';

class LoungeTournamentBanner extends StatelessWidget {
  final TournamentEntity tournament;
  const LoungeTournamentBanner({super.key, required this.tournament});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final actionColor = colors.isDark ? colors.secondaryAccent : colors.accent;
    return SliverToBoxAdapter(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colors.surfaceSubtle,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppText(
              text: tournament.title,
              style: TextStyle(fontWeight: FontWeight.bold, color: colors.ink),
            ),
            const SizedBox(height: 8),
            AppText(
              text:
                  '${tournament.game} · ${tournament.entryFee} ${AppStrings.egp.tr()}',
              style: TextStyle(color: colors.inkSecondary),
            ),
            const SizedBox(height: 8),
            AppButton(
              content: ButtonContent(label: AppStrings.tournamentDetails.tr()),
              behavior: ButtonBehavior.tap(
                onTap: () => context.pushNamed(
                  RouterKeys.tournamentDetails,
                  pathParameters: {'id': tournament.id},
                ),
              ),
              buttonConfig: ButtonConfig.outlined(
                height: 48 * MediaQuery.textScalerOf(context).scale(1),
                borderColor: actionColor,
                textStyle: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: actionColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
