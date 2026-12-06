import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:playspot/art_core/theme/app_sizes.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/art_core/widgets/text/font_manager.dart';
import 'package:playspot/features/home/data/models/lounge_model.dart';

import 'lounge_detail_panel.dart';
import 'lounge_location_summary.dart';
import 'lounge_operating_hours.dart';
import 'lounge_payment_summary.dart';
import 'lounge_rating_summary.dart';
import 'lounge_room_comparison.dart';

class LoungeInfoSection extends StatelessWidget {
  final LoungeModel lounge;
  const LoungeInfoSection({super.key, required this.lounge});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final description =
        (lounge.getDescription(context.locale.languageCode == 'ar') ?? '')
            .trim();
    final hasAboutContent = description.isNotEmpty || lounge.rating > 0;

    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: AppSizes.screenPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hasAboutContent)
              LoungeDetailPanel(
                titleKey: 'lounge_about_section',
                icon: Icons.info_outline_rounded,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (lounge.rating > 0) LoungeRatingSummary(lounge: lounge),
                    if (description.isNotEmpty)
                      Padding(
                        padding: EdgeInsets.only(
                          top: lounge.rating > 0 ? 12 : 0,
                        ),
                        child: AppText(
                          text: description,
                          fontFamily: FontsManager.getFontFamily(context),
                          fontSize: 13.5,
                          color: colors.inkSecondary,
                          height: 1.5,
                          maxLines: 3,
                          showAllTextOnTap: true,
                        ),
                      ),
                  ],
                ),
              ),
            LoungeDetailPanel(
              titleKey: 'lounge_visit_section',
              collapsible: true,
              icon: Icons.near_me_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LoungeOperatingHours(lounge: lounge),
                  Divider(height: 28, color: colors.border),
                  LoungeLocationSummary(lounge: lounge),
                ],
              ),
            ),
            if (lounge.allowCashPayment ||
                (lounge.effectiveWalletNumber?.trim().isNotEmpty ?? false) ||
                (lounge.effectiveInstapayHandle?.trim().isNotEmpty ?? false) ||
                lounge.requirePrepaidFirstTime)
              LoungeDetailPanel(
                titleKey: 'lounge_payment_section',
                collapsible: true,
                icon: Icons.account_balance_wallet_outlined,
                child: LoungePaymentSummary(lounge: lounge),
              ),
            const LoungeRoomComparison(),
          ],
        ),
      ),
    );
  }
}
