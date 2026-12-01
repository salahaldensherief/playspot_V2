import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../theme/play_spot_theme.dart';

/// Reusable widget for rendering PlaySpot's custom SVG icon pack.
///
/// Automatically resolves Light/Dark ink color from `PlaySpotColors.of(context)`
/// when [color] is omitted and supports RTL mirroring via [matchTextDirection].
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

  @override
  Widget build(BuildContext context) {
    final tint = color ?? PlaySpotColors.of(context).ink;
    return SvgPicture.asset(
      assetPath,
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(tint, BlendMode.srcIn),
      matchTextDirection: matchTextDirection,
      semanticsLabel: semanticsLabel,
    );
  }
}
