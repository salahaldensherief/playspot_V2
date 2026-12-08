import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/features/home/data/models/lounge_model.dart';

class LoungeDiscountBanner extends StatelessWidget {
  final LoungeModel lounge;
  const LoungeDiscountBanner({super.key, required this.lounge});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: colors.warningSoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.warning.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.local_offer_rounded, color: colors.warning, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: AppText(
              text:
                  lounge.getDiscountTitle(
                    context.locale.languageCode == 'ar',
                  ) ??
                  AppStrings.activeOffer.tr(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.ink,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(width: 8),
          AppText(
            text: '${lounge.discountPercentage}%',
            style: TextStyle(
              color: colors.warning,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}
