import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playspot/art_core/theme/app_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/art_core/widgets/text/font_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../support/local_translations_loader.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  for (final language in ['ar', 'en']) {
    testWidgets(
      'ThemeData drives font family and Arabic typography rules apply in $language',
      (tester) async {
        TextStyle? inherited;
        TextStyle? overridden;
        TextStyle? appTextStyle;
        String? themeFamily;
        final configuredFamily = language == 'ar' ? 'Tajawal' : null;

        await tester.pumpWidget(
          EasyLocalization(
            key: ValueKey(language),
            supportedLocales: const [Locale('ar'), Locale('en')],
            startLocale: Locale(language),
            saveLocale: false,
            path: 'assets/lang',
            assetLoader: const LocalTranslationsLoader(),
            child: ScreenUtilInit(
              designSize: const Size(390, 844),
              builder: (context, child) => MaterialApp(
                theme: AppTheme.buildLight(fontFamily: configuredFamily),
                home: Builder(
                  builder: (context) {
                    themeFamily = Theme.of(
                      context,
                    ).textTheme.bodyMedium?.fontFamily;
                    inherited = FontsManager.getStyle(
                      context: context,
                      baseStyle: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    );
                    overridden = FontsManager.getStyle(
                      context: context,
                      fontSize: 12,
                      baseStyle: const TextStyle(fontSize: 18),
                    );
                    appTextStyle = AppText.getStyle(
                      context: context,
                      fontSize: 14,
                    );
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),
          ),
        );
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 30));
        });
        await tester.pumpAndSettle();

        final factor = language == 'ar' ? 1.12 : 1.0;
        final expectedFamily = language == 'ar' ? 'Tajawal' : themeFamily;
        expect(inherited?.fontSize, closeTo(18 * factor, 0.001));
        expect(overridden?.fontSize, closeTo(12 * factor, 0.001));
        expect(appTextStyle?.fontSize, closeTo(14 * factor, 0.001));
        expect(inherited?.fontWeight, FontWeight.bold);
        expect(
          appTextStyle?.fontWeight,
          language == 'ar' ? FontWeight.w500 : FontWeight.w400,
        );
        if (language == 'en') {
          expect(themeFamily, isNot('Tajawal'));
        }
        expect(inherited?.fontFamily, expectedFamily);
        expect(overridden?.fontFamily, expectedFamily);
        expect(appTextStyle?.fontFamily, expectedFamily);

        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'Arabic AppText forces letterSpacing 0.0 and upgrades w400 to w500',
    (tester) async {
      await tester.pumpWidget(
        EasyLocalization(
          supportedLocales: const [Locale('ar'), Locale('en')],
          startLocale: const Locale('ar'),
          saveLocale: false,
          path: 'assets/lang',
          assetLoader: const LocalTranslationsLoader(),
          child: ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (context, child) => MaterialApp(
              theme: AppTheme.buildLight(fontFamily: 'Tajawal'),
              home: const Scaffold(
                body: Column(
                  children: [
                    AppText(text: 'مرحبا', letterSpacing: 2),
                    AppText.body(text: 'نص عادي'),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 30));
      });
      await tester.pumpAndSettle();

      final spacedStyle = tester.widget<Text>(find.text('مرحبا')).style;
      final bodyStyle = tester.widget<Text>(find.text('نص عادي')).style;
      expect(spacedStyle?.letterSpacing, 0.0);
      expect(spacedStyle?.fontWeight, FontWeight.w500);
      expect(bodyStyle?.letterSpacing, 0.0);
      expect(bodyStyle?.fontWeight, FontWeight.w500);
    },
  );

  testWidgets(
    'AppText seven-step type scale and legacy fontSize render cleanly',
    (tester) async {
      await tester.pumpWidget(
        EasyLocalization(
          supportedLocales: const [Locale('ar'), Locale('en')],
          startLocale: const Locale('en'),
          saveLocale: false,
          path: 'assets/lang',
          assetLoader: const LocalTranslationsLoader(),
          child: ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (context, child) => MaterialApp(
              theme: AppTheme.buildLight(),
              home: const Scaffold(
                body: Column(
                  children: [
                    AppText.caption(text: 'caption'),
                    AppText.label(text: 'label'),
                    AppText.body(text: 'body'),
                    AppText.bodyStrong(text: 'bodyStrong'),
                    AppText.subheading(text: 'subheading'),
                    AppText.heading(text: 'heading'),
                    AppText.display(text: 'display'),
                    AppText(text: 'custom', fontSize: 17),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 30));
      });
      await tester.pumpAndSettle();

      TextStyle? styleFor(String text) =>
          tester.widget<Text>(find.text(text)).style;

      final platformFamily = Theme.of(
        tester.element(find.text('caption')),
      ).textTheme.bodyMedium?.fontFamily;
      expect(styleFor('caption')?.fontSize, 11);
      expect(styleFor('caption')?.fontFamily, platformFamily);
      expect(styleFor('caption')?.fontFamily, isNot('Tajawal'));
      expect(styleFor('label')?.fontSize, 12);
      expect(styleFor('body')?.fontSize, 14);
      expect(styleFor('body')?.fontWeight, FontWeight.w400);
      expect(styleFor('bodyStrong')?.fontSize, 14);
      expect(styleFor('bodyStrong')?.fontWeight, FontWeight.w600);
      expect(styleFor('subheading')?.fontSize, 16);
      expect(styleFor('heading')?.fontSize, 20);
      expect(styleFor('display')?.fontSize, 28);
      expect(styleFor('custom')?.fontSize, 17);
    },
  );
}
