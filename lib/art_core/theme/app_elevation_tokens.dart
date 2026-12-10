import 'package:flutter/material.dart';
import 'app_color_tokens.dart';

/// Target elevation and shadow tokens from `ui-handoff/02-tokens.md`.
///
/// There is no card shadow language in the approved design.
abstract final class AppElevationTokens {
  /// Scope: SHARED (`none` in light and dark)
  static const List<BoxShadow> shadowCard = [];

  /// Scope: MOBILE (`none` in light and dark)
  static const List<BoxShadow> shadowNav = [];

  /// Scope: MOBILE — Light (`0 -8px 24px rgba(17,24,39,.06)`)
  static const List<BoxShadow> shadowBarLight = [
    BoxShadow(
      color: Color(0x0F111827),
      blurRadius: 24.0,
      offset: Offset(0.0, -8.0),
    ),
  ];

  /// Scope: MOBILE — Dark (`none`)
  static const List<BoxShadow> shadowBarDark = [];

  /// Scope: SHARED — Light (`0 24px 64px rgba(17,24,39,.22)`)
  static const List<BoxShadow> shadowDialogLight = [
    BoxShadow(
      color: Color(0x38111827),
      blurRadius: 64.0,
      offset: Offset(0.0, 24.0),
    ),
  ];

  /// Scope: SHARED — Dark (`0 24px 64px rgba(0,0,0,.55)`)
  static const List<BoxShadow> shadowDialogDark = [
    BoxShadow(
      color: Color(0x8C000000),
      blurRadius: 64.0,
      offset: Offset(0.0, 24.0),
    ),
  ];

  /// Scope: DASHBOARD (`0 0 0 2px surface, 0 0 0 4px accent`)
  static const double focusRingInnerSpread = 2.0;

  /// Scope: DASHBOARD (`0 0 0 2px surface, 0 0 0 4px accent`)
  static const double focusRingOuterSpread = 4.0;

  static List<BoxShadow> shadowBar(Brightness brightness) =>
      brightness == Brightness.dark ? shadowBarDark : shadowBarLight;

  static List<BoxShadow> shadowDialog(Brightness brightness) =>
      brightness == Brightness.dark ? shadowDialogDark : shadowDialogLight;

  /// Builds the dashboard keyboard focus ring using [colors] (`surface` + `accent`).
  static List<BoxShadow> focusRing(AppColorTokens colors) => [
    BoxShadow(color: colors.surface, spreadRadius: focusRingInnerSpread),
    BoxShadow(color: colors.accent, spreadRadius: focusRingOuterSpread),
  ];
}
