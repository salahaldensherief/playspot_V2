import 'dart:async';
import 'dart:typed_data';

import 'package:bloc_test/bloc_test.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mocktail/mocktail.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/text_field/app_text_field.dart';
import 'package:playspot/core/cache/preference_manager.dart';
import 'package:playspot/core/services/supabase_storage_service.dart';
import 'package:playspot/features/booking/data/datasources/remote/booking_remote_data_source.dart';
import 'package:playspot/features/booking/data/models/booking_params.dart';
import 'package:playspot/features/booking/data/repositories/booking_repository_impl.dart';
import 'package:playspot/features/booking/presentation/widgets/price_changed_bottom_sheet.dart';
import 'package:playspot/features/checkout/data/repositories/checkout_repository_impl.dart';
import 'package:playspot/features/checkout/domain/usecases/get_checkout_bookings_count_usecase.dart';
import 'package:playspot/features/checkout/domain/usecases/manage_checkout_hold_usecase.dart';
import 'package:playspot/features/checkout/domain/usecases/quote_checkout_usecase.dart';
import 'package:playspot/features/checkout/domain/usecases/submit_checkout_usecase.dart';
import 'package:playspot/features/checkout/domain/usecases/watch_checkout_booking_usecase.dart';
import 'package:playspot/features/checkout/presentation/checkout_cubit.dart';
import 'package:playspot/features/checkout/presentation/checkout_state.dart';
import 'package:playspot/features/checkout/presentation/widgets/checkout_bottom_pay_bar.dart';
import 'package:playspot/features/checkout/presentation/widgets/vodafone_cash_bottom_sheet.dart';
import 'package:playspot/features/home/data/models/lounge_model.dart';
import 'package:playspot/features/lounge_details/data/models/room_model.dart';
import 'package:playspot/features/profile/domain/repositories/profile_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../support/local_translations_loader.dart';

class _MockCheckoutCubit extends MockCubit<CheckoutState>
    implements CheckoutCubit {}

class _MockParams extends Mock implements CheckoutParams {}

class _MockBookingRemoteDataSource extends Mock
    implements BookingRemoteDataSource {}

class _MockProfileRepository extends Mock implements ProfileRepository {}

class _MockPreferenceManager extends Mock implements PreferenceManager {}

class _MockStorageService extends Mock implements StorageService {}

class _MockRoomModel extends Mock implements RoomModel {}

