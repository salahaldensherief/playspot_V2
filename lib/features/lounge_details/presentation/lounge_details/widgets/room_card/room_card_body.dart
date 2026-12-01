import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/layout/glass_container.dart';
import 'package:playspot/features/lounge_details/data/models/room_model.dart';
import '../../room_card_presentation.dart';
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
    final accent = colors.isDark ? room.themeColor : colors.accent;
    if (data.isSelected) return accent;
    if (data.hasOffer(room)) return colors.warning.withValues(alpha: 0.45);
    if (data.isAvailable) {
      return colors.isDark ? accent.withValues(alpha: 0.45) : colors.border;
    }
    return colors.danger.withValues(alpha: 0.4);
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return GestureDetector(
      onTap: onToggle,
      child: AnimatedContainer(
        duration: RoomConstants.animationDuration,
        margin: const EdgeInsets.only(bottom: 12),
        child: GlassContainer(
          borderRadius: RoomConstants.borderRadius,
          borderOpacity: data.isSelected || expanded ? 0.3 : 0.05,
          useBorderColorForGradient: false,
          color: colors.isDark ? Colors.white.withValues(alpha: 0.02) : null,
          borderColor: _borderColor(colors),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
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
      ),
    );
  }
}
