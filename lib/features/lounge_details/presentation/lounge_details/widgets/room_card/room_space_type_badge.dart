import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_icons.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/svg_icon/play_spot_svg_icon.dart';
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

  String _archetypeIcon(RoomArchetype archetype) {
    return switch (archetype) {
      RoomArchetype.vip => PlaySpotIcons.vipCrown,
      RoomArchetype.billiards => PlaySpotIcons.billiards,
      RoomArchetype.pingPong => PlaySpotIcons.pingPong,
      RoomArchetype.pc => PlaySpotIcons.pcRig,
      RoomArchetype.standard => PlaySpotIcons.gamepad,
    };
  }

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
      padding: EdgeInsetsDirectional.symmetric(horizontal: 9.w, vertical: 3.h),
      decoration: BoxDecoration(
        color: isNeutral ? colors.surfaceSunken : room.archetypeSoftBg(colors),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isNeutral ? colors.border : themeColor.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PlaySpotSvgIcon(_archetypeIcon(room.archetype), size: 14.sp),
          SizedBox(width: 5.w),
          Flexible(
            child: AppText(
              text: label,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: isNeutral ? colors.inkSecondary : themeColor,
              letterSpacing: 0.2,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
