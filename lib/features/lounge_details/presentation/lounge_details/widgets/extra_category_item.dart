import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import '../../../../../art_core/theme/play_spot_theme.dart';
import '../../../../../art_core/widgets/text/app_text.dart';
import 'package:playspot/features/lounge_details/data/models/extra_model.dart';
import 'extra_row.dart';

class ExtraCategoryItem extends StatefulWidget {
  final String category;
  final List<ExtraModel> items;

  const ExtraCategoryItem({
    super.key,
    required this.category,
    required this.items,
  });

  @override
  State<ExtraCategoryItem> createState() => _ExtraCategoryItemState();
}

class _ExtraCategoryItemState extends State<ExtraCategoryItem> {
  bool isExpanded = false;

  String get translatedCategory {
    switch (widget.category.toLowerCase()) {
      case "drinks":
        return AppStrings.drinks.tr();
      case "food":
        return AppStrings.food.tr();
      case "snacks":
        return AppStrings.snacks.tr();
      default:
        return widget.category.tr();
    }
  }

  IconData get categoryIcon {
    switch (widget.category.toLowerCase()) {
      case "drinks":
        return Icons.local_drink;
      case "food":
        return Icons.fastfood;
      case "snacks":
        return Icons.cookie_outlined;
      case "desserts":
        return Icons.icecream_outlined;
      default:
        return Icons.category_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18.r),
          border: Border.all(
            color: isExpanded ? colors.accent : colors.border,
            width: isExpanded ? 1.5 : 1,
          ),
          boxShadow: colors.cardShadow,
        ),
        child: Material(
          color: colors.surface,
          borderRadius: BorderRadius.circular(18.r),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                onTap: () => setState(() => isExpanded = !isExpanded),
                leading: Icon(categoryIcon, color: colors.accent),
                title: AppText(
                  text: translatedCategory,
                  fontSize: 16.sp,
                  fontWeight: FontWeight.bold,
                  color: colors.ink,
                ),
                trailing: AnimatedRotation(
                  duration: const Duration(milliseconds: 300),
                  turns: isExpanded ? 0.5 : 0,
                  child: Icon(
                    Icons.keyboard_arrow_down,
                    color: colors.inkSecondary,
                  ),
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
                child: isExpanded
                    ? Padding(
                        padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
                        child: Column(
                          children: widget.items
                              .map((extra) => ExtraRow(extra: extra))
                              .toList(),
                        ),
                      )
                    : const SizedBox(width: double.infinity, height: 0),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
