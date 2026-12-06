import 'package:flutter/material.dart';

/// Semantic PlaySpot Mobile surfaces, ink, and accents.
///
/// Mirrors the Dashboard's `PlaySpotColors` Neo-Arcade Royal design tokens so
/// the Mobile App and Web Dashboard share one cohesive brand identity in Light
/// Mode while preserving Mobile's signature Dark gaming palette.
@immutable
class PlaySpotColors extends ThemeExtension<PlaySpotColors> {
  const PlaySpotColors({
    required this.canvas,
    required this.surface,
    required this.surfaceRaised,
    required this.surfaceSunken,
    required this.border,
    required this.borderStrong,
    required this.ink,
    required this.inkSecondary,
    required this.inkMuted,
    required this.accent,
    required this.accentSoft,
    required this.secondaryAccent,
    required this.secondaryAccentSoft,
    required this.coral,
    required this.coralSoft,
    required this.success,
    required this.warning,
    required this.danger,
    required this.onAccent,
  });

  final Color canvas;
  final Color surface;
  final Color surfaceRaised;
  final Color surfaceSunken;
  final Color border;
  final Color borderStrong;
  final Color ink;
  final Color inkSecondary;
  final Color inkMuted;
  final Color accent;
  final Color accentSoft;
  final Color secondaryAccent;
  final Color secondaryAccentSoft;
  final Color coral;
  final Color coralSoft;
  final Color success;
  final Color warning;
  final Color danger;
  final Color onAccent;

  static PlaySpotColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<PlaySpotColors>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  /// Midnight Obsidian Dark Mode — researched WCAG AA 4.5:1 Electric Indigo system.
  /// Deep indigo-tinted obsidian surfaces (#0D0E14 -> #151722 -> #1E2130) avoid
  /// pure-black halation; saturated Indigo (#6366F1) anchors filled CTAs with
  /// crisp white text while desaturated Indigo (#818CF8) handles icons/links.
  static const dark = PlaySpotColors(
    canvas: Color(0xFF07080D),
    surface: Color(0xFF11131D),
    surfaceRaised: Color(0xFF191C2B),
    surfaceSunken: Color(0xFF0B0C13),
    border: Color(0xFF212536),
    borderStrong: Color(0xFF31364E),
    ink: Color(0xFFF5F6FA),
    inkSecondary: Color(0xFFA3A8BD),
    inkMuted: Color(0xFF808799),
    accent: Color(0xFF6366F1),
    accentSoft: Color(0x266366F1),
    secondaryAccent: Color(0xFF818CF8),
    secondaryAccentSoft: Color(0x22818CF8),
    coral: Color(0xFFF43F5E),
    coralSoft: Color(0x26F43F5E),
    success: Color(0xFF10B981),
    warning: Color(0xFFF59E0B),
    danger: Color(0xFFEF4444),
    onAccent: Color(0xFFFFFFFF),
  );

  /// DualSense Slate-Mist Light Mode — PlaySpot P1 Electric Indigo system.
  /// Deeper cool slate-mist canvas (#E6E9F2) eliminates harsh bright glare so
  /// pure white cards (#FFFFFF) pop cleanly with Electric Indigo (#4F46E5).
  static const light = PlaySpotColors(
    canvas: Color(0xFFE6E9F2),
    surface: Color(0xFFFFFFFF),
    surfaceRaised: Color(0xFFFFFFFF),
    surfaceSunken: Color(0xFFDCE0EC),
    border: Color(0xFFD2D7E5),
    borderStrong: Color(0xFFBCC3D6),
    ink: Color(0xFF11121A),
    inkSecondary: Color(0xFF4D5166),
    inkMuted: Color(0xFF646982),
    accent: Color(0xFF4F46E5),
    accentSoft: Color(0xFFEEF2FF),
    secondaryAccent: Color(0xFF4338CA),
    secondaryAccentSoft: Color(0xFFE0E7FF),
    coral: Color(0xFFBE123C),
    coralSoft: Color(0xFFFFF1F2),
    success: Color(0xFF047857),
    warning: Color(0xFFAA4F09),
    danger: Color(0xFFCD2121),
    onAccent: Color(0xFFFFFFFF),
  );

  bool get isDark => canvas.computeLuminance() < 0.2;

  /// High-contrast accent color for text/icons (#818CF8 in dark mode; `#6366F1` stays on `accent` for fills).
  Color get accentText => isDark ? const Color(0xFF818CF8) : accent;

  /// Saturated coral fill token (`#F43F5E` stays for fills/gradients; light `coral` `#BE123C` handles text).
  Color get coralFill => const Color(0xFFF43F5E);

  /// Subtle inner surface for inputs, chips, and nested tiles inside cards
  /// (matches Design Board `--surface-subtle` in both Light and Dark modes).
  Color get surfaceSubtle => isDark ? surfaceRaised : const Color(0xFFF1F3F8);

