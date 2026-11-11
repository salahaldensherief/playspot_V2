import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playspot/art_core/theme/theme_mode_controller.dart';
import 'package:playspot/features/profile/presentation/profile/widgets/theme_mode_selector.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('theme choice persists and defaults to dark', () async {
    SharedPreferences.setMockInitialValues({});
    final controller = ThemeModeController.instance;
    await controller.load();
    expect(controller.mode, ThemeMode.dark);

    await controller.setMode(ThemeMode.light);
    expect(controller.mode, ThemeMode.light);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('playspot.mobile.theme_mode'), 'light');

    await controller.setMode(ThemeMode.system);
    expect(controller.mode, ThemeMode.system);
    expect(prefs.getString('playspot.mobile.theme_mode'), 'system');
  });

  testWidgets('selector renders in both themes', (tester) async {
    tester.view.physicalSize = const Size(390, 260);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final entry in {
      'light': ThemeData(
        useMaterial3: false,
        brightness: Brightness.light,
        fontFamily: 'Tajawal',
        scaffoldBackgroundColor: const Color(0xFFF5F7FA),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF00D9FF),
          brightness: Brightness.light,
        ),
      ),
      'dark': ThemeData(
        useMaterial3: false,
        brightness: Brightness.dark,
        fontFamily: 'Tajawal',
        scaffoldBackgroundColor: const Color(0xFF0A0A0F),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF00D9FF),
          brightness: Brightness.dark,
        ),
      ),
    }.entries) {
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (context, child) => MaterialApp(
            key: ValueKey(entry.key),
            theme: entry.value,
            home: const Scaffold(
              body: Padding(
                padding: EdgeInsets.all(20),
                child: ThemeModeSelector(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ThemeModeSelector), findsOneWidget);
    }
  });
}


