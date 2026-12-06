import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/utils/app_logger.dart';
import 'package:playspot/art_core/theme/app_sizes.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import '../lounge_details_cubit.dart';
import '../lounge_details_state.dart';

class SpaceTypeSelector extends StatelessWidget {
  const SpaceTypeSelector({super.key});

  static const List<String> _orderedKeys = [
    'all',
    'vip_room',
    'standard_room',
    'private',
    'open_area',
    'simulator',
    'vr',
  ];

  static const Map<String, IconData> _spaceTypeIcons = {
    'all': Icons.grid_view,
    'vip_room': Icons.stars,
    'standard_room': Icons.meeting_room,
    'private': Icons.lock_outline,
    'open_area': Icons.monitor,
    'simulator': Icons.speed,
    'vr': Icons.view_in_ar,
  };

  static Color _spaceTypeColor(PlaySpotColors colors, String key) {
    switch (key) {
      case 'vip_room':
        return colors.warning;
      case 'standard_room':
      case 'private':
      case 'vr':
        return colors.purple;
      case 'simulator':
        return colors.cyan;
      case 'all':
      case 'open_area':
      default:
        return colors.accent;
    }
  }

  static String _getSpaceTypeLabel(String key) {
    switch (key) {
      case 'all':
        return AppStrings.all.tr();
      case 'vip_room':
        return AppStrings.vipRoom.tr();
      case 'private':
        return AppStrings.roomPrivate.tr();
      case 'standard_room':
        return AppStrings.standardRoom.tr();
      case 'open_area':
        return AppStrings.openArea.tr();
      case 'simulator':
        return AppStrings.simulator.tr();
      case 'vr':
        return AppStrings.vr.tr();
      default:
        if (kDebugMode) {
          AppLogger.debug(
            "⚠️ SpaceTypeSelector: Unrecognized space type key '$key' from database.",
          );
        }
        return key.replaceAll('_', ' ').toUpperCase();
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LoungeDetailsCubit, LoungeDetailsState>(
      buildWhen: (previous, current) =>
          previous.selectedSpaceType != current.selectedSpaceType ||
          previous.rooms != current.rooms,
      builder: (context, state) {
        if (state.rooms.isEmpty) {
          return const SizedBox.shrink();
        }

        final availableTypeSlugs = state.rooms
            .map((room) => room.spaceTypeName?.toLowerCase().trim())
            .where((slug) => slug != null && slug.isNotEmpty)
            .toSet();

        final activeKeys = _orderedKeys
            .where((key) => key == 'all' || availableTypeSlugs.contains(key))
            .toList();
        final dynamicKeys =
            availableTypeSlugs
                .whereType<String>()
                .where((key) => key != 'all' && !_orderedKeys.contains(key))
                .toList()
              ..sort();

        final displayKeys = [...activeKeys, ...dynamicKeys];

        return Container(
          height: 48 * MediaQuery.textScalerOf(context).scale(1),
          margin: EdgeInsets.symmetric(vertical: 12.h),
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: AppSizes.screenPadding),
            itemCount: displayKeys.length,
            itemBuilder: (context, index) {
              final colors = PlaySpotColors.of(context);
              final key = displayKeys[index];
              final isSelected = state.selectedSpaceType == key;
              final icon = _spaceTypeIcons[key] ?? Icons.meeting_room;
              final themeColor = colors.isDark
                  ? _spaceTypeColor(colors, key)
                  : colors.accent;
              final label = _getSpaceTypeLabel(key);

              return GestureDetector(
                onTap: () =>
                    context.read<LoungeDetailsCubit>().setSpaceType(key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: EdgeInsetsDirectional.only(end: 8.w),
                  padding: EdgeInsets.symmetric(horizontal: 14.w),
                  decoration: BoxDecoration(
                    color: isSelected ? themeColor : colors.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: isSelected ? themeColor : colors.border,
                    ),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: themeColor.withValues(alpha: 0.25),
                              blurRadius: 8,
                              offset: const Offset(0, 4),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        icon,
                        size: 18,
                        color: isSelected ? colors.onAccent : themeColor,
                      ),
                      SizedBox(width: 8.w),
                      AppText(
                        text: label,
                        fontSize: 13,
                        fontWeight: isSelected
                            ? FontWeight.bold
                            : FontWeight.w500,
                        color: isSelected
                            ? colors.onAccent
                            : colors.inkSecondary,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
