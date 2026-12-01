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

  /// Obsidian Modern Dark Mode — aligned with PlaySpot Figma Design System.
  static const dark = PlaySpotColors(
    canvas: Color(0xFF0B0F17),
    surface: Color(0xFF121826),
    surfaceRaised: Color(0xFF1B2335),
    surfaceSunken: Color(0xFF0F1522),
    border: Color(0xFF242F45),
    borderStrong: Color(0xFF33415C),
    ink: Color(0xFFF8FAFC),
    inkSecondary: Color(0xFF94A3B8),
    inkMuted: Color(0xFF64748B),
    accent: Color(0xFF3B82F6),
    accentSoft: Color(0xFF172554),
    secondaryAccent: Color(0xFF60A5FA),
    secondaryAccentSoft: Color(0x1F3B82F6),
    coral: Color(0xFFF43F5E),
    coralSoft: Color(0x26F43F5E),
    success: Color(0xFF10B981),
    warning: Color(0xFFF59E0B),
    danger: Color(0xFFEF4444),
    onAccent: Color(0xFFFFFFFF),
  );

  /// Minimal Modern Light Mode — aligned with PlaySpot Figma Design System.
  /// Crisp neutral canvas (#F8F9FB), pure white surfaces, deep charcoal ink,
  /// and one disciplined Royal Cobalt brand accent (#2563EB).
  static const light = PlaySpotColors(
    canvas: Color(0xFFF8F9FB),
    surface: Color(0xFFFFFFFF),
    surfaceRaised: Color(0xFFFFFFFF),
    surfaceSunken: Color(0xFFF1F3F6),
    border: Color(0xFFE5E7EB),
    borderStrong: Color(0xFFD1D5DB),
    ink: Color(0xFF111827),
    inkSecondary: Color(0xFF4B5563),
    inkMuted: Color(0xFF6B7280),
    accent: Color(0xFF2563EB),
    accentSoft: Color(0xFFEFF6FF),
    secondaryAccent: Color(0xFF1D4ED8),
    secondaryAccentSoft: Color(0xFFDBEAFE),
    coral: Color(0xFFF43F5E),
    coralSoft: Color(0xFFFFF1F2),
    success: Color(0xFF047857),
    warning: Color(0xFFB45309),
    danger: Color(0xFFDC2626),
    onAccent: Color(0xFFFFFFFF),
  );

  bool get isDark => canvas.computeLuminance() < 0.2;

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
  Color get infoSoft =>
      isDark ? accent.withValues(alpha: 0.16) : accentSoft;
  Color get purpleSoft => secondaryAccentSoft;

  LinearGradient get metallicHeaderGradient => LinearGradient(
    begin: AlignmentDirectional.topStart,
    end: AlignmentDirectional.bottomEnd,
    colors: isDark
        ? const [Color(0xFF172033), Color(0xFF121826)]
        : const [Color(0xFF1E293B), Color(0xFF0F172A)],
  );

  Color get shimmerBase =>
      isDark ? const Color(0xFF1A1A24) : const Color(0xFFE6ECF7);
  Color get shimmerHighlight =>
      isDark ? const Color(0xFF252536) : const Color(0xFFF6F8FD);

  LinearGradient get primaryGradient => LinearGradient(
    begin: AlignmentDirectional.centerStart,
    end: AlignmentDirectional.centerEnd,
    colors: isDark
        ? const [Color(0xFF3B82F6), Color(0xFF2563EB)]
        : const [Color(0xFF2563EB), Color(0xFF1D4ED8)],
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
        ? const [Color(0xFF121826), Color(0xFF1B2335), Color(0xFF0F172A)]
        : const [Color(0xFF1E3A8A), Color(0xFF2563EB), Color(0xFF1D4ED8)],
  );

  List<BoxShadow> get cardShadow => isDark
      ? const []
      : [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.03),
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ];

  List<BoxShadow> get accentButtonShadow => isDark
      ? [
          BoxShadow(
            color: accent.withValues(alpha: 0.28),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ]
      : [
          BoxShadow(
            color: const Color(0xFF2563EB).withValues(alpha: 0.22),
            blurRadius: 14,
            offset: const Offset(0, 5),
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
