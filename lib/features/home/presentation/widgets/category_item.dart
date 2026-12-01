import 'package:flutter/material.dart';

import '../../../../art_core/theme/play_spot_icons.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/svg_icon/play_spot_svg_icon.dart';
import '../../../../art_core/widgets/text/app_text.dart';
import '../../../../art_core/widgets/text/font_manager.dart';

class CategoryItem extends StatelessWidget {
  const CategoryItem({
    super.key,
    required this.name,
    required this.icon,
    this.isSelected = false,
    this.onTap,
  });

  final String name;
  final IconData icon;
  final bool isSelected;
  final VoidCallback? onTap;

  String _resolveLuxurySvg(String label) {
    final lower = label.toLowerCase();
    if (lower.contains('billiard') || lower.contains('بلياردو')) {
      return PlaySpotIcons.billiards;
    }
    if (lower.contains('ping') ||
        lower.contains('tennis') ||
        lower.contains('بينج')) {
      return PlaySpotIcons.pingPong;
    }
    if (lower.contains('pc') ||
        lower.contains('esport') ||
        lower.contains('كمبيوتر')) {
      return PlaySpotIcons.pcRig;
    }
    if (lower.contains('vip') || lower.contains('majlis')) {
      return PlaySpotIcons.vipCrown;
    }
    if (lower.contains('card') ||
        lower.contains('كوتشينة') ||
        lower.contains('استيميشن') ||
        lower.contains('دومينو')) {
      return PlaySpotIcons.cards;
    }
    if (lower.contains('tournament') || lower.contains('بطول')) {
      return PlaySpotIcons.trophy;
    }
    return PlaySpotIcons.gamepad;
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return FilterChip(
      selected: isSelected,
      onSelected: onTap == null ? null : (_) => onTap?.call(),
      backgroundColor: colors.surface,
      selectedColor: colors.accentSoft,
      side: BorderSide(
        color: isSelected ? colors.accent : colors.border,
        width: isSelected ? 1.4 : 1.0,
      ),
      avatar: isSelected
          ? null
          : PlaySpotSvgIcon(
              _resolveLuxurySvg(name),
              size: 20,
            ),
      showCheckmark: true,
      checkmarkColor: colors.accent,
      label: AppText(
        text: name,
        fontFamily: FontsManager.arabicFontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: isSelected ? colors.accent : colors.ink,
      ),
    );
  }
}
