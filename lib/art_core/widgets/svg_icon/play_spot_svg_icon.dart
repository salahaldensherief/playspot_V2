import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Reusable widget for rendering PlaySpot's bespoke luxury SVG emblem pack.
///
/// Preserves multi-layer SVG gradients and metallic highlights by default when
/// [color] is omitted; pass [color] only when you want a monochrome tint.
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
