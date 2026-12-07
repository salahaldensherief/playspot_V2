import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../theme/play_spot_theme.dart';

class FontsManager {
  /// Bundled Arabic family, also used as fallback for mixed Arabic venue text.
  static const String arabicFontFamily = 'Tajawal';

  /// Helper to check if current locale is Arabic.
  static bool isArabic(BuildContext context) {
    try {
      return context.locale.languageCode == 'ar';
    } on Object catch (_) {
      return false;
    }
  }

  /// Resolves the active font family from the ambient [ThemeData].
  static String? getFontFamily(BuildContext context) {
    return Theme.of(context).textTheme.bodyMedium?.fontFamily;
  }

  /// Calculates proportioned font size for Arabic vs Latin scripts.
  /// Arabic Tajawal requires a 1.12x size boost to match Latin visual height.
  static double getScaledFontSize(BuildContext context, double baseSize) {
    if (isArabic(context)) {
      return baseSize * 1.12;
    }
    return baseSize;
  }

  /// Calculates balanced line height for Arabic vs Latin scripts.
  static double getLineHeight(BuildContext context, {double? height}) {
    if (isArabic(context)) {
      // Tajawal has built-in padding; line height between 1.3 and 1.35 is optimal.
      return height != null ? (height > 2.0 ? 1.3 : height) : 1.35;
    }
    return height ?? 1.4;
  }

  /// Calculates balanced font weight for Arabic vs Latin scripts.
  static FontWeight getFontWeight(BuildContext context, FontWeight? weight) {
    final w = weight ?? FontWeight.w400;
    if (isArabic(context)) {
      // Upgrade regular (w400) to Medium (w500) for Arabic to match visual presence.
      if (w == FontWeight.w400) return FontWeight.w500;
      if (w == FontWeight.w300) return FontWeight.w400;
      return w;
    }
    return w;
  }

  /// Enforces zero letter spacing for Arabic cursive script.
  static double? getLetterSpacing(BuildContext context, double? spacing) {
    if (isArabic(context)) {
      return 0.0;
    }
    return spacing;
  }

  /// Builds a TextStyle inheriting the script's font family from [ThemeData]
  /// with Arabic size, line-height, weight, and letter-spacing adjustments.
  static TextStyle getStyle({
    required BuildContext context,
    double? fontSize,
    Color? color,
    FontWeight? fontWeight,
    double? height,
    String? fontFamily,
    double? letterSpacing,
    TextDecoration? textDecoration,
    List<Shadow>? shadows,
    TextStyle? baseStyle,
  }) {
    final rawSize = fontSize ?? baseStyle?.fontSize ?? 14.sp;
    final finalSize = getScaledFontSize(context, rawSize);
    final finalFamily =
        fontFamily ?? baseStyle?.fontFamily ?? getFontFamily(context);
    final fallbackFamilies = <String>{
      ...?baseStyle?.fontFamilyFallback,
      if (finalFamily != arabicFontFamily) arabicFontFamily,
    }.toList();
    final finalWeight = getFontWeight(
      context,
      fontWeight ?? baseStyle?.fontWeight,
    );
    final finalHeight = getLineHeight(
      context,
      height: height ?? baseStyle?.height,
    );
    final finalLetterSpacing = getLetterSpacing(
      context,
      letterSpacing ?? baseStyle?.letterSpacing,
    );

    final defaultColor =
        color ?? baseStyle?.color ?? PlaySpotColors.of(context).ink;

    if (baseStyle != null) {
      return baseStyle.copyWith(
        fontSize: finalSize,
        fontFamily: finalFamily,
        fontFamilyFallback: fallbackFamilies,
        fontWeight: finalWeight,
        color: defaultColor,
        height: finalHeight,
        letterSpacing: finalLetterSpacing,
        decoration: textDecoration ?? baseStyle.decoration,
        shadows: shadows ?? baseStyle.shadows,
      );
    }

    return TextStyle(
      fontSize: finalSize,
      color: defaultColor,
      fontWeight: finalWeight,
      height: finalHeight,
      fontFamily: finalFamily,
      fontFamilyFallback: fallbackFamilies,
      letterSpacing: finalLetterSpacing,
      decoration: textDecoration,
      decorationColor: defaultColor,
      shadows: shadows,
    );
  }
}
