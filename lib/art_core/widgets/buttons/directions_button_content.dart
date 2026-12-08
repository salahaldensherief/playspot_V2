import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'app_button.dart';
import 'directions_button.dart';
import 'res/button_behavior.dart';
import 'res/button_content.dart';
import 'res/button_style_config.dart';

class DirectionsButtonContent extends StatelessWidget {
  final DirectionsButton button;
  final bool launching;
  final VoidCallback onTap;
  const DirectionsButtonContent({
    super.key,
    required this.button,
    required this.launching,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final fg = button.isPrimary
        ? colors.onAccent
        : (colors.isDark ? colors.secondaryAccent : colors.accent);
    return AppButton(
      content: ButtonContent(
        label: AppStrings.getDirections.tr(),
        icon: Icon(Icons.directions, size: 17, color: fg),
      ),
      behavior: ButtonBehavior.tap(onTap: onTap, isLoading: launching),
      buttonConfig: _config(context, colors, fg),
    );
  }

  ButtonConfig _config(BuildContext context, PlaySpotColors colors, Color fg) =>
      ButtonConfig(
        height:
            (button.height ?? 46).clamp(44.0, double.infinity) *
            MediaQuery.textScalerOf(context).scale(1),
        width: button.isFullWidth ? double.infinity : button.width,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        backgroundColor: button.isPrimary ? colors.accent : colors.accentSoft,
        borderColor: button.isPrimary
            ? null
            : colors.accent.withValues(alpha: 0.35),
        isOutlined: !button.isPrimary,
        borderRadius: 999,
        textStyle: TextStyle(
          color: fg,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      );
}
