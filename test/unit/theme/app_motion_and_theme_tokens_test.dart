import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playspot/art_core/theme/app_color_tokens.dart';
import 'package:playspot/art_core/theme/app_elevation_tokens.dart';
import 'package:playspot/art_core/theme/app_motion_tokens.dart';
import 'package:playspot/art_core/theme/app_theme.dart';
import 'package:playspot/art_core/theme/app_typography_tokens.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';

void main() {
  group('AppTheme Block 0 registration', () {
    test('registers AppColorTokens without altering PlaySpotColors', () {
      final light = AppTheme.lightTheme;
      final dark = AppTheme.darkTheme;

      expect(light.extension<PlaySpotColors>(), same(PlaySpotColors.light));
      expect(dark.extension<PlaySpotColors>(), same(PlaySpotColors.dark));
      expect(light.extension<AppColorTokens>(), same(AppColorTokens.light));
      expect(dark.extension<AppColorTokens>(), same(AppColorTokens.dark));

      expect(light.scaffoldBackgroundColor, PlaySpotColors.light.canvas);
      expect(dark.scaffoldBackgroundColor, PlaySpotColors.dark.canvas);
    });

    test('AppColorTokens lerp interpolates cleanly between light and dark', () {
      final mid = AppColorTokens.light.lerp(AppColorTokens.dark, 0.5);
      expect(
        mid.canvas,
        Color.lerp(
          AppColorTokens.light.canvas,
          AppColorTokens.dark.canvas,
          0.5,
        ),
      );
      expect(
        mid.accent,
        Color.lerp(
          AppColorTokens.light.accent,
          AppColorTokens.dark.accent,
          0.5,
        ),
      );
    });
  });

  group('AppMotionTokens reduce-motion and duration cap', () {
    testWidgets('caps durations at 200ms when animations are enabled', (
      tester,
    ) async {
      late Duration resolvedStandard;
      late Duration resolvedOverCap;
      late Curve resolvedCurve;
      late bool shimmerEnabled;

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: false),
          child: Builder(
            builder: (context) {
              resolvedStandard = AppMotionTokens.resolveDuration(
                context,
                AppMotionTokens.standard,
              );
              resolvedOverCap = AppMotionTokens.resolveDuration(
                context,
                const Duration(milliseconds: 500),
              );
              resolvedCurve = AppMotionTokens.resolveCurve(
                context,
                AppMotionTokens.standardCurve,
              );
              shimmerEnabled = AppMotionTokens.shouldAnimateShimmer(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(resolvedStandard, const Duration(milliseconds: 150));
      expect(resolvedOverCap, AppMotionTokens.maxDuration);
      expect(resolvedCurve, AppMotionTokens.standardCurve);
      expect(shimmerEnabled, isTrue);
    });

    testWidgets(
      'collapses motion and disables shimmer when reduce-motion is enabled',
      (tester) async {
        late Duration resolvedDuration;
        late Curve resolvedCurve;
        late bool shimmerEnabled;

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Builder(
              builder: (context) {
                resolvedDuration = AppMotionTokens.resolveDuration(
                  context,
                  AppMotionTokens.emphasized,
                );
                resolvedCurve = AppMotionTokens.resolveCurve(
                  context,
                  AppMotionTokens.standardCurve,
                );
                shimmerEnabled = AppMotionTokens.shouldAnimateShimmer(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        expect(resolvedDuration, Duration.zero);
        expect(resolvedCurve, Curves.linear);
        expect(shimmerEnabled, isFalse);
      },
    );
  });

  group('AppTypographyTokens Arabic rules and elevation resolvers', () {
    test('adds 2px line height and zero letter spacing for Arabic', () {
      final latin = AppTypographyTokens.body(isArabic: false);
      final arabic = AppTypographyTokens.body(isArabic: true);

      expect(latin.height, closeTo(20.0 / 14.0, 0.0001));
      expect(latin.letterSpacing, isNull);
      expect(arabic.height, closeTo(22.0 / 14.0, 0.0001));
      expect(arabic.letterSpacing, 0.0);
    });

    test('resolves elevation shadows per brightness', () {
      expect(AppElevationTokens.shadowCard, isEmpty);
      expect(AppElevationTokens.shadowNav, isEmpty);
      expect(AppElevationTokens.shadowBar(Brightness.light), hasLength(1));
      expect(AppElevationTokens.shadowBar(Brightness.dark), isEmpty);
      expect(AppElevationTokens.focusRing(AppColorTokens.light), hasLength(2));
    });
  });
}
