import 'app_radius_tokens.dart';

/// Platform component dimension tokens from `ui-handoff/02-tokens.md`.
///
/// Shared primitives carry a single canonical value. Split mobile/dashboard
/// dimensions are named explicitly per platform without silent normalization.
abstract final class AppComponentTokens {
  // ─── Shared Primitives (SHARED) ──────────────────────────────────────────
  static const double buttonHeight = 48.0;
  static const double buttonRadius = AppRadiusTokens.control;

  static const double fieldHeight = 56.0;
  static const double fieldRadius = AppRadiusTokens.control;

  static const double searchHeight = 44.0;
  static const double navItemHeight = 44.0;

  // ─── Mobile Platform Tokens (MOBILE / split) ─────────────────────────────
  static const double mobileStatusChipHeight = 24.0;
  static const double mobileDialogWidth = 320.0;
  static const double mobileAppBarHeight = 56.0;
  static const double mobileBottomSheetMaxHeightFactor = 0.90;
  static const double mobileBottomSheetTopRadius = AppRadiusTokens.dialog;
  static const double mobileBottomNavHeight = 64.0;
  static const double mobileToastBottomOffset = 112.0;

  static const double mobileAvatarXs = 32.0;
  static const double mobileAvatarSm = 36.0;
  static const double mobileAvatarMd = 44.0;
  static const double mobileAvatarLg = 58.0;
  static const double mobileAvatarXl = 62.0;
  static const List<double> mobileAvatarSizes = [
    mobileAvatarXs,
    mobileAvatarSm,
    mobileAvatarMd,
    mobileAvatarLg,
    mobileAvatarXl,
  ];

  static const double mobileBadgeSize = 24.0;

  // ─── Dashboard Platform Tokens (DASHBOARD / split) ───────────────────────
  static const double dashboardStatusChipHeight = 28.0;
  static const double dashboardDialogWidthStandard = 390.0;
  static const double dashboardDialogWidthMoney = 470.0;
  static const double dashboardTopBarHeight = 64.0;
  static const double dashboardDrawerWidthStandard = 480.0;
  static const double dashboardDrawerWidthWide = 640.0;
  static const double dashboardSideNavExpandedWidth = 260.0;
  static const double dashboardSideNavCollapsedWidth = 80.0;
  static const double dashboardToolbarControlHeight = 40.0;

  static const double dashboardTableRowHeight = 56.0;
  static const double dashboardTableDenseRowHeight = 44.0;
  static const double dashboardTableHeaderHeight = 44.0;
  static const double dashboardTableFooterHeight = 52.0;

  static const double dashboardToastMaxWidth = 520.0;
  static const double dashboardToastBottomOffset = 24.0;
  static const int dashboardToastMaxStack = 3;

  static const double dashboardToolbarHeight = 64.0;
  static const double dashboardPagerHeight = 52.0;
  static const double dashboardDrawerHeaderHeight = 64.0;
  static const double dashboardDrawerFooterHeight = 72.0;

  static const double dashboardAvatarXs = 28.0;
  static const double dashboardAvatarSm = 32.0;
  static const double dashboardAvatarMd = 40.0;
  static const double dashboardAvatarLg = 48.0;
  static const List<double> dashboardAvatarSizes = [
    dashboardAvatarXs,
    dashboardAvatarSm,
    dashboardAvatarMd,
    dashboardAvatarLg,
  ];

  static const double dashboardBadgeSize = 20.0;
}
