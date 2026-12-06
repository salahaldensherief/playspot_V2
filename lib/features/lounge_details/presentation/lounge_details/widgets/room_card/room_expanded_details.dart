import '../../room_card_presentation.dart';
import 'room_theme_extension.dart';
import 'package:flutter/material.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/features/lounge_details/data/models/room_model.dart';
import 'room_constants.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'room_features_details.dart';
import 'room_activities_details.dart';
import 'room_gallery_button.dart';
import 'room_selection_configuration.dart';

class RoomExpandedDetails extends StatelessWidget {
  final RoomModel room;
  final bool isArabic;
  final bool isExpanded;
  final RoomCardPresentation data;
  const RoomExpandedDetails({
    super.key,
    required this.room,
    required this.isArabic,
    required this.isExpanded,
    required this.data,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final accent = room.archetypeAccent(colors);
    final features = room.getFeatures(isArabic);
    final configuration =
        (isExpanded || data.isSelected) &&
        (room.supportsPlayModePricing || room.extraControllerPrice > 0);
    final sections = <Widget>[
      if (configuration)
        RoomSelectionConfiguration(room: room, themeColor: accent),
      if (features.isNotEmpty)
        RoomFeaturesDetails(features: features, color: accent),
      if (room.activityNames.isNotEmpty)
        RoomActivitiesDetails(
          activities: room.activityOptions.isEmpty
              ? room.activityNames
              : room.activityOptions.map((a) {
                  final single = a.singleRate ?? room.hourlyRate;
                  final multi = a.multiRate;
                  return '${a.displayName} · ${AppStrings.singlePlay.tr()} ${single.toStringAsFixed(2)}'
                      '${multi != null && multi != single ? ' / ${AppStrings.multiPlay.tr()} ${multi.toStringAsFixed(2)}' : ''}'
                      ' ${AppStrings.egp.tr()}/${AppStrings.hourUnit.tr()}';
                }).toList(),
          color: accent,
        ),
      if (room.activityOptions.isNotEmpty)
        AppText(
          text: AppStrings.activityBaseRateNote.tr(),
          fontSize: 12,
          color: colors.inkSecondary,
        ),
      if (room.images.isNotEmpty)
        RoomGalleryButton(room: room, themeColor: accent),
    ];
    if (sections.isEmpty) return const SizedBox.shrink();
    return AnimatedCrossFade(
      firstChild: const SizedBox.shrink(),
      secondChild: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Divider(color: colors.border),
            for (final section in sections)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: section,
              ),
          ],
        ),
      ),
      crossFadeState: isExpanded || data.isSelected
          ? CrossFadeState.showSecond
          : CrossFadeState.showFirst,
      duration: RoomConstants.animationDuration,
    );
  }
}
