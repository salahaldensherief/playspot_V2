import 'package:bloc_test/bloc_test.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:playspot/features/booking/presentation/booking_cubit.dart';
import 'package:playspot/features/booking/presentation/booking_state.dart';
import 'package:playspot/features/booking/presentation/widgets/booking_activity_selection.dart';
import 'package:playspot/features/lounge_details/data/models/room_model.dart';
import 'package:playspot/features/my_bookings/data/models/booking_model.dart';
import 'package:playspot/features/my_bookings/presentation/widgets/booking_activity_summary.dart';
import '../support/local_translations_loader.dart';
import 'package:playspot/features/checkout/presentation/checkout_cubit.dart';
import 'package:playspot/features/checkout/presentation/checkout_state.dart';
import 'package:playspot/features/checkout/presentation/widgets/checkout_bottom_pay_bar.dart';
import 'package:playspot/features/booking/data/models/booking_params.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';

class _BookingCubit extends MockCubit<BookingState> implements BookingCubit {}

class _CheckoutCubit extends MockCubit<CheckoutState>
    implements CheckoutCubit {}

class _CheckoutParams extends Mock implements CheckoutParams {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });
  for (final language in ['ar', 'en']) {
    for (final withActivity in [true, false]) {
      testWidgets(
        'postpay confirmation button bypasses transfer-proof sheet $language activity=$withActivity',
        (tester) async {
          final params = _CheckoutParams(), cubit = _CheckoutCubit();
          when(
            () => params.roomActivityIds,
          ).thenReturn(withActivity ? const {'room': 'cards'} : const {});
          when(() => cubit.state).thenReturn(
            const CheckoutState(
              serverQuote: {
                'final_total': 60,
                'payment_after_play_allowed': true,
                'reservation_deposit': {'required': false, 'amount': 0},
              },
            ),
          );
          when(
            () => cubit.processPayment(
              params,
              isArabic: language == 'ar',
              paymentMethod: 'manual_transfer',
            ),
          ).thenAnswer((_) async {});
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
                      body: BlocProvider<CheckoutCubit>.value(
                        value: cubit,
                        child: CheckoutBottomPayBar(params: params),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.tap(find.byType(AppButton));
          await tester.pump();
          verify(
            () => cubit.processPayment(
              params,
              isArabic: language == 'ar',
              paymentMethod: 'manual_transfer',
            ),
          ).called(1);
          expect(find.byType(BottomSheet), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
    testWidgets(
      'activity choice and agreed-price history narrow $language large text',
      (tester) async {
        tester.view.physicalSize = const Size(360, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final cubit = _BookingCubit();
        when(() => cubit.state).thenReturn(
          BookingState(
            selectedDate: DateTime(2030),
            roomActivityIds: const {'room': 'cards'},
            playMode: PlayMode.multi,
          ),
        );
        final name = language == 'ar'
            ? 'كوتشينة مع الأصدقاء في الغرفة الكبيرة'
            : 'Cards with friends in the large room';
        final room = RoomModel.fromJson({
          'id': 'room',
          'name_ar': 'غرفة الأصدقاء الكبيرة',
          'name_en': 'Large friends room',
          'activity_pricing': {
            'activities': [
              {
                'activity_id': 'cards',
                'name': 'cards',
                'label': name,
                'base_hourly_rate_single': 60,
                'base_hourly_rate_multi': 80,
              },
            ],
          },
        });
        final booking = BookingModel.fromJson({
          'id': 'booking',
          'selected_activity_id': 'cards',
          'pricing_snapshot': {
            'effective_hourly_rate': 60,
            'activity': {'label': name},
          },
        });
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
                  home: MediaQuery(
                    data: const MediaQueryData(
                      size: Size(360, 900),
                      textScaler: TextScaler.linear(1.6),
                    ),
                    child: Scaffold(
                      body: SingleChildScrollView(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: BlocProvider<BookingCubit>.value(
                            value: cubit,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                BookingActivitySelection(rooms: [room]),
                                BookingActivitySummary(booking: booking),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('80.00'), findsWidgets);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        final normal = language == 'ar'
            ? 'حجز الغرفة العادي'
            : 'Normal room booking';
        expect(find.text(normal), findsWidgets);
        await tester.tap(find.text(normal).last);
        await tester.pumpAndSettle();
        verify(() => cubit.selectRoomActivity('room', null)).called(1);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
