import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_color_tokens.dart';
import 'play_spot_theme.dart';

class AppTheme {
  static ThemeData get darkTheme => buildDark();

  static ThemeData get lightTheme => buildLight();

  static ThemeData buildDark({String? fontFamily}) =>
      _build(Brightness.dark, PlaySpotColors.dark, fontFamily: fontFamily);

  static ThemeData buildLight({String? fontFamily}) =>
      _build(Brightness.light, PlaySpotColors.light, fontFamily: fontFamily);

  static ThemeData _build(
    Brightness brightness,
    PlaySpotColors colors, {
    String? fontFamily,
  }) {
    final isDark = brightness == Brightness.dark;
    final colorTokens = isDark ? AppColorTokens.dark : AppColorTokens.light;
    final scheme = isDark
        ? ColorScheme.dark(
            primary: colors.accent,
            secondary: colors.secondaryAccent,
            tertiary: colors.coral,
            surface: colors.surface,
            error: colors.danger,
            onPrimary: colors.onAccent,
            onSecondary: Colors.white,
            onSurface: colors.ink,
            onSurfaceVariant: colors.inkSecondary,
            outline: colors.borderStrong,
            outlineVariant: colors.border,
          )
        : ColorScheme.light(
            primary: colors.accent,
            secondary: colors.secondaryAccent,
            tertiary: colors.coral,
            surface: colors.surface,
            error: colors.danger,
            onPrimary: colors.onAccent,
            onSecondary: Colors.white,
            onSurface: colors.ink,
            onSurfaceVariant: colors.inkSecondary,
            outline: colors.borderStrong,
            outlineVariant: colors.border,
          );

    final base = ThemeData(
      useMaterial3: false,
      brightness: brightness,
      primaryColor: colors.accent,
      scaffoldBackgroundColor: colors.canvas,
      cardColor: colors.surface,
      dividerColor: colors.border,
      fontFamily: fontFamily,
      colorScheme: scheme,
    );

    return base.copyWith(
      extensions: [colors, colorTokens],
      textTheme: base.textTheme.apply(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamily == 'Tajawal' ? null : const ['Tajawal'],
        bodyColor: colors.ink,
        displayColor: colors.ink,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.canvas,
        foregroundColor: colors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: colors.ink),
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: colors.ink,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        systemOverlayStyle: isDark
            ? const SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness: Brightness.light,
                statusBarBrightness: Brightness.dark,
              )
            : const SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness: Brightness.dark,
                statusBarBrightness: Brightness.light,
              ),
      ),
      cardTheme: CardThemeData(
        color: colors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colors.border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: colors.border),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        modalBackgroundColor: colors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dividerTheme: DividerThemeData(color: colors.border, thickness: 1),
      iconTheme: IconThemeData(color: colors.inkSecondary),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? colors.surface : colors.surfaceSunken,
        hintStyle: TextStyle(color: colors.inkMuted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.danger),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: colors.surface,
        selectedColor: colors.accent,
        labelStyle: TextStyle(
          color: colors.inkSecondary,
          fontFamily: fontFamily,
        ),
        secondaryLabelStyle: TextStyle(
          color: colors.onAccent,
          fontFamily: fontFamily,
        ),
        side: BorderSide(color: colors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: colors.surface,
        selectedItemColor: colors.accentText,
        unselectedItemColor: colors.inkMuted,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
    );
  }
}
