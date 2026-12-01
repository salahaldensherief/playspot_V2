import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/features/lounge_details/data/models/room_model.dart';
import 'room_theme_extension.dart';

class RoomHeader extends StatelessWidget {
  final RoomModel room;
  final bool isArabic;
  final bool isAvailable;
  final bool isExpanded;
  final Color themeColor;

  const RoomHeader({
    super.key,
    required this.room,
    required this.isArabic,
    required this.isAvailable,
    required this.isExpanded,
    required this.themeColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final effectiveAccent = colors.isDark ? themeColor : colors.accent;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(room.icon, color: effectiveAccent, size: 20),
        10.horizontalSpace,
        Expanded(
          child: AppText(
            text: room.getDisplayTitle(isArabic),
            fontSize: 14,
            fontWeight: FontWeight.w900,
            color: isAvailable ? colors.ink : colors.inkSecondary,
            maxLines: isExpanded ? 5 : 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (room.hasExpandableDetails)
          Icon(
            isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
            color: colors.isDark
                ? effectiveAccent.withValues(alpha: 0.5)
                : colors.inkSecondary,
            size: 18,
          ),
      ],
    );
  }
}
