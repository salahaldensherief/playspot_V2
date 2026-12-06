import 'dart:async';
import 'dart:typed_data';

import 'package:dartz/dartz.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mocktail/mocktail.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/widgets/bottom_sheets/payment_method_selector_row.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/core/cache/preference_manager.dart';
import 'package:playspot/core/di.dart';
import 'package:playspot/core/services/supabase_storage_service.dart';
import 'package:playspot/features/booking/data/models/booking_params.dart';
import 'package:playspot/features/booking/domain/repositories/booking_repository.dart';
import 'package:playspot/features/checkout/data/repositories/checkout_repository_impl.dart';
import 'package:playspot/features/checkout/domain/usecases/get_checkout_bookings_count_usecase.dart';
import 'package:playspot/features/checkout/domain/usecases/manage_checkout_hold_usecase.dart';
import 'package:playspot/features/checkout/domain/usecases/quote_checkout_usecase.dart';
import 'package:playspot/features/checkout/domain/usecases/submit_checkout_usecase.dart';
import 'package:playspot/features/checkout/domain/usecases/watch_checkout_booking_usecase.dart';
import 'package:playspot/features/checkout/presentation/checkout_cubit.dart';
import 'package:playspot/features/checkout/presentation/checkout_state.dart';
import 'package:playspot/features/checkout/presentation/widgets/checkout_bottom_pay_bar.dart';
import 'package:playspot/features/checkout/presentation/widgets/checkout_payment_methods_section.dart';
import 'package:playspot/features/checkout/presentation/widgets/vodafone_cash_bottom_sheet.dart';
import 'package:playspot/features/home/data/models/lounge_model.dart';
import 'package:playspot/features/lounge_details/data/models/room_model.dart';
import 'package:playspot/features/profile/data/datasources/remote/support_remote_data_source.dart';
import 'package:playspot/features/profile/domain/repositories/profile_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/local_translations_loader.dart';

class _MockBookingRepository extends Mock implements BookingRepository {}

class _MockProfileRepository extends Mock implements ProfileRepository {}

class _MockPreferenceManager extends Mock implements PreferenceManager {}

class _MockStorageService extends Mock implements StorageService {}

class _MockSupportRemoteDataSource extends Mock
    implements SupportRemoteDataSource {}

