import 'package:dartz/dartz.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:playspot/core/cache/preference_manager.dart';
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
import 'package:playspot/features/home/data/models/lounge_model.dart';
import 'package:playspot/features/lounge_details/data/models/room_model.dart';
import 'package:playspot/features/profile/domain/repositories/profile_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockBookingRepository extends Mock implements BookingRepository {}

class _MockProfileRepository extends Mock implements ProfileRepository {}

class _MockPreferenceManager extends Mock implements PreferenceManager {}

class _MockStorageService extends Mock implements StorageService {}

class _MockRoomModel extends Mock implements RoomModel {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  late _MockBookingRepository bookingRepository;
  late _MockProfileRepository profileRepository;
  late _MockPreferenceManager preferenceManager;
  late _MockStorageService storageService;
  late CheckoutCubit cubit;

  setUp(() {
    bookingRepository = _MockBookingRepository();
    profileRepository = _MockProfileRepository();
    preferenceManager = _MockPreferenceManager();
    storageService = _MockStorageService();

    final repository = CheckoutRepositoryImpl(
      bookingRepository,
      profileRepository,
      preferenceManager,
      storageService,
    );
    cubit = CheckoutCubit(
      GetCheckoutBookingsCountUseCase(repository),
      QuoteCheckoutUseCase(repository),
      SubmitCheckoutUseCase(repository),
      ManageCheckoutHoldUseCase(repository),
      WatchCheckoutBookingUseCase(repository),
    );

    when(
      () => bookingRepository.quoteBookingCheckout(
        holdToken: any(named: 'holdToken'),
        roomRequests: any(named: 'roomRequests'),
        extraItems: any(named: 'extraItems'),
        voucherCode: any(named: 'voucherCode'),
      ),
    ).thenAnswer((_) async => const Right({'final_total': 100.0}));
    when(
      () => bookingRepository.releaseBookingHold(any()),
    ).thenAnswer((_) async => const Right(null));
  });

  tearDown(() async {
    await cubit.close();
  });

  CheckoutParams buildParams({
    required String? walletNumber,
    required String? instaPayAccount,
    bool allowCashPayment = true,
  }) {
    final room = _MockRoomModel();
    when(() => room.id).thenReturn('room-1');
    when(() => room.hourlyRate).thenReturn(100);
    when(() => room.extraControllerPrice).thenReturn(20);
    when(() => preferenceManager.userId()).thenReturn('user-1');

    return CheckoutParams(
      lounge: LoungeModel(
        id: 'lounge-1',
        name: 'Test Lounge',
        imageUrl: '',
        rating: 4.5,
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
      holdToken: 'hold-123',
      holdExpiresAt: DateTime.now().add(const Duration(minutes: 10)),
    );
  }

  test(
    'InstaPay-only lounge defaults to instaPay and blocks vodafoneCash',
    () async {
      final params = buildParams(
        walletNumber: null,
        instaPayAccount: 'arena@instapay',
        allowCashPayment: false,
      );

      await cubit.initCheckout(params, completedBookingsCount: 1);

      expect(cubit.state.selectedMethod, PaymentMethod.instaPay);
      expect(cubit.state.hasVodafoneCash, isFalse);
      expect(cubit.state.hasInstaPay, isTrue);

      cubit.selectPaymentMethod(PaymentMethod.vodafoneCash);
      expect(cubit.state.selectedMethod, PaymentMethod.instaPay);
    },
  );

  test(
    'Vodafone-Cash-only lounge defaults to vodafoneCash and blocks instaPay',
    () async {
      final params = buildParams(
        walletNumber: '01099998888',
        instaPayAccount: '   ',
        allowCashPayment: false,
      );

      await cubit.initCheckout(params, completedBookingsCount: 1);

      expect(cubit.state.selectedMethod, PaymentMethod.vodafoneCash);
      expect(cubit.state.hasVodafoneCash, isTrue);
      expect(cubit.state.hasInstaPay, isFalse);

      cubit.selectPaymentMethod(PaymentMethod.instaPay);
      expect(cubit.state.selectedMethod, PaymentMethod.vodafoneCash);
    },
  );

  test(
    'both-channels lounge defaults to vodafoneCash and switches cleanly',
    () async {
      final params = buildParams(
        walletNumber: '01099998888',
        instaPayAccount: 'arena@instapay',
        allowCashPayment: false,
      );

      await cubit.initCheckout(params, completedBookingsCount: 1);

      expect(cubit.state.selectedMethod, PaymentMethod.vodafoneCash);
      expect(cubit.state.hasVodafoneCash, isTrue);
      expect(cubit.state.hasInstaPay, isTrue);

      cubit.selectPaymentMethod(PaymentMethod.instaPay);
      expect(cubit.state.selectedMethod, PaymentMethod.instaPay);

      cubit.selectPaymentMethod(PaymentMethod.vodafoneCash);
      expect(cubit.state.selectedMethod, PaymentMethod.vodafoneCash);
    },
  );

  test(
    'neither-channel lounge keeps transfer reachable for support-settings fallback',
    () async {
      final cashParams = buildParams(
        walletNumber: '',
        instaPayAccount: null,
        allowCashPayment: true,
      );

      await cubit.initCheckout(cashParams, completedBookingsCount: 1);
      expect(cubit.state.hasAnyTransferChannel, isFalse);
      expect(cubit.state.selectedMethod, PaymentMethod.vodafoneCash);
      expect(cubit.state.isMethodSupported(PaymentMethod.vodafoneCash), isTrue);
      expect(cubit.state.isMethodSupported(PaymentMethod.instaPay), isFalse);

      cubit.selectPaymentMethod(PaymentMethod.cash);
      expect(cubit.state.selectedMethod, PaymentMethod.cash);
      cubit.selectPaymentMethod(PaymentMethod.vodafoneCash);
      expect(cubit.state.selectedMethod, PaymentMethod.vodafoneCash);

      final noCashParams = buildParams(
        walletNumber: null,
        instaPayAccount: null,
        allowCashPayment: false,
      );
      await cubit.initCheckout(noCashParams, completedBookingsCount: 1);
      expect(cubit.state.hasAnyTransferChannel, isFalse);
      expect(cubit.state.allowCashPayment, isFalse);
      expect(cubit.state.selectedMethod, PaymentMethod.vodafoneCash);
      expect(cubit.state.isMethodSupported(PaymentMethod.vodafoneCash), isTrue);
      expect(cubit.state.isMethodSupported(PaymentMethod.instaPay), isFalse);
    },
  );
}