  Color get info => accent;
  Color get purple => secondaryAccent;
  Color get cyan => isDark ? const Color(0xFF06B6D4) : const Color(0xFF0891B2);
  Color get gold => isDark ? const Color(0xFFF59E0B) : const Color(0xFFD97706);
  Color get goldSoft =>
      isDark ? const Color(0x26F59E0B) : const Color(0xFFFEF3C7);
  Color get onDarkSurface => const Color(0xFFF8FAFC);
  Color get onDarkMuted => const Color(0xFF94A3B8);

  Color get successSoft =>
      isDark ? success.withValues(alpha: 0.16) : const Color(0xFFECFDF5);
  Color get warningSoft =>
      isDark ? warning.withValues(alpha: 0.16) : const Color(0xFFFFFBEB);
  Color get dangerSoft =>
      isDark ? danger.withValues(alpha: 0.16) : const Color(0xFFFFF1F2);
  Color get infoSoft => isDark ? accent.withValues(alpha: 0.16) : accentSoft;
  Color get purpleSoft => secondaryAccentSoft;

  LinearGradient get metallicHeaderGradient => LinearGradient(
    begin: AlignmentDirectional.topStart,
    end: AlignmentDirectional.bottomEnd,
    colors: isDark
        ? const [Color(0xFF191C2B), Color(0xFF11131C)]
        : const [Color(0xFF181A29), Color(0xFF0D0E14)],
  );

  Color get shimmerBase =>
      isDark ? const Color(0xFF191B28) : const Color(0xFFE6E8F2);
  Color get shimmerHighlight =>
      isDark ? const Color(0xFF25283B) : const Color(0xFFF5F6FB);

  LinearGradient get primaryGradient => LinearGradient(
    begin: AlignmentDirectional.centerStart,
    end: AlignmentDirectional.centerEnd,
    colors: isDark
        ? const [Color(0xFF6366F1), Color(0xFF4F46E5)]
        : const [Color(0xFF4F46E5), Color(0xFF4338CA)],
  );

  LinearGradient get coralGradient => const LinearGradient(
    begin: AlignmentDirectional.centerStart,
    end: AlignmentDirectional.centerEnd,
    colors: [Color(0xFFF43F5E), Color(0xFFFB7185)],
  );

  LinearGradient get heroBannerGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: isDark
        ? const [Color(0xFF151722), Color(0xFF1E2134), Color(0xFF0D0E14)]
        : const [Color(0xFF312E81), Color(0xFF4F46E5), Color(0xFF4338CA)],
  );

  List<BoxShadow> get cardShadow => isDark
      ? const []
      : [
          BoxShadow(
            color: const Color(0xFF11121A).withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: const Color(0xFF11121A).withValues(alpha: 0.03),
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ];

  List<BoxShadow> get accentButtonShadow => isDark
      ? [
          BoxShadow(
            color: const Color(0xFF6366F1).withValues(alpha: 0.24),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ]
      : [
          BoxShadow(
            color: const Color(0xFF4F46E5).withValues(alpha: 0.18),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ];

  @override
  PlaySpotColors copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceRaised,
    Color? surfaceSunken,
    Color? border,
    Color? borderStrong,
    Color? ink,
    Color? inkSecondary,
    Color? inkMuted,
    Color? accent,
    Color? accentSoft,
    Color? secondaryAccent,
    Color? secondaryAccentSoft,
    Color? coral,
    Color? coralSoft,
    Color? success,
    Color? warning,
    Color? danger,
    Color? onAccent,
  }) {
    return PlaySpotColors(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      surfaceSunken: surfaceSunken ?? this.surfaceSunken,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      ink: ink ?? this.ink,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      inkMuted: inkMuted ?? this.inkMuted,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      secondaryAccent: secondaryAccent ?? this.secondaryAccent,
      secondaryAccentSoft: secondaryAccentSoft ?? this.secondaryAccentSoft,
      coral: coral ?? this.coral,
      coralSoft: coralSoft ?? this.coralSoft,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      onAccent: onAccent ?? this.onAccent,
    );
  }

  @override
  PlaySpotColors lerp(PlaySpotColors? other, double t) {
    if (other == null) return this;
    return PlaySpotColors(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceRaised: Color.lerp(surfaceRaised, other.surfaceRaised, t)!,
      surfaceSunken: Color.lerp(surfaceSunken, other.surfaceSunken, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkSecondary: Color.lerp(inkSecondary, other.inkSecondary, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      secondaryAccent: Color.lerp(secondaryAccent, other.secondaryAccent, t)!,
      secondaryAccentSoft: Color.lerp(
        secondaryAccentSoft,
        other.secondaryAccentSoft,
        t,
      )!,
      coral: Color.lerp(coral, other.coral, t)!,
      coralSoft: Color.lerp(coralSoft, other.coralSoft, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
    );
  }
}
