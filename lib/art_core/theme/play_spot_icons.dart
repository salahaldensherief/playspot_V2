/// Bespoke PlaySpot duotone/line SVG icon registry.
///
/// Every SVG uses `currentColor` on a 24x24 viewBox with 1.8px rounded strokes
/// and subtle duotone fill accents, so icons tint cleanly in Light & Dark Mode.
class PlaySpotIcons {
  PlaySpotIcons._();

  static const String _base = 'assets/icons/playspot';

  // Tournaments & Esports
  static const String trophy = '$_base/ps_trophy.svg';
  static const String bracket = '$_base/ps_bracket.svg';
  static const String vsBolt = '$_base/ps_vs_bolt.svg';
  static const String medalCrown = '$_base/ps_medal_crown.svg';
  static const String scoreProof = '$_base/ps_score_proof.svg';
  static const String disputeFlag = '$_base/ps_dispute_flag.svg';

  // Rooms, Tables & Gaming Archetypes
  static const String gamepad = '$_base/ps_gamepad.svg';
  static const String vipCrown = '$_base/ps_vip_crown.svg';
  static const String billiards = '$_base/ps_billiards.svg';
  static const String pingPong = '$_base/ps_ping_pong.svg';
  static const String pcRig = '$_base/ps_pc_rig.svg';
  static const String cards = '$_base/ps_cards.svg';

  // Booking, Session & Payments
  static const String bookingCal = '$_base/ps_booking_cal.svg';
  static const String liveTimer = '$_base/ps_live_timer.svg';
  static const String qrTicket = '$_base/ps_qr_ticket.svg';
  static const String voucherStub = '$_base/ps_voucher_stub.svg';
  static const String walletPay = '$_base/ps_wallet_pay.svg';
  static const String canteenCup = '$_base/ps_canteen_cup.svg';

  // Navigation, Loyalty & Account
  static const String loungePin = '$_base/ps_lounge_pin.svg';
  static const String loyaltyPass = '$_base/ps_loyalty_pass.svg';
  static const String referralGift = '$_base/ps_referral_gift.svg';
  static const String bellDot = '$_base/ps_bell_dot.svg';
  static const String heartLounge = '$_base/ps_heart_lounge.svg';
  static const String shieldVerified = '$_base/ps_shield_verified.svg';
}
