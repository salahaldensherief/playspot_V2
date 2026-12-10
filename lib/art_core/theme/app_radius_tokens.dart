import 'package:flutter/material.dart';

/// Target border-radius tokens from `ui-handoff/02-tokens.md`.
///
/// Only these six radii belong to the approved target set.
abstract final class AppRadiusTokens {
  /// Badge, checkbox, radio — SHARED
  static const double badge = 4.0;

  /// Button, input, banner — SHARED
  static const double control = 12.0;

  /// Card, table, nav surface — SHARED
  static const double card = 16.0;

  /// Dialog, sheet, drawer — SHARED
  static const double dialog = 20.0;

  /// Mobile hero bottom / sheet-adjacent surface — MOBILE
  static const double heroBottom = 24.0;

  /// Chip, pill, search, avatar — SHARED
  static const double pill = 999.0;

  static const BorderRadius badgeBorderRadius = BorderRadius.all(
    Radius.circular(badge),
  );
  static const BorderRadius controlBorderRadius = BorderRadius.all(
    Radius.circular(control),
  );
  static const BorderRadius cardBorderRadius = BorderRadius.all(
    Radius.circular(card),
  );
  static const BorderRadius dialogBorderRadius = BorderRadius.all(
    Radius.circular(dialog),
  );
  static const BorderRadius heroBottomBorderRadius = BorderRadius.all(
    Radius.circular(heroBottom),
  );
  static const BorderRadius pillBorderRadius = BorderRadius.all(
    Radius.circular(pill),
  );
}
