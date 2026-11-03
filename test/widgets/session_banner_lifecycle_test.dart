import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/widgets/time/app_clock.dart';
import 'package:playspot/features/active_session/domain/entities/active_session.dart';
import 'package:playspot/features/active_session/presentation/active_session_cubit.dart';
import 'package:playspot/features/active_session/presentation/active_session_state.dart';
import 'package:playspot/features/home/presentation/widgets/active_session_banner.dart';
import '../support/local_translations_loader.dart';
import '../support/mock_visual_session_cubit.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });
  for (final lang in ['ar', 'en']) {
    for (final open in [false, true]) {
      testWidgets(
        'active banner keeps lifecycle authoritative $lang OpenTime=$open',
        (tester) async {
          final now = DateTime(2030, 1, 1, 12);
          final session = ActiveSession(
            bookingId: 'local',
            loungeId: 'A',
            loungeName: 'Local Lounge',
            roomName: 'Room',
            deviceName: 'Device',
            startTime: now.subtract(const Duration(minutes: 95)),
            endTime: now.subtract(const Duration(minutes: 35)),
            basePrice: 100,
            status: 'in_progress',
            isOpenTime: open,
          );
          final cubit = MockVisualSessionCubit();
          when(() => cubit.state).thenReturn(
            ActiveSessionState(
              status: ActiveSessionStatus.loaded,
              session: session,
            ),
          );
          await tester.pumpWidget(
            EasyLocalization(
              supportedLocales: const [Locale('ar'), Locale('en')],
              startLocale: Locale(lang),
              saveLocale: false,
              path: 'assets/lang',
              assetLoader: const LocalTranslationsLoader(),
              child: ScreenUtilInit(
                designSize: const Size(390, 844),
                builder: (context, _) => MaterialApp(
                  locale: context.locale,
                  supportedLocales: context.supportedLocales,
                  localizationsDelegates: context.localizationDelegates,
                  home: Scaffold(
                    body: TickerMode(
                      enabled: false,
                      child: AppClock(
                        clock: () => now,
                        child: BlocProvider<ActiveSessionCubit>.value(
                          value: cubit,
                          child: const ActiveSessionBanner(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.pump();
          expect(find.text(AppStrings.sessionEnded.tr()), findsNothing);
          expect(
            find.textContaining(
              (open ? AppStrings.openTimeElapsed : AppStrings.overtime).tr(),
            ),
            findsOneWidget,
          );
          final arc = find.descendant(
            of: find.byType(ActiveSessionBanner),
            matching: find.byType(CustomPaint),
          );
          expect(arc, open ? findsNothing : findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          await cubit.close();
        },
      );
    }
  }
}
