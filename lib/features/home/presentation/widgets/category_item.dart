import 'package:flutter/material.dart';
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
    final colors = Theme.of(context).colorScheme;
    return FilterChip(
      selected: isSelected,
      onSelected: onTap == null ? null : (_) => onTap!(),
      avatar: isSelected
          ? null
          : Icon(icon, size: 18, color: colors.onSurfaceVariant),
      showCheckmark: true,
      checkmarkColor: colors.onSecondaryContainer,
      selectedColor: colors.secondaryContainer,
      label: AppText(
        text: name,
        fontFamily: FontsManager.arabicFontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: isSelected ? colors.onSecondaryContainer : colors.onSurface,
      ),
    );
  }
}
