import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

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
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        hoverColor: Colors.transparent,
        splashColor: colors.accent.withValues(alpha: 0.08),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: EdgeInsetsDirectional.symmetric(
            horizontal: 13.w,
            vertical: 8.h,
          ),
          decoration: BoxDecoration(
            color: isSelected ? colors.accent : colors.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: isSelected ? colors.accent : colors.border,
              width: 1,
            ),
            boxShadow: isSelected
                ? colors.accentButtonShadow
                : colors.cardShadow,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PlaySpotSvgIcon(
                _resolveLuxurySvg(name),
                size: 18.sp,
              ),
              SizedBox(width: 7.w),
              AppText(
                text: name,
                fontFamily: FontsManager.arabicFontFamily,
                fontSize: 12.5.sp,
                fontWeight: FontWeight.w700,
                color: isSelected ? colors.onAccent : colors.ink,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
