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

  /// Preserves the signature PlaySpot Dark gaming aesthetic.
  static const dark = PlaySpotColors(
    canvas: Color(0xFF0A0A0F),
    surface: Color(0xFF1A1A24),
    surfaceRaised: Color(0xFF222232),
    surfaceSunken: Color(0xFF14141D),
    border: Color(0x1AFFFFFF),
    borderStrong: Color(0x33FFFFFF),
    ink: Color(0xFFFFFFFF),
    inkSecondary: Color(0xFF9CA3AF),
    inkMuted: Color(0xFF6B7280),
    accent: Color(0xFF00D9FF),
    accentSoft: Color(0x1A00D4FF),
    secondaryAccent: Color(0xFFA855F7),
    secondaryAccentSoft: Color(0x1AA855F7),
    coral: Color(0xFFF43F5E),
    coralSoft: Color(0x26F43F5E),
    success: Color(0xFF22C55E),
    warning: Color(0xFFFBBF24),
    danger: Color(0xFFEF4444),
    onAccent: Color(0xFF0A0A0F),
  );

  /// Neo-Arcade Royal Light Mode — unified with PlaySpot Dashboard.
  /// Soft pearl-indigo canvas, pure white elevated cards, Electric Indigo +
  /// Vivid Violet brand accents, and Vibrant Coral for high-energy booking pops.
  static const light = PlaySpotColors(
    canvas: Color(0xFFF4F6FC),
    surface: Color(0xFFFFFFFF),
    surfaceRaised: Color(0xFFFFFFFF),
    surfaceSunken: Color(0xFFEEF2F9),
    border: Color(0xFFE2E8F4),
    borderStrong: Color(0xFFC7D2E5),
    ink: Color(0xFF0F172A),
    inkSecondary: Color(0xFF475569),
    inkMuted: Color(0xFF64748B),
    accent: Color(0xFF4F46E5),
    accentSoft: Color(0xFFEEF2FF),
    secondaryAccent: Color(0xFF7C3AED),
    secondaryAccentSoft: Color(0xFFF5F3FF),
    coral: Color(0xFFF43F5E),
    coralSoft: Color(0xFFFFF1F2),
    success: Color(0xFF047857),
    warning: Color(0xFFB45309),
    danger: Color(0xFFBE123C),
    onAccent: Color(0xFFFFFFFF),
  );

  bool get isDark => canvas.computeLuminance() < 0.2;

  Color get info => accent;
  Color get purple => secondaryAccent;
  Color get cyan => isDark ? const Color(0xFF06B6D4) : const Color(0xFF0891B2);
  Color get gold => isDark ? const Color(0xFFFFD700) : const Color(0xFFD97706);

  Color get successSoft =>
      isDark ? success.withValues(alpha: 0.16) : const Color(0xFFECFDF5);
  Color get warningSoft =>
      isDark ? warning.withValues(alpha: 0.16) : const Color(0xFFFFFBEB);
  Color get dangerSoft =>
      isDark ? danger.withValues(alpha: 0.16) : const Color(0xFFFFF1F2);
  Color get infoSoft =>
      isDark ? accent.withValues(alpha: 0.16) : accentSoft;
  Color get purpleSoft => secondaryAccentSoft;

  Color get shimmerBase =>
      isDark ? const Color(0xFF1A1A24) : const Color(0xFFE6ECF7);
  Color get shimmerHighlight =>
      isDark ? const Color(0xFF252536) : const Color(0xFFF6F8FD);

  LinearGradient get primaryGradient => LinearGradient(
    begin: AlignmentDirectional.centerStart,
    end: AlignmentDirectional.centerEnd,
    colors: isDark
        ? const [Color(0xFF00D9FF), Color(0xFFA855F7)]
        : const [Color(0xFF4F46E5), Color(0xFF7C3AED)],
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
        ? const [Color(0xFF2A0845), Color(0xFF1B003A), Color(0xFF003853)]
        : const [Color(0xFF4338CA), Color(0xFF6D28D9), Color(0xFF4F46E5)],
  );

  List<BoxShadow> get cardShadow => isDark
      ? const []
      : [
          BoxShadow(
            color: const Color(0xFF4F46E5).withValues(alpha: 0.07),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ];

  List<BoxShadow> get accentButtonShadow => isDark
      ? [
          BoxShadow(
            color: accent.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ]
      : [
          BoxShadow(
            color: const Color(0xFF4F46E5).withValues(alpha: 0.28),
            blurRadius: 16,
            offset: const Offset(0, 6),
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
