import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/features/lounge_details/data/models/room_model.dart';
import '../../room_card_presentation.dart';
import 'room_archetype.dart';
import 'room_archetype_banner.dart';
import 'room_constants.dart';
import 'room_expanded_details.dart';
import 'room_main_content.dart';
import 'room_theme_extension.dart';

class RoomCardBody extends StatelessWidget {
  final RoomModel room;
  final RoomCardPresentation data;
  final bool expanded;
  final VoidCallback onToggle;

  const RoomCardBody({
    super.key,
    required this.room,
    required this.data,
    required this.expanded,
    required this.onToggle,
  });

  Color _borderColor(PlaySpotColors colors) {
    final accent = room.archetypeAccent(colors);
    if (data.isSelected) return accent;
    if (!data.isAvailable) return colors.danger.withValues(alpha: 0.35);
    if (room.archetype == RoomArchetype.billiards ||
        room.archetype == RoomArchetype.pingPong ||
        room.archetype == RoomArchetype.vip) {
      return accent.withValues(alpha: colors.isDark ? 0.42 : 0.32);
    }
    if (data.hasOffer(room)) return colors.warning.withValues(alpha: 0.45);
    return colors.border;
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final accent = room.archetypeAccent(colors);
    final borderColor = _borderColor(colors);
    final isSelected = data.isSelected;
    final cardBg = isSelected
        ? Color.alphaBlend(
            accent.withValues(alpha: colors.isDark ? 0.14 : 0.05),
            colors.surface,
          )
        : (data.isAvailable ? colors.surface : colors.surfaceSunken);

    return GestureDetector(
      onTap: onToggle,
      child: AnimatedContainer(
        duration: RoomConstants.animationDuration,
        margin: const EdgeInsets.only(bottom: 12),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: borderColor,
            width: isSelected ? 1.8 : 1.0,
          ),
          boxShadow: colors.cardShadow,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RoomArchetypeBanner(archetype: room.archetype),
            RoomMainContent(room: room, data: data, expanded: expanded),
            RoomExpandedDetails(
              room: room,
              isArabic: context.locale.languageCode == 'ar',
              isExpanded: expanded,
              data: data,
            ),
          ],
        ),
      ),
    );
  }
}
