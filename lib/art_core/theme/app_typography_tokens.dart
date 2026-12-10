import 'package:flutter/material.dart';

/// Target typography scale tokens from `ui-handoff/02-tokens.md`.
///
/// Tajawal is the UI font family; Orbitron is reserved for the wordmark only.
/// Arabic line heights add 2 px and use 0 letter spacing.
abstract final class AppTypographyTokens {
  static const String uiFontFamily = 'Tajawal';
  static const String wordmarkFontFamily = 'Orbitron';

  static const double arabicLineHeightDelta = 2.0;
  static const double arabicLetterSpacing = 0.0;

  // ─── Display (28 / 36 / 700 — SHARED) ────────────────────────────────────
  static const double displaySize = 28.0;
  static const double displayLineHeight = 36.0;
  static const FontWeight displayWeight = FontWeight.w700;

  // ─── Heading (20 / 28 / 700 — SHARED) ────────────────────────────────────
  static const double headingSize = 20.0;
  static const double headingLineHeight = 28.0;
  static const FontWeight headingWeight = FontWeight.w700;

  // ─── Title / Card (16 / 22 / 600 — SHARED) ───────────────────────────────
  static const double titleSize = 16.0;
  static const double titleLineHeight = 22.0;
  static const FontWeight titleWeight = FontWeight.w600;

  // ─── Subtitle (15 / 20 / 600 — DASHBOARD) ────────────────────────────────
  static const double subtitleSize = 15.0;
  static const double subtitleLineHeight = 20.0;
  static const FontWeight subtitleWeight = FontWeight.w600;

  // ─── Body (14 / 20 / 400 — SHARED) ───────────────────────────────────────
  static const double bodySize = 14.0;
  static const double bodyLineHeight = 20.0;
  static const FontWeight bodyWeight = FontWeight.w400;

  // ─── Body Strong (14 / 20 / 600 — SHARED) ────────────────────────────────
  static const double bodyStrongSize = 14.0;
  static const double bodyStrongLineHeight = 20.0;
  static const FontWeight bodyStrongWeight = FontWeight.w600;

  // ─── Price (18 / 24 / 700 — SHARED) ──────────────────────────────────────
  static const double priceSize = 18.0;
  static const double priceLineHeight = 24.0;
  static const FontWeight priceWeight = FontWeight.w700;

  // ─── Label (13 / 16 / 600 — SHARED) ──────────────────────────────────────
  static const double labelSize = 13.0;
  static const double labelLineHeight = 16.0;
  static const FontWeight labelWeight = FontWeight.w600;

  // ─── Caption (12 / 18 / 400 — SHARED) ────────────────────────────────────
  static const double captionSize = 12.0;
  static const double captionLineHeight = 18.0;
  static const FontWeight captionWeight = FontWeight.w400;

  // ─── Overline (11 / 14 / 600 — SHARED) ───────────────────────────────────
  static const double overlineSize = 11.0;
  static const double overlineLineHeight = 14.0;
  static const FontWeight overlineWeight = FontWeight.w600;

  // ─── Timer / Points Display (28 / 36 / 700 — MOBILE) ─────────────────────
  static const double timerDisplaySize = 28.0;
  static const double timerDisplayLineHeight = 36.0;
  static const FontWeight timerDisplayWeight = FontWeight.w700;

  // ─── Wordmark (Orbitron 30; large 34 — SHARED) ───────────────────────────
  static const double wordmarkSize = 30.0;
  static const double wordmarkLargeSize = 34.0;
  static const FontWeight wordmarkWeight = FontWeight.w700;

  /// Converts a pixel line height into Flutter's [TextStyle.height] multiplier,
  /// applying the +2 px Arabic line-height rule when [isArabic] is true.
  static double lineHeightMultiplier(
    double fontSize,
    double lineHeightPx, {
    bool isArabic = false,
  }) {
    final effectivePx = isArabic
        ? lineHeightPx + arabicLineHeightDelta
        : lineHeightPx;
    return effectivePx / fontSize;
  }

  static TextStyle display({bool isArabic = false, Color? color}) =>
      _uiStyle(displaySize, displayLineHeight, displayWeight, isArabic, color);

  static TextStyle heading({bool isArabic = false, Color? color}) =>
      _uiStyle(headingSize, headingLineHeight, headingWeight, isArabic, color);

  static TextStyle title({bool isArabic = false, Color? color}) =>
      _uiStyle(titleSize, titleLineHeight, titleWeight, isArabic, color);

  /// Scope: DASHBOARD
  static TextStyle subtitle({bool isArabic = false, Color? color}) => _uiStyle(
    subtitleSize,
    subtitleLineHeight,
    subtitleWeight,
    isArabic,
    color,
  );

  static TextStyle body({bool isArabic = false, Color? color}) =>
      _uiStyle(bodySize, bodyLineHeight, bodyWeight, isArabic, color);

  static TextStyle bodyStrong({bool isArabic = false, Color? color}) =>
      _uiStyle(
        bodyStrongSize,
        bodyStrongLineHeight,
        bodyStrongWeight,
        isArabic,
        color,
      );

  static TextStyle price({bool isArabic = false, Color? color}) =>
      _uiStyle(priceSize, priceLineHeight, priceWeight, isArabic, color);

  static TextStyle label({bool isArabic = false, Color? color}) =>
      _uiStyle(labelSize, labelLineHeight, labelWeight, isArabic, color);

  static TextStyle caption({bool isArabic = false, Color? color}) =>
      _uiStyle(captionSize, captionLineHeight, captionWeight, isArabic, color);

  static TextStyle overline({bool isArabic = false, Color? color}) => _uiStyle(
    overlineSize,
    overlineLineHeight,
    overlineWeight,
    isArabic,
    color,
  );

  /// Scope: MOBILE
  static TextStyle timerDisplay({bool isArabic = false, Color? color}) =>
      _uiStyle(
        timerDisplaySize,
        timerDisplayLineHeight,
        timerDisplayWeight,
        isArabic,
        color,
      );

  static TextStyle wordmark({Color? color}) => TextStyle(
    fontFamily: wordmarkFontFamily,
    fontSize: wordmarkSize,
    fontWeight: wordmarkWeight,
    color: color,
  );

  static TextStyle wordmarkLarge({Color? color}) => TextStyle(
    fontFamily: wordmarkFontFamily,
    fontSize: wordmarkLargeSize,
    fontWeight: wordmarkWeight,
    color: color,
  );

  static TextStyle _uiStyle(
    double fontSize,
    double lineHeightPx,
    FontWeight fontWeight,
    bool isArabic,
    Color? color,
  ) {
    return TextStyle(
      fontFamily: uiFontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: lineHeightMultiplier(fontSize, lineHeightPx, isArabic: isArabic),
      letterSpacing: isArabic ? arabicLetterSpacing : null,
      color: color,
    );
  }
}