// 1x1 transparent PNG so XFileImage renders cleanly in widget tests.
final Uint8List _onePixelPng = Uint8List.fromList(<int>[
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0A,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0x00,
  0x01,
  0x00,
  0x00,
  0x05,
  0x00,
  0x01,
  0x0D,
  0x0A,
  0x2D,
  0xB4,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    registerFallbackValue(_MockParams());
    registerFallbackValue(XFile.fromData(_onePixelPng, name: 'fallback.png'));
    registerFallbackValue(DateTime(2026, 12, 6, 20, 0));
  });

  _MockParams buildParams() {
    final params = _MockParams();
    when(() => params.roomActivityIds).thenReturn(const {});
    when(() => params.lounge).thenReturn(
      const LoungeModel(
        id: 'lounge-1',
        name: 'Arena Lounge',
        imageUrl: '',
        rating: 4.5,
        distance: 1.0,
        pricePerHour: 100,
        isOpen: true,
        openingTime: '00:00',
        closingTime: '23:59',
        walletNumber: '01099998888',
      ),
    );
    return params;
  }

  Future<void> pumpPayBar(
    WidgetTester tester, {
    required CheckoutCubit cubit,
    required CheckoutParams params,
  }) async {
    tester.view.physicalSize = const Size(420, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('ar'), Locale('en')],
        startLocale: const Locale('en'),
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
  }

  testWidgets(
    'opening transfer sheet extends hold to 30 minutes and shows new countdown',
    (tester) async {
      final cubit = _MockCheckoutCubit();
      final params = buildParams();
      final stateController = StreamController<CheckoutState>.broadcast();
      addTearDown(stateController.close);

      const initialState = CheckoutState(
        remainingSeconds: 540,
        holdToken: 'hold-10m',
        serverQuote: {'final_total': 100},
      );
      const extendedState = CheckoutState(
        remainingSeconds: 1800,
        holdToken: 'hold-30m',
        serverQuote: {'final_total': 100},
      );

      var currentState = initialState;
      when(() => cubit.state).thenAnswer((_) => currentState);
      whenListen(cubit, stateController.stream, initialState: initialState);
      when(() => cubit.requestExtendHoldForTransfer(any())).thenAnswer((_) {
        currentState = extendedState;
        stateController.add(extendedState);
      });

      await pumpPayBar(tester, cubit: cubit, params: params);
      await tester.tap(find.byType(AppButton));
      await tester.pumpAndSettle();

      verify(() => cubit.requestExtendHoldForTransfer(params)).called(1);
      expect(find.byType(VodafoneCashBottomSheet), findsOneWidget);
      expect(find.text('30:00'), findsWidgets);
    },
  );

  testWidgets(
    'expired hold that cannot be re-acquired keeps entered reference and receipt and states slot was taken',
    (tester) async {
      final cubit = _MockCheckoutCubit();
      final params = buildParams();
      final receipt = XFile.fromData(
        _onePixelPng,
        name: 'receipt.png',
        mimeType: 'image/png',
      );
      final stateController = StreamController<CheckoutState>.broadcast();
      addTearDown(stateController.close);

      final expiredWithDraft = CheckoutState(
        remainingSeconds: 0,
        isHoldExpired: true,
        senderWalletNumber: '01012345678',
        transactionReference: 'TXN9847261',
        pendingReceiptFile: receipt,
        serverQuote: const {'final_total': 100},
      );
      final slotTakenState = expiredWithDraft.copyWith(
        status: CheckoutStatus.failure,
        isSlotTaken: true,
        errorMessage: AppStrings.slotTakenTransferSaved.tr(),
      );

      var currentState = expiredWithDraft;
      when(() => cubit.state).thenAnswer((_) => currentState);
      whenListen(cubit, stateController.stream, initialState: expiredWithDraft);
      when(() => cubit.requestExtendHoldForTransfer(any())).thenReturn(null);
      when(() => cubit.ensureHoldForTransferSubmit(any())).thenAnswer((
        _,
      ) async {
        currentState = slotTakenState;
        stateController.add(slotTakenState);
        return false;
      });

      await pumpPayBar(tester, cubit: cubit, params: params);
      await tester.tap(find.byType(AppButton));
      await tester.pumpAndSettle();

      // Pre-populated from saved draft in CheckoutState
      expect(find.text('01012345678'), findsOneWidget);
      expect(find.text('TXN9847261'), findsOneWidget);

      // Tap Submit Transfer Proof inside the sheet
      final submitFinder = find.widgetWithText(
        AppButton,
        AppStrings.submitTransferProof.tr(),
      );
      await tester.ensureVisible(submitFinder);
      await tester.tap(submitFinder);
      await tester.pumpAndSettle();

      // Sheet stays open, inputs & receipt stay intact, and clear slot-taken text is shown
      expect(find.byType(VodafoneCashBottomSheet), findsOneWidget);
      expect(find.byType(AppTextField), findsNWidgets(2));
      expect(find.text('01012345678'), findsOneWidget);
      expect(find.text('TXN9847261'), findsOneWidget);
      expect(find.textContaining('This time slot was taken'), findsWidgets);
      verifyNever(
        () => cubit.processPayment(
          any(),
          isArabic: any(named: 'isArabic'),
          receiptFile: any(named: 'receiptFile'),
          paymentMethod: any(named: 'paymentMethod'),
          senderWalletPhone: any(named: 'senderWalletPhone'),
          senderAccount: any(named: 'senderAccount'),
          transactionReference: any(named: 'transactionReference'),
        ),
      );

      // Drain GameHudToast auto-dismiss timer.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'expired hold that IS re-acquired on submit closes sheet and invokes processPayment',
    (tester) async {
      final cubit = _MockCheckoutCubit();
      final params = buildParams();
      final receipt = XFile.fromData(
        _onePixelPng,
        name: 'receipt.png',
        mimeType: 'image/png',
      );
      final stateController = StreamController<CheckoutState>.broadcast();
      addTearDown(stateController.close);

      final expiredWithDraft = CheckoutState(
        remainingSeconds: 0,
        isHoldExpired: true,
        senderWalletNumber: '01012345678',
        transactionReference: 'TXN9847261',
        pendingReceiptFile: receipt,
        serverQuote: const {'final_total': 100},
      );
      final reacquiredState = expiredWithDraft.copyWith(
        isHoldExpired: false,
        remainingSeconds: 1800,
        holdToken: 'reacquired-30m',
      );

      var currentState = expiredWithDraft;
      when(() => cubit.state).thenAnswer((_) => currentState);
      whenListen(cubit, stateController.stream, initialState: expiredWithDraft);
      when(() => cubit.requestExtendHoldForTransfer(any())).thenReturn(null);
      when(() => cubit.ensureHoldForTransferSubmit(any())).thenAnswer((
        _,
      ) async {
        currentState = reacquiredState;
        stateController.add(reacquiredState);
        return true;
      });
      when(
        () => cubit.processPayment(
          any(),
          isArabic: any(named: 'isArabic'),
          receiptFile: any(named: 'receiptFile'),
          paymentMethod: any(named: 'paymentMethod'),
          senderWalletPhone: any(named: 'senderWalletPhone'),
          senderAccount: any(named: 'senderAccount'),
          transactionReference: any(named: 'transactionReference'),
        ),
      ).thenAnswer((_) async {});

      await pumpPayBar(tester, cubit: cubit, params: params);
      await tester.tap(find.byType(AppButton));
      await tester.pumpAndSettle();

      final submitFinder = find.widgetWithText(
        AppButton,
        AppStrings.submitTransferProof.tr(),
      );
      await tester.ensureVisible(submitFinder);
      await tester.tap(submitFinder);
      await tester.pumpAndSettle();

      expect(find.byType(VodafoneCashBottomSheet), findsNothing);
      verify(
        () => cubit.processPayment(
          params,
          isArabic: false,
          receiptFile: receipt,
          paymentMethod: 'manual_transfer',
          senderWalletPhone: '01012345678',
          senderAccount: '01012345678',
          transactionReference: 'TXN9847261',
        ),
      ).called(1);
    },
  );

  testWidgets(
    're-acquires expired hold, receives BOOKING_PRICE_CHANGED from create RPC, and shows old and new amounts in PriceChangedBottomSheet',
    (tester) async {
      tester.view.physicalSize = const Size(420, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final remote = _MockBookingRemoteDataSource();
      final profileRepo = _MockProfileRepository();
      final prefs = _MockPreferenceManager();
      final storage = _MockStorageService();

      final bookingRepo = BookingRepositoryImpl(remote);
      final checkoutRepo = CheckoutRepositoryImpl(
        bookingRepo,
        profileRepo,
        prefs,
        storage,
      );
      final cubit = CheckoutCubit(
        GetCheckoutBookingsCountUseCase(checkoutRepo),
        QuoteCheckoutUseCase(checkoutRepo),
        SubmitCheckoutUseCase(checkoutRepo),
        ManageCheckoutHoldUseCase(checkoutRepo),
        WatchCheckoutBookingUseCase(checkoutRepo),
      );

      final params = buildParams();
      final room = _MockRoomModel();
      when(() => room.id).thenReturn('room-1');
      when(() => params.rooms).thenReturn([room]);
      when(() => params.roomsBreakdown).thenReturn(const []);
      when(() => params.playMode).thenReturn('single');
      when(() => params.extraControllers).thenReturn(0);
      when(() => params.addOns).thenReturn(const []);
      when(() => params.totalPrice).thenReturn(120.0);
      when(() => params.holdToken).thenReturn('initial-hold-token');
      when(
        () => params.holdExpiresAt,
      ).thenAnswer((_) => DateTime.now().add(const Duration(seconds: 1)));
      when(
        () => params.effectiveStartAt,
      ).thenReturn(DateTime(2026, 12, 6, 20, 0));
      when(() => params.duration).thenReturn(60);
      when(() => prefs.userId()).thenReturn('user-1');

      var createFailedWithPriceChange = false;
      when(() => remote.releaseBookingHold(any())).thenAnswer((_) async {});
      when(
        () => remote.acquireBookingHold(
          roomIds: ['room-1'],
          startTime: DateTime(2026, 12, 6, 20, 0),
          endTime: DateTime(2026, 12, 6, 21, 0),
          holdMinutes: 30,
        ),
      ).thenAnswer(
        (_) async => {
          'success': true,
          'hold_token': 'reacquired-hold-token',
          'expires_at': DateTime.now()
              .add(const Duration(hours: 1))
              .toIso8601String(),
        },
      );
      when(
        () => remote.quoteBookingCheckout(
          holdToken: any(named: 'holdToken'),
          roomRequests: any(named: 'roomRequests'),
          extraItems: any(named: 'extraItems'),
          voucherCode: any(named: 'voucherCode'),
        ),
      ).thenAnswer((_) async {
        // Before create RPC fails, quote is 120; once create RPC raises
        // BOOKING_PRICE_CHANGED, the server tariff has moved to 165.
        return {'final_total': createFailedWithPriceChange ? 165 : 120};
      });
      when(
        () => remote.createBookingCheckout(
          holdToken: 'reacquired-hold-token',
          roomRequests: any(named: 'roomRequests'),
          extraItems: any(named: 'extraItems'),
          voucherCode: any(named: 'voucherCode'),
          paymentMethod: 'manual_transfer',
          senderWalletPhone: '01012345678',
          receiptUrl: any(named: 'receiptUrl'),
          transactionReference: any(named: 'transactionReference'),
        ),
      ).thenAnswer((_) async {
        createFailedWithPriceChange = true;
        throw const PostgrestException(
          message: 'BOOKING_PRICE_CHANGED',
          code: '40001',
        );
      });

      await tester.pumpWidget(
        EasyLocalization(
          supportedLocales: const [Locale('ar'), Locale('en')],
          startLocale: const Locale('en'),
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
                home: BlocProvider<CheckoutCubit>.value(
                  value: cubit,
                  child: BlocListener<CheckoutCubit, CheckoutState>(
                    listenWhen: (previous, current) =>
                        previous.status != current.status ||
                        previous.priceChangedFailure !=
                            current.priceChangedFailure,
                    listener: (context, state) {
                      final failure = state.priceChangedFailure;
                      if (state.status == CheckoutStatus.failure &&
                          failure != null) {
                        PriceChangedBottomSheet.show(
                          context,
                          oldPrice: failure.oldPrice,
                          newPrice: failure.newPrice,
                          newQuote: failure.newQuote,
                        );
                      }
                    },
                    child: Scaffold(body: CheckoutBottomPayBar(params: params)),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await cubit.initCheckout(params, completedBookingsCount: 1);
      await tester.pump();
      expect(cubit.state.serverFinalTotal, 120);

      // Advance wall clock & periodic timer past the 1-second initial hold.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1200)),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(cubit.state.isHoldExpired, isTrue);

      final receipt = XFile.fromData(
        _onePixelPng,
        name: 'receipt.png',
        mimeType: 'image/png',
      );
      await cubit.processPayment(
        params,
        paymentMethod: 'manual_transfer',
        receiptFile: receipt,
        senderAccount: '01012345678',
        transactionReference: 'TXN9847261',
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      verify(
        () => remote.acquireBookingHold(
          roomIds: ['room-1'],
          startTime: DateTime(2026, 12, 6, 20, 0),
          endTime: DateTime(2026, 12, 6, 21, 0),
          holdMinutes: 30,
        ),
      ).called(1);

      expect(cubit.state.priceChangedFailure, isNotNull);
      expect(cubit.state.priceChangedFailure?.oldPrice, 120);
      expect(cubit.state.priceChangedFailure?.newPrice, 165);

      final sheetFinder = find.byType(PriceChangedBottomSheet);
      expect(sheetFinder, findsOneWidget);
      final sheet = tester.widget<PriceChangedBottomSheet>(sheetFinder);
      expect(sheet.oldPrice, 120);
      expect(sheet.newPrice, 165);
      expect(find.textContaining('120'), findsOneWidget);
      expect(find.textContaining('165'), findsOneWidget);
      expect(find.text('0 EGP'), findsNothing);

      // Close sheet and cubit cleanly so no hold timer remains pending.
      Navigator.of(tester.element(sheetFinder)).pop(false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await cubit.close();
      await tester.pump();
    },
  );
}
