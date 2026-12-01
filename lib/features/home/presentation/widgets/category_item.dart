import 'package:flutter/material.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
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

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return FilterChip(
      selected: isSelected,
      onSelected: onTap == null ? null : (_) => onTap!(),
      backgroundColor: colors.surface,
      selectedColor: colors.accentSoft,
      side: BorderSide(
        color: isSelected ? colors.accent : colors.border,
        width: isSelected ? 1.4 : 1.0,
      ),
      avatar: isSelected
          ? null
          : Icon(icon, size: 18, color: colors.accent),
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
