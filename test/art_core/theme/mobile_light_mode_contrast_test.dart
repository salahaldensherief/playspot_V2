import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playspot/art_core/theme/app_theme.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';

double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('PlaySpot Mobile Light Mode Neo-Arcade Royal contrast', () {
    test(
      'primary ink and semantic tokens pass WCAG AA on canvas and surface',
      () {
        const c = PlaySpotColors.light;

        expect(_contrastRatio(c.ink, c.canvas), greaterThanOrEqualTo(12.0));
        expect(_contrastRatio(c.ink, c.surface), greaterThanOrEqualTo(12.0));
        expect(
          _contrastRatio(c.inkSecondary, c.surface),
          greaterThanOrEqualTo(6.0),
        );
        expect(
          _contrastRatio(c.inkMuted, c.surface),
          greaterThanOrEqualTo(4.5),
        );

        // Primary brand accent (Electric Indigo) on white & white on accent
        expect(_contrastRatio(c.accent, c.surface), greaterThanOrEqualTo(4.5));
        expect(_contrastRatio(c.onAccent, c.accent), greaterThanOrEqualTo(4.5));
        expect(
          _contrastRatio(c.secondaryAccent, c.surface),
          greaterThanOrEqualTo(4.5),
        );

        // Semantic status colors on canvas, surface & soft pill tints
        expect(_contrastRatio(c.success, c.surface), greaterThanOrEqualTo(4.5));
        expect(_contrastRatio(c.warning, c.canvas), greaterThanOrEqualTo(4.5));
        expect(_contrastRatio(c.warning, c.surface), greaterThanOrEqualTo(4.5));
        expect(_contrastRatio(c.danger, c.canvas), greaterThanOrEqualTo(4.5));
        expect(_contrastRatio(c.danger, c.surface), greaterThanOrEqualTo(4.5));
        expect(_contrastRatio(c.coral, c.canvas), greaterThanOrEqualTo(4.5));
        expect(_contrastRatio(c.coral, c.surface), greaterThanOrEqualTo(4.5));
        expect(_contrastRatio(c.coral, c.coralSoft), greaterThanOrEqualTo(4.5));
        expect(c.coral, const Color(0xFFBE123C));
        expect(c.coralFill, const Color(0xFFF43F5E));
        expect(
          _contrastRatio(c.accent, c.accentSoft),
          greaterThanOrEqualTo(4.5),
        );
      },
    );

    test('dark mode contrast tokens pass WCAG AA while fills stay intact', () {
      const d = PlaySpotColors.dark;

      expect(d.inkMuted, const Color(0xFF808799));
      expect(_contrastRatio(d.inkMuted, d.canvas), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(d.inkMuted, d.surface), greaterThanOrEqualTo(4.5));
      expect(
        _contrastRatio(d.inkMuted, d.surfaceRaised),
        greaterThanOrEqualTo(4.5),
      );

      expect(d.accent, const Color(0xFF6265F1));
      expect(_contrastRatio(d.onAccent, d.accent), greaterThanOrEqualTo(4.5));
      expect(d.accentText, const Color(0xFF818CF8));
      expect(_contrastRatio(d.accentText, d.canvas), greaterThanOrEqualTo(4.5));
      expect(
        _contrastRatio(d.accentText, d.surface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(d.accentText, d.surfaceRaised),
        greaterThanOrEqualTo(4.5),
      );

      // Opaque dark soft-pill backgrounds stay WCAG AA readable with semantic ink
      expect(
        _contrastRatio(d.success, d.successSoft),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(d.warning, d.warningSoft),
        greaterThanOrEqualTo(4.5),
      );
      expect(_contrastRatio(d.danger, d.dangerSoft), greaterThanOrEqualTo(4.5));
      expect(
        _contrastRatio(d.accentText, d.accentSoft),
        greaterThanOrEqualTo(4.5),
      );
      expect(_contrastRatio(d.coral, d.coralSoft), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(d.gold, d.goldSoft), greaterThanOrEqualTo(4.5));
    });

    test('AppTheme attaches PlaySpotColors for both light and dark themes', () {
      final lightTheme = AppTheme.buildLight(fontFamily: 'Tajawal');
      final darkTheme = AppTheme.buildDark(fontFamily: 'Tajawal');

      expect(lightTheme.extension<PlaySpotColors>(), PlaySpotColors.light);
      expect(darkTheme.extension<PlaySpotColors>(), PlaySpotColors.dark);
      expect(lightTheme.scaffoldBackgroundColor, PlaySpotColors.light.canvas);
      expect(darkTheme.scaffoldBackgroundColor, PlaySpotColors.dark.canvas);
      expect(lightTheme.colorScheme.primary, PlaySpotColors.light.accent);
      expect(lightTheme.colorScheme.onPrimary, PlaySpotColors.light.onAccent);
    });

    testWidgets('PlaySpotColors.of resolves light and dark themes cleanly', (
      tester,
    ) async {
      late PlaySpotColors resolvedLight;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildLight(fontFamily: 'Roboto'),
          home: Builder(
            builder: (context) {
              resolvedLight = PlaySpotColors.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(resolvedLight.isDark, isFalse);
      expect(resolvedLight.accent, PlaySpotColors.light.accent);

      late PlaySpotColors resolvedDark;
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('dark-app'),
          theme: AppTheme.buildDark(fontFamily: 'Roboto'),
          home: Builder(
            builder: (context) {
              resolvedDark = PlaySpotColors.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(resolvedDark.isDark, isTrue);
      expect(resolvedDark.accent, PlaySpotColors.dark.accent);
    });
  });
}
