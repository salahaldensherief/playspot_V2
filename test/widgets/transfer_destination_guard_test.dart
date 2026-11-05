import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/core/di.dart';
import 'package:playspot/features/checkout/presentation/widgets/vodafone_cash_bottom_sheet.dart';
import 'package:playspot/features/profile/data/datasources/remote/support_remote_data_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/local_translations_loader.dart';

class _Support extends Mock implements SupportRemoteDataSource {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });
  tearDown(() async => sl.reset());

  for (final language in ['ar', 'en']) {
    testWidgets('missing destination cannot submit proof $language', (
      tester,
    ) async {
      final support = _Support();
      when(() => support.getSupportSettings()).thenAnswer((_) async => {});
      sl.registerSingleton<SupportRemoteDataSource>(support);
      var submissions = 0;
      await _show(tester, language, onSubmit: () => submissions++);
      final button = _submitButton(tester);
      expect(button.behavior.isEnabled, isFalse);
      expect(
        find.text(AppStrings.transferDestinationUnavailable.tr()),
        findsOneWidget,
      );
      expect(find.text('---'), findsNothing);
      // Even an old callback retained by a caller fails closed at the handler.
        (button.behavior as TapBehavior).onTap!();
      expect(submissions, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'configured selected destination retains proof workflow $language',
      (tester) async {
        await _show(tester, language, wallet: 'LOCAL-SYNTHETIC-DESTINATION');
        expect(_submitButton(tester).behavior.isEnabled, isTrue);
        expect(find.text('LOCAL-SYNTHETIC-DESTINATION'), findsOneWidget);
        expect(
          find.text(AppStrings.receiptAttachmentPendingNotice.tr()),
          findsOneWidget,
        );
        expect(find.text(AppStrings.confirmAndPay.tr()), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'another method does not authorize missing selected destination $language',
      (tester) async {
        await _show(
          tester,
          language,
          wallet: 'LOCAL-SYNTHETIC-DESTINATION',
          method: 'InstaPay',
        );
        expect(_submitButton(tester).behavior.isEnabled, isFalse);
        expect(
          find.text(AppStrings.transferDestinationUnavailable.tr()),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'pending settings stay disabled then enable configured destination $language',
      (tester) async {
        final pending = Completer<Map<String, dynamic>>();
        final support = _Support();
        when(
          () => support.getSupportSettings(),
        ).thenAnswer((_) => pending.future);
        sl.registerSingleton<SupportRemoteDataSource>(support);
        await _show(tester, language);
        expect(_submitButton(tester).behavior.isEnabled, isFalse);
        pending.complete({
          'instapay_account': 'local-synthetic@example.invalid',
        });
        await tester.pumpAndSettle();
        expect(_submitButton(tester).behavior.isEnabled, isTrue);
        expect(find.text('local-synthetic@example.invalid'), findsOneWidget);
      },
    );
  }
}

AppButton _submitButton(WidgetTester tester) => tester
    .widgetList<AppButton>(find.byType(AppButton))
    .singleWhere(
      (button) => button.content.label == AppStrings.submitTransferProof.tr(),
    );

Future<void> _show(
  WidgetTester tester,
  String language, {
  String wallet = '',
  String? method,
  VoidCallback? onSubmit,
}) async {
  tester.view.physicalSize = const Size(400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    EasyLocalization(
      supportedLocales: const [Locale('ar'), Locale('en')],
      startLocale: Locale(language),
      saveLocale: false,
      path: 'assets/lang',
      assetLoader: const LocalTranslationsLoader(),
      child: Builder(
        builder: (context) => ScreenUtilInit(
          designSize: const Size(360, 800),
          builder: (context, _) => MaterialApp(
            locale: context.locale,
            supportedLocales: context.supportedLocales,
            localizationsDelegates: context.localizationDelegates,
            home: Scaffold(
              body: VodafoneCashBottomSheet(
                amount: 12,
                walletNumber: wallet,
                loungeName: 'Synthetic lounge',
                initialMethod: method,
                onConfirm: (_, _, _, _) => onSubmit?.call(),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
