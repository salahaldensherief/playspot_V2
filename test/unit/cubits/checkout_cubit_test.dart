import 'dart:async';
import 'package:image_picker/image_picker.dart' show XFile;

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/core/cache/preference_manager.dart';
import 'package:playspot/core/error/failures.dart';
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
import 'package:playspot/features/lounge_details/data/models/room_model.dart';
import 'package:playspot/features/home/data/models/lounge_model.dart';
import 'package:playspot/features/my_bookings/data/models/booking_model.dart';
import 'package:playspot/features/profile/domain/repositories/profile_repository.dart';

class MockBookingRepository extends Mock implements BookingRepository {}

class MockProfileRepository extends Mock implements ProfileRepository {}

class MockPreferenceManager extends Mock implements PreferenceManager {}

class MockStorageService extends Mock implements StorageService {}

class MockCheckoutParams extends Mock implements CheckoutParams {}

class MockRoomModel extends Mock implements RoomModel {}

class MockLoungeModel extends Mock implements LoungeModel {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    registerFallbackValue(XFile('test-payment-proof.jpg'));
    registerFallbackValue(const Duration(minutes: 10));
    registerFallbackValue(DateTime(2026, 12, 6, 18, 0));
  });

  late MockBookingRepository bookingRepository;
  late MockProfileRepository profileRepository;
  late MockPreferenceManager preferenceManager;
  late MockStorageService storageService;
  late CheckoutCubit cubit;

  setUp(() {
    bookingRepository = MockBookingRepository();
    profileRepository = MockProfileRepository();
    preferenceManager = MockPreferenceManager();
    storageService = MockStorageService();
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
  });

  tearDown(() async {
    await cubit.close();
  });

  MockCheckoutParams validParams() {
    final params = MockCheckoutParams();
    final room = MockRoomModel();
    when(() => params.holdToken).thenReturn('hold-token');
    when(() => params.date).thenReturn(DateTime(2026, 12, 5));
    when(
      () => bookingRepository.findRecentUserBookingId(
        userId: any(named: 'userId'),
        roomId: any(named: 'roomId'),
        date: any(named: 'date'),
        window: any(named: 'window'),
      ),
    ).thenAnswer((_) async => const Right(null));
    when(() => params.roomActivityIds).thenReturn(const {});
    when(() => params.rooms).thenReturn([room]);
    when(() => params.roomsBreakdown).thenReturn(const []);
    when(() => params.playMode).thenReturn('single');
    when(() => params.extraControllers).thenReturn(0);
    when(() => params.addOns).thenReturn(const []);
    when(() => room.id).thenReturn('room-1');
    when(() => preferenceManager.userId()).thenReturn('user-1');
    return params;
  }

  test(
    'late voucher quote cannot overwrite the latest selected voucher',
    () async {
      final params = validParams();
      final lounge = MockLoungeModel();
      when(() => params.lounge).thenReturn(lounge);
      when(
        () => params.holdExpiresAt,
      ).thenReturn(DateTime.now().add(const Duration(minutes: 10)));
      when(() => lounge.allowCashPayment).thenReturn(true);
      when(() => lounge.requirePrepaidFirstTime).thenReturn(false);
      when(
        () => bookingRepository.releaseBookingHold(any()),
      ).thenAnswer((_) async => const Right(null));
      final first = Completer<Either<Failure, Map<String, dynamic>>>();
      final second = Completer<Either<Failure, Map<String, dynamic>>>();
      when(
        () => bookingRepository.quoteBookingCheckout(
          holdToken: any(named: 'holdToken'),
          roomRequests: any(named: 'roomRequests'),
          extraItems: any(named: 'extraItems'),
          voucherCode: any(named: 'voucherCode'),
        ),
      ).thenAnswer((invocation) {
        final voucher = invocation.namedArguments[#voucherCode];
        if (voucher == 'FIRST') return first.future;
        if (voucher == 'SECOND') return second.future;
        return Future.value(const Right({'final_total': 100}));
      });
      await cubit.initCheckout(params, completedBookingsCount: 1);
      final older = cubit.applyVoucher('FIRST');
      final newer = cubit.applyVoucher('SECOND');
      second.complete(
        const Right({'final_total': 80, 'voucher_code': 'SECOND'}),
      );
      await newer;
      first.complete(const Right({'final_total': 90, 'voucher_code': 'FIRST'}));
      await older;
      expect(cubit.state.selectedVoucher?['code'], 'SECOND');
      expect(cubit.state.serverFinalTotal, 80);
    },
  );

  test('unaccepted legacy price change cannot be blindly retried', () async {
    final params = validParams();
    var attempts = 0;
    when(
      () => bookingRepository.createBookingCheckout(
        holdToken: any(named: 'holdToken'),
        roomRequests: any(named: 'roomRequests'),
        extraItems: any(named: 'extraItems'),
        voucherCode: any(named: 'voucherCode'),
        paymentMethod: any(named: 'paymentMethod'),
        senderWalletPhone: any(named: 'senderWalletPhone'),
        receiptUrl: any(named: 'receiptUrl'),
      ),
    ).thenAnswer(
      (_) async => ++attempts == 1
          ? const Left(
              PriceChangedFailure(
                message: 'PRICE_CHANGED',
                oldPrice: 100,
                newPrice: 120,
              ),
            )
          : const Right({
              'primary_booking_id': 'booking-retry',
              'quote': {'final_total': 120},
            }),
    );
    when(
      () => bookingRepository.watchBookingStatus('booking-retry'),
    ).thenAnswer((_) => const Stream<BookingModel>.empty());
    await cubit.processPayment(params, paymentMethod: 'cash');
    expect(cubit.state.priceChangedFailure, isNotNull);
    await cubit.processPayment(params, paymentMethod: 'cash');
    expect(attempts, 1);
    expect(cubit.state.createdBookingId, isNull);
    expect(cubit.state.priceChangedFailure, isNotNull);
  });

  test(
    'closing during proof upload does not emit or subscribe afterwards',
    () async {
      final params = validParams();
      final upload = Completer<String?>();
      when(
        () => bookingRepository.createBookingCheckout(
          holdToken: any(named: 'holdToken'),
          roomRequests: any(named: 'roomRequests'),
          extraItems: any(named: 'extraItems'),
          voucherCode: any(named: 'voucherCode'),
          paymentMethod: any(named: 'paymentMethod'),
          senderWalletPhone: any(named: 'senderWalletPhone'),
          receiptUrl: any(named: 'receiptUrl'),
        ),
      ).thenAnswer(
        (_) async => const Right({'primary_booking_id': 'booking-upload'}),
      );
      when(
        () => storageService.uploadPaymentProof(
          userId: any(named: 'userId'),
          bookingId: any(named: 'bookingId'),
          file: any(named: 'file'),
        ),
      ).thenAnswer((_) => upload.future);
      final payment = cubit.processPayment(
        params,
        receiptFile: XFile('receipt.jpg'),
        paymentMethod: 'manual_transfer',
      );
      await Future<void>.delayed(Duration.zero);
      await cubit.close();
      upload.complete(null);
      await payment;
      verifyNever(() => bookingRepository.watchBookingStatus(any()));
    },
  );

  test(
    'keeps checkout successful when payment proof upload fails after booking creation',
    () async {
      final params = MockCheckoutParams();
      when(() => params.roomActivityIds).thenReturn(const {});
      final room = MockRoomModel();
      final receipt = XFile('receipt.jpg');

      when(() => params.holdToken).thenReturn('hold-token');
      when(() => params.date).thenReturn(DateTime(2026, 12, 5));
      when(
        () => bookingRepository.findRecentUserBookingId(
          userId: any(named: 'userId'),
          roomId: any(named: 'roomId'),
          date: any(named: 'date'),
          window: any(named: 'window'),
        ),
      ).thenAnswer((_) async => const Right(null));
      when(() => params.rooms).thenReturn([room]);
      when(() => params.roomsBreakdown).thenReturn(const []);
      when(() => params.playMode).thenReturn('single');
      when(() => params.extraControllers).thenReturn(0);
      when(() => params.addOns).thenReturn(const []);
      when(() => room.id).thenReturn('room-1');
      when(() => preferenceManager.userId()).thenReturn('user-1');
      when(
        () => bookingRepository.createBookingCheckout(
          holdToken: any(named: 'holdToken'),
          roomRequests: any(named: 'roomRequests'),
          extraItems: any(named: 'extraItems'),
          voucherCode: any(named: 'voucherCode'),
          paymentMethod: any(named: 'paymentMethod'),
          senderWalletPhone: any(named: 'senderWalletPhone'),
          receiptUrl: any(named: 'receiptUrl'),
        ),
      ).thenAnswer(
        (_) async => const Right({
          'primary_booking_id': 'booking-1',
          'quote': <String, dynamic>{'final_total': 100},
        }),
      );
      when(
        () => storageService.uploadPaymentProof(
          userId: any(named: 'userId'),
          bookingId: any(named: 'bookingId'),
          file: any(named: 'file'),
        ),
      ).thenAnswer((_) async => null);
      when(
        () => bookingRepository.watchBookingStatus('booking-1'),
      ).thenAnswer((_) => const Stream<BookingModel>.empty());

      await cubit.processPayment(
        params,
        receiptFile: receipt,
        paymentMethod: 'manual_transfer',
        senderAccount: '01012345678',
      );

      expect(cubit.state.status, CheckoutStatus.success);
      expect(cubit.state.createdBookingId, 'booking-1');
      expect(cubit.state.paymentProofUploadFailed, isTrue);
      expect(cubit.state.paymentProofAttached, isFalse);
      verifyNever(
        () => bookingRepository.attachBookingReceipt(
          bookingId: any(named: 'bookingId'),
          receiptPath: any(named: 'receiptPath'),
        ),
      );
    },
  );

  test(
    'processPayment ignores concurrent invocation when already in loading state',
    () async {
      final params = MockCheckoutParams();
      when(() => params.roomActivityIds).thenReturn(const {});
      final room = MockRoomModel();
      when(() => params.holdToken).thenReturn('hold-token');
      when(() => params.date).thenReturn(DateTime(2026, 12, 5));
      when(
        () => bookingRepository.findRecentUserBookingId(
          userId: any(named: 'userId'),
          roomId: any(named: 'roomId'),
          date: any(named: 'date'),
          window: any(named: 'window'),
        ),
      ).thenAnswer((_) async => const Right(null));
      when(() => params.rooms).thenReturn([room]);
      when(() => params.roomsBreakdown).thenReturn(const []);
      when(() => params.playMode).thenReturn('single');
      when(() => params.extraControllers).thenReturn(0);
      when(() => params.addOns).thenReturn(const []);
      when(() => room.id).thenReturn('room-1');
      when(() => preferenceManager.userId()).thenReturn('user-1');

      when(
        () => bookingRepository.createBookingCheckout(
          holdToken: any(named: 'holdToken'),
          roomRequests: any(named: 'roomRequests'),
          extraItems: any(named: 'extraItems'),
          voucherCode: any(named: 'voucherCode'),
          paymentMethod: any(named: 'paymentMethod'),
          senderWalletPhone: any(named: 'senderWalletPhone'),
          receiptUrl: any(named: 'receiptUrl'),
        ),
      ).thenAnswer((_) async {
        await Future.delayed(const Duration(milliseconds: 50));
        return const Right({
          'primary_booking_id': 'booking-guard-1',
          'quote': <String, dynamic>{'final_total': 100},
        });
      });
      when(
        () => bookingRepository.watchBookingStatus('booking-guard-1'),
      ).thenAnswer((_) => const Stream<BookingModel>.empty());

      // Trigger two simultaneous payment calls
      final call1 = cubit.processPayment(params, paymentMethod: 'cash');
      final call2 = cubit.processPayment(params, paymentMethod: 'cash');

      await Future.wait([call1, call2]);

      // Exactly ONE createBookingCheckout call should be executed
      verify(
        () => bookingRepository.createBookingCheckout(
          holdToken: any(named: 'holdToken'),
          roomRequests: any(named: 'roomRequests'),
          extraItems: any(named: 'extraItems'),
          voucherCode: any(named: 'voucherCode'),
          paymentMethod: any(named: 'paymentMethod'),
          senderWalletPhone: any(named: 'senderWalletPhone'),
          receiptUrl: any(named: 'receiptUrl'),
        ),
      ).called(1);
    },
  );
  void stubCheckoutSuccess() {
    when(
      () => bookingRepository.createBookingCheckout(
        holdToken: any(named: 'holdToken'),
        roomRequests: any(named: 'roomRequests'),
        extraItems: any(named: 'extraItems'),
        voucherCode: any(named: 'voucherCode'),
        paymentMethod: any(named: 'paymentMethod'),
        senderWalletPhone: any(named: 'senderWalletPhone'),
        receiptUrl: any(named: 'receiptUrl'),
      ),
    ).thenAnswer((_) async => const Right({'primary_booking_id': 'created'}));
    when(
      () => bookingRepository.watchBookingStatus('created'),
    ).thenAnswer((_) => const Stream<BookingModel>.empty());
  }

  test(
    'proof copy is enabled only after successful storage AND backend attachment',
    () async {
      final params = validParams();
      stubCheckoutSuccess();
      when(
        () => storageService.uploadPaymentProof(
          userId: any(named: 'userId'),
          bookingId: any(named: 'bookingId'),
          file: any(named: 'file'),
        ),
      ).thenAnswer((_) async => 'synthetic/proof');
      when(
        () => bookingRepository.attachBookingReceipt(
          bookingId: 'created',
          receiptPath: 'synthetic/proof',
        ),
      ).thenAnswer((_) async => const Right(null));
      await cubit.processPayment(
        params,
        paymentMethod: 'manual_transfer',
        receiptFile: XFile('synthetic.jpg'),
      );
      expect(cubit.state.status, CheckoutStatus.success);
      expect(cubit.state.paymentProofAttached, isTrue);
      expect(cubit.state.paymentProofUploadFailed, isFalse);
    },
  );

  test(
    'explicit transfer confirmation overrides a changed cash selection',
    () async {
      final params = validParams();
      stubCheckoutSuccess();
      cubit.selectPaymentMethod(PaymentMethod.cash);
      await cubit.processPayment(
        params,
        paymentMethod: 'manual_transfer',
        senderAccount: 'fixture',
      );
      final calls = verify(
        () => bookingRepository.createBookingCheckout(
          holdToken: any(named: 'holdToken'),
          roomRequests: any(named: 'roomRequests'),
          extraItems: any(named: 'extraItems'),
          voucherCode: any(named: 'voucherCode'),
          paymentMethod: captureAny(named: 'paymentMethod'),
          senderWalletPhone: any(named: 'senderWalletPhone'),
          receiptUrl: any(named: 'receiptUrl'),
        ),
      ).captured;
      expect(calls.single, 'manual_transfer');
    },
  );

  test(
    'successful checkout cannot create another booking on repeated confirmation',
    () async {
      final params = validParams();
      stubCheckoutSuccess();
      await cubit.processPayment(params, paymentMethod: 'cash');
      await cubit.processPayment(params, paymentMethod: 'cash');
      verify(
        () => bookingRepository.createBookingCheckout(
          holdToken: any(named: 'holdToken'),
          roomRequests: any(named: 'roomRequests'),
          extraItems: any(named: 'extraItems'),
          voucherCode: any(named: 'voucherCode'),
          paymentMethod: any(named: 'paymentMethod'),
          senderWalletPhone: any(named: 'senderWalletPhone'),
          receiptUrl: any(named: 'receiptUrl'),
        ),
      ).called(1);
    },
  );

  test(
    'late quote from previous checkout is ignored while new profile check waits',
    () async {
      final first = validParams(), second = validParams();
      final lounge = MockLoungeModel();
      when(() => lounge.allowCashPayment).thenReturn(true);
      when(() => lounge.requirePrepaidFirstTime).thenReturn(false);
      for (final params in [first, second]) {
        when(() => params.lounge).thenReturn(lounge);
        when(
          () => params.holdExpiresAt,
        ).thenReturn(DateTime.now().add(const Duration(minutes: 10)));
      }
      when(() => second.holdToken).thenReturn('new-hold');
      when(
        () => bookingRepository.releaseBookingHold(any()),
      ).thenAnswer((_) async => const Right(null));
      final quote = Completer<Either<Failure, Map<String, dynamic>>>();
      when(
        () => bookingRepository.quoteBookingCheckout(
          holdToken: any(named: 'holdToken'),
          roomRequests: any(named: 'roomRequests'),
          extraItems: any(named: 'extraItems'),
          voucherCode: any(named: 'voucherCode'),
        ),
      ).thenAnswer(
        (invocation) => invocation.namedArguments[#holdToken] == 'hold-token'
            ? quote.future
            : Future.value(const Right({'final_total': 200})),
      );
      final profile = Completer<Either<Failure, int>>();
      when(
        () => profileRepository.getTotalBookingsCount(),
      ).thenAnswer((_) => profile.future);
      final oldInit = cubit.initCheckout(first, completedBookingsCount: 1);
      final newInit = cubit.initCheckout(second);
      quote.complete(const Right({'final_total': 100}));
      await oldInit;
      final staleTotal = cubit.state.serverFinalTotal;
      profile.complete(const Right(1));
      await newInit;
      expect(staleTotal, isNull);
      expect(cubit.state.serverFinalTotal, 200);
    },
  );
  test('expired hold release cannot clear a newer checkout hold', () async {
    final first = validParams(), second = validParams();
    final lounge = MockLoungeModel();
    when(() => lounge.allowCashPayment).thenReturn(true);
    when(() => lounge.requirePrepaidFirstTime).thenReturn(false);
    for (final params in [first, second]) {
      when(() => params.lounge).thenReturn(lounge);
    }
    when(
      () => first.holdExpiresAt,
    ).thenReturn(DateTime.now().add(const Duration(milliseconds: 1500)));
    when(
      () => second.holdExpiresAt,
    ).thenReturn(DateTime.now().add(const Duration(minutes: 10)));
    when(() => second.holdToken).thenReturn('replacement-hold');
    final release = Completer<Either<Failure, void>>();
    when(
      () => bookingRepository.releaseBookingHold('hold-token'),
    ).thenAnswer((_) => release.future);
    when(
      () => bookingRepository.releaseBookingHold('replacement-hold'),
    ).thenAnswer((_) async => const Right(null));
    when(
      () => bookingRepository.quoteBookingCheckout(
        holdToken: any(named: 'holdToken'),
        roomRequests: any(named: 'roomRequests'),
        extraItems: any(named: 'extraItems'),
        voucherCode: any(named: 'voucherCode'),
      ),
    ).thenAnswer((_) async => const Right({'final_total': 100}));
    await cubit.initCheckout(first, completedBookingsCount: 1);
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    verify(() => bookingRepository.releaseBookingHold('hold-token')).called(1);
    await cubit.initCheckout(second, completedBookingsCount: 1);
    release.complete(const Right(null));
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.holdToken, 'replacement-hold');
    expect(cubit.state.isHoldExpired, isFalse);
  });

  Future<MockCheckoutParams> activityCheckout({
    bool withActivity = true,
  }) async {
    final params = validParams();
    final lounge = MockLoungeModel();
    when(
      () => params.roomActivityIds,
    ).thenReturn(withActivity ? const {'room-1': 'cards'} : const {});
    when(() => params.lounge).thenReturn(lounge);
    when(
      () => params.holdExpiresAt,
    ).thenReturn(DateTime.now().add(const Duration(minutes: 10)));
    when(() => lounge.allowCashPayment).thenReturn(true);
    when(() => lounge.requirePrepaidFirstTime).thenReturn(false);
    when(
      () => bookingRepository.releaseBookingHold(any()),
    ).thenAnswer((_) async => const Right(null));
    return params;
  }

  for (final withActivity in [true, false]) {
    test(
      'accepted quote retries retain the same token; activity=$withActivity',
      () async {
        final params = await activityCheckout(withActivity: withActivity);
        final sent = <List<Map<String, dynamic>>>[];
        var calls = 0;
        when(
          () => bookingRepository.quoteBookingCheckout(
            holdToken: any(named: 'holdToken'),
            roomRequests: any(named: 'roomRequests'),
            extraItems: any(named: 'extraItems'),
            voucherCode: any(named: 'voucherCode'),
          ),
        ).thenAnswer(
          (_) async => const Right({
            'final_total': 60,
            'activity_quote_id': 'quote-60',
            'reservation_deposit': {'required': true, 'amount': 12},
          }),
        );
        when(
          () => bookingRepository.createBookingCheckout(
            holdToken: any(named: 'holdToken'),
            roomRequests: any(named: 'roomRequests'),
            extraItems: any(named: 'extraItems'),
            voucherCode: any(named: 'voucherCode'),
            paymentMethod: any(named: 'paymentMethod'),
            senderWalletPhone: any(named: 'senderWalletPhone'),
            receiptUrl: any(named: 'receiptUrl'),
          ),
        ).thenAnswer((i) async {
          sent.add(
            i.namedArguments[#roomRequests] as List<Map<String, dynamic>>,
          );
          return ++calls == 1
              ? const Left(NetworkFailure('lost response'))
              : const Right({
                  'primary_booking_id': 'existing',
                  'replayed': true,
                });
        });
        when(
          () => bookingRepository.watchBookingStatus('existing'),
        ).thenAnswer((_) => const Stream<BookingModel>.empty());
        await cubit.initCheckout(params, completedBookingsCount: 1);
        await cubit.processPayment(
          params,
          paymentMethod: 'manual_transfer',
          senderWalletPhone: '01000000000',
        );
        await cubit.processPayment(
          params,
          paymentMethod: 'manual_transfer',
          senderWalletPhone: '01000000000',
        );
        expect(sent.length, 2);
        expect(sent[0], sent[1]);
        expect(sent[0].single['activity_id'], withActivity ? 'cards' : isNull);
        expect(sent[0].single['activity_quote_id'], 'quote-60');
        expect(cubit.state.createdBookingId, 'existing');
      },
    );
    test(
      'postpay confirms without invented proof; activity=$withActivity',
      () async {
        final params = await activityCheckout(withActivity: withActivity);
        when(
          () => bookingRepository.quoteBookingCheckout(
            holdToken: any(named: 'holdToken'),
            roomRequests: any(named: 'roomRequests'),
            extraItems: any(named: 'extraItems'),
            voucherCode: any(named: 'voucherCode'),
          ),
        ).thenAnswer(
          (_) async => const Right({
            'final_total': 60,
            'activity_quote_id': 'postpay-quote',
            'payment_after_play_allowed': true,
            'reservation_deposit': {'required': false, 'amount': 0},
          }),
        );
        when(
          () => bookingRepository.createBookingCheckout(
            holdToken: any(named: 'holdToken'),
            roomRequests: any(named: 'roomRequests'),
            extraItems: any(named: 'extraItems'),
            voucherCode: any(named: 'voucherCode'),
            paymentMethod: any(named: 'paymentMethod'),
            senderWalletPhone: any(named: 'senderWalletPhone'),
            receiptUrl: any(named: 'receiptUrl'),
          ),
        ).thenAnswer((i) async {
          expect(i.namedArguments[#paymentMethod], 'manual_transfer');
          expect(i.namedArguments[#senderWalletPhone], isNull);
          expect(i.namedArguments[#receiptUrl], isNull);
          expect(
            (i.namedArguments[#roomRequests] as List)
                .single['activity_quote_id'],
            'postpay-quote',
          );
          return const Right({'primary_booking_id': 'postpay-booking'});
        });
        when(
          () => bookingRepository.watchBookingStatus('postpay-booking'),
        ).thenAnswer((_) => const Stream<BookingModel>.empty());
        await cubit.initCheckout(params, completedBookingsCount: 1);
        expect(cubit.state.serverPaymentAfterPlayAllowed, isTrue);
        await cubit.processPayment(params, paymentMethod: 'manual_transfer');
        expect(cubit.state.createdBookingId, 'postpay-booking');
      },
    );
    test(
      'stale quote requires explicit refreshed confirmation; activity=$withActivity',
      () async {
        final params = await activityCheckout(withActivity: withActivity);
        var quoteCalls = 0;
        var confirms = 0;
        final tokens = <dynamic>[];
        when(
          () => bookingRepository.quoteBookingCheckout(
            holdToken: any(named: 'holdToken'),
            roomRequests: any(named: 'roomRequests'),
            extraItems: any(named: 'extraItems'),
            voucherCode: any(named: 'voucherCode'),
          ),
        ).thenAnswer(
          (_) async => Right({
            'final_total': ++quoteCalls == 1 ? 60 : 80,
            'activity_quote_id': 'quote-$quoteCalls',
          }),
        );
        when(
          () => bookingRepository.createBookingCheckout(
            holdToken: any(named: 'holdToken'),
            roomRequests: any(named: 'roomRequests'),
            extraItems: any(named: 'extraItems'),
            voucherCode: any(named: 'voucherCode'),
            paymentMethod: any(named: 'paymentMethod'),
            senderWalletPhone: any(named: 'senderWalletPhone'),
            receiptUrl: any(named: 'receiptUrl'),
          ),
        ).thenAnswer((i) async {
          tokens.add(
            (i.namedArguments[#roomRequests] as List)
                .single['activity_quote_id'],
          );
          return ++confirms == 1
              ? const Left(
                  PriceChangedFailure(
                    message: 'CHECKOUT_PRICE_CHANGED',
                    oldPrice: 60,
                    newPrice: 80,
                  ),
                )
              : const Right({'primary_booking_id': 'new-price'});
        });
        when(
          () => bookingRepository.watchBookingStatus('new-price'),
        ).thenAnswer((_) => const Stream<BookingModel>.empty());
        await cubit.initCheckout(params, completedBookingsCount: 1);
        await cubit.processPayment(params, paymentMethod: 'cash');
        await cubit.processPayment(params, paymentMethod: 'cash');
        expect(confirms, 1);
        await cubit.retryServerQuote();
        expect(confirms, 1);
        expect(cubit.state.serverFinalTotal, 80);
        await cubit.processPayment(params, paymentMethod: 'cash');
        expect(tokens, ['quote-1', 'quote-2']);
        expect(cubit.state.createdBookingId, 'new-price');
      },
    );
  }

  group('H1 transfer hold extension and expiry recovery', () {
    MockCheckoutParams transferParams({DateTime? holdExpiresAt}) {
      final params = validParams();
      final lounge = MockLoungeModel();
      when(() => params.lounge).thenReturn(lounge);
      when(() => params.holdExpiresAt).thenReturn(
        holdExpiresAt ?? DateTime.now().add(const Duration(minutes: 10)),
      );
      when(
        () => params.effectiveStartAt,
      ).thenReturn(DateTime(2026, 12, 6, 20, 0));
      when(() => params.duration).thenReturn(60);
      when(() => lounge.allowCashPayment).thenReturn(true);
      when(() => lounge.requirePrepaidFirstTime).thenReturn(false);
      when(
        () => bookingRepository.releaseBookingHold(any()),
      ).thenAnswer((_) async => const Right(null));
      return params;
    }

    test(
      'hold valid: extends hold to 30 minutes on transfer open and submits cleanly',
      () async {
        final params = transferParams();
        final receipt = XFile('receipt-valid.jpg');
        when(
          () => bookingRepository.quoteBookingCheckout(
            holdToken: any(named: 'holdToken'),
            roomRequests: any(named: 'roomRequests'),
            extraItems: any(named: 'extraItems'),
            voucherCode: any(named: 'voucherCode'),
          ),
        ).thenAnswer((inv) async {
          final token = inv.namedArguments[#holdToken] as String;
          return Right({
            'final_total': 120,
            'activity_quote_id': 'quote-for-$token',
          });
        });
        when(
          () => bookingRepository.acquireBookingHold(
            roomIds: ['room-1'],
            startTime: DateTime(2026, 12, 6, 20, 0),
            endTime: DateTime(2026, 12, 6, 21, 0),
            holdMinutes: 30,
          ),
        ).thenAnswer(
          (_) async => Right({
            'success': true,
            'hold_token': 'extended-token-30m',
            'expires_at': DateTime.now()
                .add(const Duration(minutes: 30))
                .toIso8601String(),
          }),
        );
        when(
          () => bookingRepository.createBookingCheckout(
            holdToken: 'extended-token-30m',
            roomRequests: any(named: 'roomRequests'),
            extraItems: any(named: 'extraItems'),
            voucherCode: any(named: 'voucherCode'),
            paymentMethod: 'manual_transfer',
            senderWalletPhone: '01012345678',
            receiptUrl: any(named: 'receiptUrl'),
            transactionReference: any(named: 'transactionReference'),
          ),
        ).thenAnswer(
          (_) async => const Right({'primary_booking_id': 'booking-ok'}),
        );
        when(
          () => storageService.uploadPaymentProof(
            userId: 'user-1',
            bookingId: 'booking-ok',
            file: receipt,
          ),
        ).thenAnswer((_) async => 'proofs/user-1/booking-ok.jpg');
        when(
          () => bookingRepository.attachBookingReceipt(
            bookingId: 'booking-ok',
            receiptPath: 'proofs/user-1/booking-ok.jpg',
          ),
        ).thenAnswer((_) async => const Right(null));
        when(
          () => bookingRepository.watchBookingStatus('booking-ok'),
        ).thenAnswer((_) => const Stream<BookingModel>.empty());

        await cubit.initCheckout(params, completedBookingsCount: 1);
        await cubit.extendHoldForTransfer(params);

        expect(cubit.state.holdToken, 'extended-token-30m');
        expect(cubit.state.isHoldExpired, isFalse);
        expect(cubit.state.remainingSeconds, greaterThan(1700));

        await cubit.processPayment(
          params,
          paymentMethod: 'manual_transfer',
          receiptFile: receipt,
          senderAccount: '01012345678',
          transactionReference: 'TXN9847261',
        );

        expect(cubit.state.status, CheckoutStatus.success);
        expect(cubit.state.createdBookingId, 'booking-ok');
        expect(cubit.state.paymentProofAttached, isTrue);
      },
    );

    test(
      'hold expired then re-acquired: re-acquires hold on submit and completes booking',
      () async {
        final params = transferParams(
          holdExpiresAt: DateTime.now().add(const Duration(seconds: 1)),
        );
        final receipt = XFile('receipt-reacquired.jpg');
        when(
          () => bookingRepository.quoteBookingCheckout(
            holdToken: any(named: 'holdToken'),
            roomRequests: any(named: 'roomRequests'),
            extraItems: any(named: 'extraItems'),
            voucherCode: any(named: 'voucherCode'),
          ),
        ).thenAnswer((inv) async {
          final token = inv.namedArguments[#holdToken] as String;
          return Right({
            'final_total': 120,
            'activity_quote_id': 'quote-for-$token',
          });
        });
        when(
          () => bookingRepository.acquireBookingHold(
            roomIds: ['room-1'],
            startTime: DateTime(2026, 12, 6, 20, 0),
            endTime: DateTime(2026, 12, 6, 21, 0),
            holdMinutes: 30,
          ),
        ).thenAnswer(
          (_) async => Right({
            'success': true,
            'hold_token': 'reacquired-token',
            'expires_at': DateTime.now()
                .add(const Duration(minutes: 30))
                .toIso8601String(),
          }),
        );
        when(
          () => bookingRepository.createBookingCheckout(
            holdToken: 'reacquired-token',
            roomRequests: any(named: 'roomRequests'),
            extraItems: any(named: 'extraItems'),
            voucherCode: any(named: 'voucherCode'),
            paymentMethod: 'manual_transfer',
            senderWalletPhone: '01012345678',
            receiptUrl: any(named: 'receiptUrl'),
            transactionReference: any(named: 'transactionReference'),
          ),
        ).thenAnswer(
          (_) async =>
              const Right({'primary_booking_id': 'booking-reacquired'}),
        );
        when(
          () => storageService.uploadPaymentProof(
            userId: 'user-1',
            bookingId: 'booking-reacquired',
            file: receipt,
          ),
        ).thenAnswer((_) async => 'proofs/user-1/booking-reacquired.jpg');
        when(
          () => bookingRepository.attachBookingReceipt(
            bookingId: 'booking-reacquired',
            receiptPath: 'proofs/user-1/booking-reacquired.jpg',
          ),
        ).thenAnswer((_) async => const Right(null));
        when(
          () => bookingRepository.watchBookingStatus('booking-reacquired'),
        ).thenAnswer((_) => const Stream<BookingModel>.empty());

        await cubit.initCheckout(params, completedBookingsCount: 1);
        await Future<void>.delayed(const Duration(milliseconds: 1200));
        expect(cubit.state.isHoldExpired, isTrue);

        await cubit.processPayment(
          params,
          paymentMethod: 'manual_transfer',
          receiptFile: receipt,
          senderAccount: '01012345678',
          transactionReference: 'TXN9847261',
        );

        expect(cubit.state.status, CheckoutStatus.success);
        expect(cubit.state.createdBookingId, 'booking-reacquired');
        expect(cubit.state.isHoldExpired, isFalse);
        verify(
          () => bookingRepository.acquireBookingHold(
            roomIds: ['room-1'],
            startTime: DateTime(2026, 12, 6, 20, 0),
            endTime: DateTime(2026, 12, 6, 21, 0),
            holdMinutes: 30,
          ),
        ).called(1);
      },
    );

    test(
      'hold expired and slot taken: preserves reference and receipt and states slot was taken',
      () async {
        final params = transferParams(
          holdExpiresAt: DateTime.now().add(const Duration(seconds: 1)),
        );
        final receipt = XFile('receipt-slot-taken.jpg');
        when(
          () => bookingRepository.quoteBookingCheckout(
            holdToken: any(named: 'holdToken'),
            roomRequests: any(named: 'roomRequests'),
            extraItems: any(named: 'extraItems'),
            voucherCode: any(named: 'voucherCode'),
          ),
        ).thenAnswer((_) async => const Right({'final_total': 120}));
        when(
          () => bookingRepository.acquireBookingHold(
            roomIds: ['room-1'],
            startTime: DateTime(2026, 12, 6, 20, 0),
            endTime: DateTime(2026, 12, 6, 21, 0),
            holdMinutes: 30,
          ),
        ).thenAnswer(
          (_) async => const Right({
            'success': false,
            'error_code': 'SLOT_OVERLAP_CONFLICT',
            'message': 'Slot is already booked',
          }),
        );

        await cubit.initCheckout(params, completedBookingsCount: 1);
        await Future<void>.delayed(const Duration(milliseconds: 1200));
        expect(cubit.state.isHoldExpired, isTrue);

        await cubit.processPayment(
          params,
          paymentMethod: 'manual_transfer',
          receiptFile: receipt,
          senderAccount: '01012345678',
          transactionReference: 'TXN9847261',
        );

        expect(cubit.state.status, CheckoutStatus.failure);
        expect(cubit.state.isSlotTaken, isTrue);
        expect(cubit.state.createdBookingId, isNull);
        expect(cubit.state.senderWalletNumber, '01012345678');
        expect(cubit.state.transactionReference, 'TXN9847261');
        expect(cubit.state.pendingReceiptFile?.path, 'receipt-slot-taken.jpg');
        expect(
          cubit.state.errorMessage,
          isNot(equals(AppStrings.holdExpiredMessage)),
        );
        verifyNever(
          () => bookingRepository.createBookingCheckout(
            holdToken: any(named: 'holdToken'),
            roomRequests: any(named: 'roomRequests'),
            extraItems: any(named: 'extraItems'),
            voucherCode: any(named: 'voucherCode'),
            paymentMethod: any(named: 'paymentMethod'),
            senderWalletPhone: any(named: 'senderWalletPhone'),
            receiptUrl: any(named: 'receiptUrl'),
          ),
        );
      },
    );
  });

  test(
    'reconciles network failure when a recent booking exists for room and date',
    () async {
      final params = validParams();
      final lounge = MockLoungeModel();
      final targetDate = DateTime(2026, 12, 5);
      when(() => params.lounge).thenReturn(lounge);
      when(() => params.date).thenReturn(targetDate);
      when(
        () => params.holdExpiresAt,
      ).thenReturn(DateTime.now().add(const Duration(minutes: 10)));
      when(() => lounge.allowCashPayment).thenReturn(true);
      when(() => lounge.requirePrepaidFirstTime).thenReturn(false);
      when(
        () => bookingRepository.releaseBookingHold(any()),
      ).thenAnswer((_) async => const Right(null));
      when(
        () => bookingRepository.quoteBookingCheckout(
          holdToken: any(named: 'holdToken'),
          roomRequests: any(named: 'roomRequests'),
          extraItems: any(named: 'extraItems'),
          voucherCode: any(named: 'voucherCode'),
        ),
      ).thenAnswer((_) async => const Right({'final_total': 100}));
      when(
        () => bookingRepository.createBookingCheckout(
          holdToken: any(named: 'holdToken'),
          roomRequests: any(named: 'roomRequests'),
          extraItems: any(named: 'extraItems'),
          voucherCode: any(named: 'voucherCode'),
          paymentMethod: any(named: 'paymentMethod'),
          senderWalletPhone: any(named: 'senderWalletPhone'),
          receiptUrl: any(named: 'receiptUrl'),
        ),
      ).thenAnswer(
        (_) async => const Left(NetworkFailure('Connection dropped')),
      );
      when(
        () => bookingRepository.findRecentUserBookingId(
          userId: 'user-1',
          roomId: 'room-1',
          date: targetDate,
          window: any(named: 'window'),
        ),
      ).thenAnswer((_) async => const Right('reconciled-booking-1'));
      when(
        () => bookingRepository.watchBookingStatus('reconciled-booking-1'),
      ).thenAnswer((_) => const Stream<BookingModel>.empty());

      await cubit.initCheckout(params, completedBookingsCount: 1);
      await cubit.processPayment(params, paymentMethod: 'cash');

      expect(cubit.state.status, CheckoutStatus.success);
      expect(cubit.state.createdBookingId, 'reconciled-booking-1');
      expect(cubit.state.isReconciledPending, isTrue);
      verify(
        () => bookingRepository.watchBookingStatus('reconciled-booking-1'),
      ).called(1);
    },
  );

  test(
    'emits failure when network failure occurs and no recent booking exists',
    () async {
      final params = validParams();
      final lounge = MockLoungeModel();
      final targetDate = DateTime(2026, 12, 5);
      when(() => params.lounge).thenReturn(lounge);
      when(() => params.date).thenReturn(targetDate);
      when(
        () => params.holdExpiresAt,
      ).thenReturn(DateTime.now().add(const Duration(minutes: 10)));
      when(() => lounge.allowCashPayment).thenReturn(true);
      when(() => lounge.requirePrepaidFirstTime).thenReturn(false);
      when(
        () => bookingRepository.releaseBookingHold(any()),
      ).thenAnswer((_) async => const Right(null));
      when(
        () => bookingRepository.quoteBookingCheckout(
          holdToken: any(named: 'holdToken'),
          roomRequests: any(named: 'roomRequests'),
          extraItems: any(named: 'extraItems'),
          voucherCode: any(named: 'voucherCode'),
        ),
      ).thenAnswer((_) async => const Right({'final_total': 100}));
      when(
        () => bookingRepository.createBookingCheckout(
          holdToken: any(named: 'holdToken'),
          roomRequests: any(named: 'roomRequests'),
          extraItems: any(named: 'extraItems'),
          voucherCode: any(named: 'voucherCode'),
          paymentMethod: any(named: 'paymentMethod'),
          senderWalletPhone: any(named: 'senderWalletPhone'),
          receiptUrl: any(named: 'receiptUrl'),
        ),
      ).thenAnswer(
        (_) async => const Left(NetworkFailure('Connection dropped')),
      );
      when(
        () => bookingRepository.findRecentUserBookingId(
          userId: 'user-1',
          roomId: 'room-1',
          date: targetDate,
          window: any(named: 'window'),
        ),
      ).thenAnswer((_) async => const Right(null));

      await cubit.initCheckout(params, completedBookingsCount: 1);
      await cubit.processPayment(params, paymentMethod: 'cash');

      expect(cubit.state.status, CheckoutStatus.failure);
      expect(cubit.state.createdBookingId, isNull);
      expect(cubit.state.isReconciledPending, isFalse);
      expect(cubit.state.errorMessage, 'Connection dropped');
    },
  );
}
