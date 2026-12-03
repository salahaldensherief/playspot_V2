import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/directions_button.dart';
import 'package:playspot/features/home/data/models/lounge_model.dart';

class LoungeLocationSummary extends StatelessWidget {
  final LoungeModel lounge;
  const LoungeLocationSummary({super.key, required this.lounge});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final address = (lounge.address ?? '').trim();
    final city = (lounge.city ?? '').trim();
    final distance = lounge.getFormattedDistance(
      isArabic: context.locale.languageCode == 'ar',
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (address.isNotEmpty || city.isNotEmpty)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.location_on_outlined,
                size: 20,
                color: colors.inkSecondary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppText(
                  text: address.isNotEmpty ? address : city,
                  style: TextStyle(color: colors.ink),
                ),
              ),
            ],
          ),
        if (distance.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: AppText(
              text:
                  (lounge.distanceIsApproximate
                          ? 'lounge_distance_estimate'
                          : 'lounge_distance_summary')
                      .tr(namedArgs: {'distance': distance}),
              style: TextStyle(fontSize: 12, color: colors.inkSecondary),
            ),
          ),
        if (lounge.lat != null && lounge.lng != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: DirectionsButton(
              lat: lounge.lat,
              lng: lounge.lng,
              isFullWidth: true,
            ),
          ),
      ],
    );
  }
}
