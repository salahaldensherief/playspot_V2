import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../theme/play_spot_icons.dart';
import '../../theme/play_spot_theme.dart';

/// Unified crisp vector icon renderer for PlaySpot.
///
/// Maps PlaySpot semantic icon tokens ([PlaySpotIcons]) to razor-sharp
/// native rounded vector icons that adapt cleanly to Light & Dark Mode.
/// Falls back to [SvgPicture.asset] for non-token custom SVG assets.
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

  static const Map<String, IconData> _iconMap = {
    PlaySpotIcons.trophy: Icons.emoji_events_rounded,
    PlaySpotIcons.bracket: Icons.account_tree_rounded,
    PlaySpotIcons.vsBolt: Icons.bolt_rounded,
    PlaySpotIcons.medalCrown: Icons.military_tech_rounded,
    PlaySpotIcons.scoreProof: Icons.add_a_photo_rounded,
    PlaySpotIcons.disputeFlag: Icons.flag_rounded,
    PlaySpotIcons.gamepad: Icons.sports_esports_rounded,
    PlaySpotIcons.vipCrown: Icons.workspace_premium_rounded,
    PlaySpotIcons.billiards: Icons.sports_baseball_rounded,
    PlaySpotIcons.pingPong: Icons.sports_tennis_rounded,
    PlaySpotIcons.pcRig: Icons.desktop_windows_rounded,
    PlaySpotIcons.cards: Icons.style_rounded,
    PlaySpotIcons.bookingCal: Icons.calendar_month_rounded,
    PlaySpotIcons.liveTimer: Icons.timer_rounded,
    PlaySpotIcons.qrTicket: Icons.qr_code_2_rounded,
    PlaySpotIcons.voucherStub: Icons.confirmation_number_rounded,
    PlaySpotIcons.walletPay: Icons.account_balance_wallet_rounded,
    PlaySpotIcons.canteenCup: Icons.local_cafe_rounded,
    PlaySpotIcons.loungePin: Icons.location_on_rounded,
    PlaySpotIcons.loyaltyPass: Icons.stars_rounded,
    PlaySpotIcons.referralGift: Icons.card_giftcard_rounded,
    PlaySpotIcons.bellDot: Icons.notifications_rounded,
    PlaySpotIcons.heartLounge: Icons.favorite_rounded,
    PlaySpotIcons.shieldVerified: Icons.verified_user_rounded,
  };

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
        return colors.accent;
    }
  }

  @override
  Widget build(BuildContext context) {
    final mapped = _iconMap[assetPath];
    if (mapped != null) {
      final colors = PlaySpotColors.of(context);
      return Icon(
        mapped,
        size: size,
        color: color ?? _defaultColor(colors),
        semanticLabel: semanticsLabel,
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