class _MockRoomModel extends Mock implements RoomModel {}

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
    registerFallbackValue(XFile.fromData(_onePixelPng, name: 'fallback.png'));
    registerFallbackValue(DateTime(2026, 12, 10, 14, 0));
  });

  tearDown(() async {
    await sl.reset();
  });

  late _MockBookingRepository bookingRepository;
  late _MockProfileRepository profileRepository;
  late _MockPreferenceManager preferenceManager;
  late _MockStorageService storageService;
  late _MockRoomModel room;

  CheckoutCubit createRealCubit() {
    bookingRepository = _MockBookingRepository();
    profileRepository = _MockProfileRepository();
    preferenceManager = _MockPreferenceManager();
    storageService = _MockStorageService();
    room = _MockRoomModel();

    when(() => room.id).thenReturn('room-1');
    when(() => room.hourlyRate).thenReturn(100);
    when(() => room.extraControllerPrice).thenReturn(20);
    when(() => preferenceManager.userId()).thenReturn('user-1');

    when(
      () => bookingRepository.quoteBookingCheckout(
        holdToken: any(named: 'holdToken'),
        roomRequests: any(named: 'roomRequests'),
        extraItems: any(named: 'extraItems'),
        voucherCode: any(named: 'voucherCode'),
      ),
    ).thenAnswer(
      (_) async => const Right({
        'final_total': 100.0,
        'original_total': 100.0,
        'reservation_deposit': {'required': true, 'amount': 20.0},
      }),
    );

    when(
      () => bookingRepository.acquireBookingHold(
        roomIds: any(named: 'roomIds'),
        startTime: any(named: 'startTime'),
        endTime: any(named: 'endTime'),
        holdMinutes: any(named: 'holdMinutes'),
      ),
    ).thenAnswer(
      (_) async => Right({
        'hold_token': 'hold-30m',
        'expires_at': DateTime.now()
            .add(const Duration(minutes: 30))
            .toIso8601String(),
      }),
    );

    when(
      () => bookingRepository.releaseBookingHold(any()),
    ).thenAnswer((_) async => const Right(null));
    when(
      () => bookingRepository.watchBookingStatus(any()),
    ).thenAnswer((_) => const Stream.empty());
    when(
      () => storageService.uploadPaymentProof(
        userId: any(named: 'userId'),
        bookingId: any(named: 'bookingId'),
        file: any(named: 'file'),
      ),
    ).thenAnswer((_) async => 'user-1/booking-1/proof.png');
    when(
      () => bookingRepository.createBookingCheckout(
        holdToken: any(named: 'holdToken'),
        roomRequests: any(named: 'roomRequests'),
        extraItems: any(named: 'extraItems'),
        voucherCode: any(named: 'voucherCode'),
        paymentMethod: any(named: 'paymentMethod'),
        senderWalletPhone: any(named: 'senderWalletPhone'),
        receiptUrl: any(named: 'receiptUrl'),
        transactionReference: any(named: 'transactionReference'),
      ),
    ).thenAnswer((_) async => const Right({'primary_booking_id': 'booking-1'}));
    when(
      () => bookingRepository.attachBookingReceipt(
        bookingId: any(named: 'bookingId'),
        receiptPath: any(named: 'receiptPath'),
      ),
    ).thenAnswer((_) async => const Right(null));

    final repository = CheckoutRepositoryImpl(
      bookingRepository,
      profileRepository,
      preferenceManager,
      storageService,
    );
    return CheckoutCubit(
      GetCheckoutBookingsCountUseCase(repository),
      QuoteCheckoutUseCase(repository),
      SubmitCheckoutUseCase(repository),
      ManageCheckoutHoldUseCase(repository),
      WatchCheckoutBookingUseCase(repository),
    );
  }

  CheckoutParams buildParams({
    String? walletNumber,
    String? instaPayAccount,
    bool allowCashPayment = false,
  }) {
    return CheckoutParams(
      lounge: LoungeModel(
        id: 'lounge-1',
        name: 'Test Lounge',
        imageUrl: '',
        rating: 4.8,
        distance: 1.0,
        pricePerHour: 100,
        isOpen: true,
        openingTime: '00:00',
        closingTime: '23:59',
        walletNumber: walletNumber,
        instaPayAccount: instaPayAccount,
        allowCashPayment: allowCashPayment,
      ),
      rooms: [room],
      date: DateTime(2026, 12, 10),
      startTime: const TimeOfDay(hour: 14, minute: 0),
      duration: 60,
      originalRoomSubtotal: 100,
      discountedRoomSubtotal: 100,
      discountAmount: 0,
      discountPercentage: 0,
      addonsTotal: 0,
      totalPrice: 100,
      originalTotalPrice: 100,
      addOns: const [],
      holdToken: 'hold-10m',
      holdExpiresAt: DateTime.now().add(const Duration(minutes: 10)),
    );
  }

  Future<void> pumpCheckoutHost(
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
              home: BlocProvider<CheckoutCubit>.value(
                value: cubit,
                child: Scaffold(
                  body: SingleChildScrollView(
                    child: CheckoutPaymentMethodsSection(lounge: params.lounge),
                  ),
                  bottomSheet: CheckoutBottomPayBar(params: params),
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
    'InstaPay-only lounge shows InstaPay card, opens sheet on InstaPay, and completes transfer flow',
    (tester) async {
      final cubit = createRealCubit();
      addTearDown(cubit.close);
      final params = buildParams(
        walletNumber: null,
        instaPayAccount: 'arena@instapay',
      );
      final receipt = XFile.fromData(
        _onePixelPng,
        name: 'receipt.png',
        mimeType: 'image/png',
      );

      await cubit.initCheckout(params, completedBookingsCount: 1);
      cubit.saveTransferDraft(
        senderAccount: 'customer@instapay',
        transactionReference: 'TXN998877',
        receiptFile: receipt,
      );

      await pumpCheckoutHost(tester, cubit: cubit, params: params);

      expect(find.text(AppStrings.instaPay.tr()), findsOneWidget);
      expect(find.text(AppStrings.vodafoneCashOnly.tr()), findsNothing);
      expect(cubit.state.selectedMethod, PaymentMethod.instaPay);

      await tester.tap(find.byType(AppButton));
      await tester.pumpAndSettle();

      expect(find.byType(VodafoneCashBottomSheet), findsOneWidget);
      expect(find.text(AppStrings.instaPayDetails.tr()), findsOneWidget);
      expect(find.text('arena@instapay'), findsOneWidget);
      expect(find.byType(PaymentMethodSelectorRow), findsNothing);

      final submitBtn = tester
          .widgetList<AppButton>(find.byType(AppButton))
          .singleWhere(
            (b) => b.content.label == AppStrings.submitTransferProof.tr(),
          );
      expect(submitBtn.behavior.isEnabled, isTrue);

      await tester.ensureVisible(
        find.widgetWithText(AppButton, AppStrings.submitTransferProof.tr()),
      );
      await tester.tap(
        find.widgetWithText(AppButton, AppStrings.submitTransferProof.tr()),
      );
      await tester.pumpAndSettle();

      expect(find.byType(VodafoneCashBottomSheet), findsNothing);
      expect(cubit.state.status, CheckoutStatus.success);
      verify(
        () => bookingRepository.createBookingCheckout(
          holdToken: any(named: 'holdToken'),
          roomRequests: any(named: 'roomRequests'),
          extraItems: any(named: 'extraItems'),
          voucherCode: any(named: 'voucherCode'),
          paymentMethod: 'manual_transfer',
          senderWalletPhone: 'customer@instapay',
          receiptUrl: any(named: 'receiptUrl'),
          transactionReference: any(named: 'transactionReference'),
        ),
      ).called(1);
    },
  );

  testWidgets(
    'both-channels lounge defaults to vodafoneCash and switches on card and in sheet',
    (tester) async {
      final cubit = createRealCubit();
      addTearDown(cubit.close);
      final params = buildParams(
        walletNumber: '01099998888',
        instaPayAccount: 'arena@instapay',
      );

      await cubit.initCheckout(params, completedBookingsCount: 1);
      await pumpCheckoutHost(tester, cubit: cubit, params: params);

      expect(cubit.state.selectedMethod, PaymentMethod.vodafoneCash);
      expect(find.text(AppStrings.vodafoneCashOnly.tr()), findsOneWidget);
      expect(find.text(AppStrings.instaPay.tr()), findsOneWidget);

      await tester.tap(find.text(AppStrings.instaPay.tr()));
      await tester.pumpAndSettle();
      expect(cubit.state.selectedMethod, PaymentMethod.instaPay);

      await tester.tap(find.byType(AppButton));
      await tester.pumpAndSettle();

      expect(find.byType(PaymentMethodSelectorRow), findsOneWidget);
      expect(find.text('arena@instapay'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(PaymentMethodSelectorRow),
          matching: find.text('Vodafone Cash'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('01099998888'), findsOneWidget);
      expect(cubit.state.selectedMethod, PaymentMethod.vodafoneCash);
      await cubit.close();
    },
  );

  testWidgets(
    'lounge with neither transfer channel keeps pay enabled, opens sheet, and resolves support-settings fallback',
    (tester) async {
      final support = _MockSupportRemoteDataSource();
      when(() => support.getSupportSettings()).thenAnswer(
        (_) async => {
          'vodafone_cash_number': '01055556666',
          'instapay_account': 'support@instapay',
        },
      );
      sl.registerSingleton<SupportRemoteDataSource>(support);

      final cubit = createRealCubit();
      addTearDown(cubit.close);
      final params = buildParams(
        walletNumber: null,
        instaPayAccount: '',
        allowCashPayment: false,
      );

      await cubit.initCheckout(params, completedBookingsCount: 1);
      await pumpCheckoutHost(tester, cubit: cubit, params: params);

      expect(find.text(AppStrings.vodafoneCash.tr()), findsOneWidget);
      expect(
        find.text(AppStrings.transferUnavailableForLounge.tr()),
        findsNothing,
      );

      final payButton = tester.widget<AppButton>(find.byType(AppButton));
      expect(payButton.behavior.isEnabled, isTrue);

      await tester.tap(find.byType(AppButton));
      await tester.pumpAndSettle();

      expect(find.byType(VodafoneCashBottomSheet), findsOneWidget);
      expect(find.text('01055556666'), findsOneWidget);

      final vcSubmit = tester
          .widgetList<AppButton>(find.byType(AppButton))
          .singleWhere(
            (b) => b.content.label == AppStrings.submitTransferProof.tr(),
          );
      expect(vcSubmit.behavior.isEnabled, isTrue);

      await tester.tap(
        find.descendant(
          of: find.byType(PaymentMethodSelectorRow),
          matching: find.text('InstaPay'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('support@instapay'), findsOneWidget);
      final ipSubmit = tester
          .widgetList<AppButton>(find.byType(AppButton))
          .singleWhere(
            (b) => b.content.label == AppStrings.submitTransferProof.tr(),
          );
      expect(ipSubmit.behavior.isEnabled, isTrue);

      await cubit.close();
    },
  );

  testWidgets(
    'lounge with neither channel and empty support settings opens sheet with submit disabled',
    (tester) async {
      final support = _MockSupportRemoteDataSource();
      when(() => support.getSupportSettings()).thenAnswer((_) async => {});
      sl.registerSingleton<SupportRemoteDataSource>(support);

      final cubit = createRealCubit();
      addTearDown(cubit.close);
      final params = buildParams(
        walletNumber: null,
        instaPayAccount: '',
        allowCashPayment: false,
      );

      await cubit.initCheckout(params, completedBookingsCount: 1);
      await pumpCheckoutHost(tester, cubit: cubit, params: params);

      final payButton = tester.widget<AppButton>(find.byType(AppButton));
      expect(payButton.behavior.isEnabled, isTrue);

      await tester.tap(find.byType(AppButton));
      await tester.pumpAndSettle();

      expect(find.byType(VodafoneCashBottomSheet), findsOneWidget);
      expect(
        find.text(AppStrings.transferDestinationUnavailable.tr()),
        findsOneWidget,
      );

      final submitBtn = tester
          .widgetList<AppButton>(find.byType(AppButton))
          .singleWhere(
            (b) => b.content.label == AppStrings.submitTransferProof.tr(),
          );
      expect(submitBtn.behavior.isEnabled, isFalse);

      (submitBtn.behavior as TapBehavior).onTap?.call();
      await tester.pumpAndSettle();
      expect(find.byType(VodafoneCashBottomSheet), findsOneWidget);

      await cubit.close();
    },
  );

  testWidgets(
    'both-channels lounge: pick InstaPay, type handle, close and reopen sheet keeps InstaPay handle selected',
    (tester) async {
      final cubit = createRealCubit();
      addTearDown(cubit.close);
      final params = buildParams(
        walletNumber: '01099998888',
        instaPayAccount: 'arena@instapay',
      );

      await cubit.initCheckout(params, completedBookingsCount: 1);
      await pumpCheckoutHost(tester, cubit: cubit, params: params);

      // Initially opens on default Vodafone Cash
      await tester.tap(find.byType(AppButton));
      await tester.pumpAndSettle();
      expect(find.text('01099998888'), findsOneWidget);

      // Pick InstaPay inside sheet and type sender InstaPay handle
      await tester.tap(
        find.descendant(
          of: find.byType(PaymentMethodSelectorRow),
          matching: find.text('InstaPay'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('arena@instapay'), findsOneWidget);

      await tester.enterText(
        find.byType(TextFormField).first,
        'customer@instapay',
      );
      await tester.pumpAndSettle();
      expect(cubit.state.draftTransferMethod, 'InstaPay');
      expect(cubit.state.senderWalletNumber, 'customer@instapay');

      // Close sheet
      await tester.tap(find.byIcon(Icons.close).first);
      await tester.pumpAndSettle();
      expect(find.byType(VodafoneCashBottomSheet), findsNothing);

      // Reopen sheet (even via show() passing initialMethod: 'Vodafone Cash',
      // draftTransferMethod wins over widget.initialMethod)
      final hostContext = tester.element(find.byType(CheckoutBottomPayBar));
      unawaited(
        VodafoneCashBottomSheet.show(
          context: hostContext,
          amount: 20,
          loungeName: params.lounge.name,
          walletNumber: params.lounge.effectiveWalletNumber ?? '',
          instaPayAccount: params.lounge.effectiveInstapayHandle,
          initialMethod: 'Vodafone Cash',
          checkoutParams: params,
          onConfirm: (_, _, _, _) {},
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(VodafoneCashBottomSheet), findsOneWidget);
      expect(find.text(AppStrings.instaPayDetails.tr()), findsOneWidget);
      expect(find.text('arena@instapay'), findsOneWidget);
      expect(find.text('customer@instapay'), findsOneWidget);

      await cubit.close();
    },
  );

  testWidgets(
    'sheet shows method selector whenever selected channel has no number configured',
    (tester) async {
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
                  body: VodafoneCashBottomSheet(
                    amount: 50,
                    walletNumber: '01012345678',
                    instaPayAccount: null,
                    loungeName: 'One Channel Lounge',
                    initialMethod: 'InstaPay',
                    onConfirm: (_, _, _, _) {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(PaymentMethodSelectorRow), findsOneWidget);
      expect(
        find.text(AppStrings.transferDestinationUnavailable.tr()),
        findsOneWidget,
      );

      await tester.tap(
        find.descendant(
          of: find.byType(PaymentMethodSelectorRow),
          matching: find.text('Vodafone Cash'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('01012345678'), findsOneWidget);
      final submitBtn = tester
          .widgetList<AppButton>(find.byType(AppButton))
          .singleWhere(
            (b) => b.content.label == AppStrings.submitTransferProof.tr(),
          );
      expect(submitBtn.behavior.isEnabled, isTrue);
    },
  );
}
