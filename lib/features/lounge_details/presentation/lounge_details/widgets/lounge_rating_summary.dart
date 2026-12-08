import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:playspot/art_core/widgets/rating/rating_display_widget.dart';
import 'package:playspot/features/home/data/models/lounge_model.dart';

class LoungeRatingSummary extends StatelessWidget {
  final LoungeModel lounge;
  const LoungeRatingSummary({super.key, required this.lounge});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (lounge.rating > 0 || (lounge.totalReviews ?? 0) > 0) ...[
          RatingDisplayWidget(rating: lounge.rating, starSize: 18, spacing: 2),
          AppText(
            text: lounge.totalReviews == null
                ? lounge.rating.toStringAsFixed(1)
                : AppStrings.loungeRatingSummary.tr(
                    namedArgs: {
                      'rating': lounge.rating.toStringAsFixed(1),
                      'count': '${lounge.totalReviews}',
                    },
                  ),
            style: TextStyle(fontWeight: FontWeight.bold, color: colors.ink),
          ),
        ] else if (lounge.totalReviews == 0)
          AppText(
            text: AppStrings.loungeNoReviews.tr(),
            style: TextStyle(color: colors.inkSecondary),
          ),
      ],
    );
  }
}
