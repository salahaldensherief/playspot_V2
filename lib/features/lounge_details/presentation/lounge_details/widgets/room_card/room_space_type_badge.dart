import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/features/lounge_details/data/models/room_model.dart';
import 'room_archetype.dart';
import 'room_theme_extension.dart';

class RoomSpaceTypeBadge extends StatelessWidget {
  final RoomModel room;
  final bool isArabic;
  final Color themeColor;

  const RoomSpaceTypeBadge({
    super.key,
    required this.room,
    required this.isArabic,
    required this.themeColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final label = switch (room.spaceTypeName) {
      'private' => AppStrings.roomPrivate.tr(),
      'open_area' => AppStrings.openArea.tr(),
      'vip_room' => AppStrings.vipRoom.tr(),
      'standard_room' => AppStrings.standardRoom.tr(),
      _ => room.spaceType?.trim() ?? '',
    };
    if (label.isEmpty) return const SizedBox.shrink();
    final isNeutral =
        room.archetype == RoomArchetype.standard ||
        room.archetype == RoomArchetype.pc;
    return Container(
      margin: EdgeInsets.symmetric(vertical: 4.h),
      padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 3.h),
      decoration: BoxDecoration(
        color: isNeutral ? colors.surfaceSunken : room.archetypeSoftBg(colors),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isNeutral
              ? colors.border
              : themeColor.withValues(alpha: 0.25),
        ),
      ),
      child: AppText(
        text: label,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: isNeutral ? colors.inkSecondary : themeColor,
        letterSpacing: 0.2,
      ),
    );
  }
}
