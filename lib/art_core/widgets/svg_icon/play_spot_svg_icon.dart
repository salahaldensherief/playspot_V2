import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../theme/play_spot_icons.dart';
import '../../theme/play_spot_theme.dart';

/// Unified bespoke PlaySpot vector icon renderer.
///
/// Renders the bundled 24x24 `currentColor` duotone SVGs ([PlaySpotIcons])
/// via [SvgTheme] so `stroke="currentColor"` and `fill-opacity="0.14"` adapt
/// crisply to Light & Dark Mode with semantic default colors.
class PlaySpotSvgIcon extends StatelessWidget {
  final String assetPath;
  final double size;
  final Color? color;
  final bool matchTextDirection;
  final String? semanticsLabel;

  const PlaySpotSvgIcon(
    this.assetPath, {
    super.key,
    this.size = 24,
    this.color,
    this.matchTextDirection = false,
    this.semanticsLabel,
  });

  bool get _isPlaySpotToken =>
      assetPath.startsWith('assets/icons/playspot/ps_');

  Color _defaultColor(PlaySpotColors colors) {
    switch (assetPath) {
      case PlaySpotIcons.trophy:
      case PlaySpotIcons.medalCrown:
      case PlaySpotIcons.vipCrown:
      case PlaySpotIcons.loyaltyPass:
        return colors.gold;
      case PlaySpotIcons.disputeFlag:
      case PlaySpotIcons.heartLounge:
        return colors.danger;
      case PlaySpotIcons.shieldVerified:
        return colors.success;
      default:
        return colors.isDark ? colors.secondaryAccent : colors.accent;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isPlaySpotToken) {
      final colors = PlaySpotColors.of(context);
      final effectiveTint = color ?? _defaultColor(colors);
      return SvgPicture.asset(
        assetPath,
        width: size,
        height: size,
        theme: SvgTheme(currentColor: effectiveTint),
        matchTextDirection: matchTextDirection,
        semanticsLabel: semanticsLabel,
      );
    }

    final tint = color;
    return SvgPicture.asset(
      assetPath,
      width: size,
      height: size,
      colorFilter: tint == null
          ? null
          : ColorFilter.mode(tint, BlendMode.srcIn),
      matchTextDirection: matchTextDirection,
      semanticsLabel: semanticsLabel,
    );
  }
}
