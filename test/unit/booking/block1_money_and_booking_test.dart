import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:playspot/core/error/failures.dart';
import 'package:playspot/core/utils/booking_error_formatter.dart';
import 'package:playspot/core/utils/repository_helper.dart';
import 'package:playspot/core/utils/venue_time_converter.dart';
import 'package:playspot/features/booking/data/datasources/remote/booking_remote_data_source.dart';
import 'package:playspot/features/booking/data/models/booking_params.dart';
import 'package:playspot/features/booking/data/repositories/booking_repository_impl.dart';
import 'package:playspot/features/booking/domain/entities/booking_price_quote.dart';
import 'package:playspot/features/booking/domain/repositories/booking_repository.dart';
import 'package:playspot/features/booking/domain/repositories/booking_waitlist_repository.dart';
import 'package:playspot/features/booking/domain/services/operational_slot_clock.dart';
import 'package:playspot/features/booking/domain/strategies/booking_slot_strategy.dart';
import 'package:playspot/features/booking/domain/usecases/join_booking_waitlist_usecase.dart';
import 'package:playspot/features/booking/presentation/booking_cubit.dart';
import 'package:playspot/features/checkout/domain/repositories/checkout_repository.dart';
import 'package:playspot/features/checkout/domain/usecases/get_checkout_bookings_count_usecase.dart';
import 'package:playspot/features/checkout/domain/usecases/manage_checkout_hold_usecase.dart';
import 'package:playspot/features/checkout/domain/usecases/quote_checkout_usecase.dart';
import 'package:playspot/features/checkout/domain/usecases/submit_checkout_usecase.dart';
import 'package:playspot/features/checkout/domain/usecases/watch_checkout_booking_usecase.dart';
import 'package:playspot/features/checkout/presentation/checkout_cubit.dart';
import 'package:playspot/features/checkout/presentation/checkout_state.dart';
import 'package:playspot/features/home/data/models/lounge_model.dart';
import 'package:playspot/features/lounge_details/data/models/room_model.dart';
import 'package:playspot/features/my_bookings/data/models/booking_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockBookingRemoteDataSource extends Mock
    implements BookingRemoteDataSource {}

class _MockBookingRepository extends Mock implements BookingRepository {}

class _MockBookingWaitlistRepository extends Mock
    implements BookingWaitlistRepository {}

class _MockCheckoutRepository extends Mock implements CheckoutRepository {}

class _MockRoomModel extends Mock implements RoomModel {}

class _MockSlotStrategy extends Mock implements BookingSlotStrategy {}

class _TestRepoHelper with RepositoryHelper {}

LoungeModel _lounge() => const LoungeModel(
  id: 'lounge-1',
  name: 'Arena',
  imageUrl: '',
  rating: 4.5,
  distance: 1.0,
  pricePerHour: 100,
  openingTime: '10:00',
  closingTime: '23:00',
  isOpen: true,
  allowCashPayment: true,
  walletNumber: '01012345678',
);

RoomModel _room() {
  final room = _MockRoomModel();
  when(() => room.id).thenReturn('room-1');
  when(() => room.hourlyRate).thenReturn(100);
  when(() => room.extraControllerPrice).thenReturn(20);
  return room;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group(
    'M-02 & M-03: realtime drop safety & transactionReference forwarding',
    () {
      test(
        'stream error after createdBookingId keeps CheckoutStatus.success, sets isRealtimeDisconnected, and forwards transactionReference',
        () async {
          final repo = _MockCheckoutRepository();
          final streamController = StreamController<BookingModel>.broadcast();
          addTearDown(streamController.close);

          when(
            () => repo.getTotalBookingsCount(),
          ).thenAnswer((_) async => const Right(1));
          when(
            () => repo.quoteBookingCheckout(
              holdToken: any(named: 'holdToken'),
              roomRequests: any(named: 'roomRequests'),
              extraItems: any(named: 'extraItems'),
              voucherCode: any(named: 'voucherCode'),
            ),
          ).thenAnswer(
            (_) async => const Right({
              'final_total': 100.0,
              'original_total': 100.0,
              'promo_discount_total': 0.0,
              'voucher_discount': 0.0,
            }),
          );
          when(
            () => repo.createBookingCheckout(
              holdToken: any(named: 'holdToken'),
              roomRequests: any(named: 'roomRequests'),
              extraItems: any(named: 'extraItems'),
              voucherCode: any(named: 'voucherCode'),
              paymentMethod: any(named: 'paymentMethod'),
              senderWalletPhone: any(named: 'senderWalletPhone'),
              transactionReference: any(named: 'transactionReference'),
            ),
          ).thenAnswer(
            (_) async => const Right({
              'success': true,
              'primary_booking_id': 'booking-paid-1',
              'booking_ids': ['booking-paid-1'],
              'quote': {'final_total': 100.0},
            }),
          );
          when(
            () => repo.watchBookingStatus('booking-paid-1'),
          ).thenAnswer((_) => streamController.stream);

          final cubit = CheckoutCubit(
            GetCheckoutBookingsCountUseCase(repo),
            QuoteCheckoutUseCase(repo),
            SubmitCheckoutUseCase(repo),
            ManageCheckoutHoldUseCase(repo),
            WatchCheckoutBookingUseCase(repo),
          );
          addTearDown(cubit.close);

          final room = _room();
          final params = CheckoutParams(
            lounge: _lounge(),
            rooms: [room],
            date: DateTime(2026, 12, 20),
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
            extraControllers: 0,
            holdToken: 'hold-1',
            holdExpiresAt: DateTime.now().add(const Duration(minutes: 10)),
          );

          await cubit.initCheckout(params, completedBookingsCount: 1);
          await cubit.processPayment(
            params,
            isArabic: false,
            paymentMethod: 'manual_transfer',
            senderWalletPhone: '01099887766',
            transactionReference: 'REF-12345',
          );

          expect(cubit.state.status, CheckoutStatus.success);
          expect(cubit.state.createdBookingId, 'booking-paid-1');
          expect(cubit.state.isRealtimeDisconnected, isFalse);

          // M-03: verify transactionReference was forwarded
          verify(
            () => repo.createBookingCheckout(
              holdToken: 'hold-1',
              roomRequests: any(named: 'roomRequests'),
              extraItems: any(named: 'extraItems'),
              voucherCode: any(named: 'voucherCode'),
              paymentMethod: 'manual_transfer',
              senderWalletPhone: '01099887766',
              transactionReference: 'REF-12345',
            ),
          ).called(1);

          // Push a realtime socket error after booking is created
          streamController.addError(Exception('WebSocket closed'));
          await Future<void>.delayed(Duration.zero);

          expect(cubit.state.status, CheckoutStatus.success);
          expect(cubit.state.createdBookingId, 'booking-paid-1');
          expect(cubit.state.isRealtimeDisconnected, isTrue);

          // Manual refresh clears the banner flag and re-subscribes
          cubit.refreshBookingStatus();
          expect(cubit.state.isRealtimeDisconnected, isFalse);
          expect(cubit.state.status, CheckoutStatus.success);
        },
      );
    },
  );

  group('M-06 & M-07: VenueTimeConverter & OperationalSlotClock', () {
    test(
      'UTC device and Cairo device produce identical slot list for a Cairo lounge',
      () {
        const clock = OperationalSlotClock();
        final instantUtc = DateTime.utc(2026, 6, 15, 12, 0);
        final instantLocal = instantUtc.toLocal();
        final selectedDate = DateTime(2026, 6, 15);

        final slotsFromUtc = clock.generateAvailableSlots(
          selectedDate: selectedDate,
          opensAt: '10:00',
          closesAt: '23:00',
          timeZone: 'Africa/Cairo',
          nowInstant: instantUtc,
        );
        final slotsFromLocal = clock.generateAvailableSlots(
          selectedDate: selectedDate,
          opensAt: '10:00',
          closesAt: '23:00',
          timeZone: 'Africa/Cairo',
          nowInstant: instantLocal,
        );

        expect(slotsFromUtc, equals(slotsFromLocal));
        // At 15:00 Cairo (12:00 UTC in summer EEST) + 5m cutoff -> first eligible slot is 15:15
        expect(slotsFromUtc.first, const TimeOfDay(hour: 15, minute: 15));
      },
    );

    test('Egypt DST edges (April spring-forward & October fall-back)', () {
      expect(
        VenueTimeConverter.isEgyptDstUtc(DateTime.utc(2026, 4, 23, 21, 59)),
        isFalse,
      );
      expect(
        VenueTimeConverter.isEgyptDstUtc(DateTime.utc(2026, 4, 23, 22, 0)),
        isTrue,
      );
      expect(
        VenueTimeConverter.venueWallClockToUtc(2026, 4, 24, 1, 30),
        DateTime.utc(2026, 4, 23, 22, 30),
      );

      expect(
        VenueTimeConverter.isEgyptDstUtc(DateTime.utc(2026, 10, 29, 20, 59)),
        isTrue,
      );
      expect(
        VenueTimeConverter.isEgyptDstUtc(DateTime.utc(2026, 10, 29, 21, 0)),
        isFalse,
      );
      expect(
        VenueTimeConverter.venueWallClockToUtc(2026, 10, 30, 0, 30),
        DateTime.utc(2026, 10, 29, 22, 30),
      );
    });
  });

  group(
    'M-09: price-change detection matches stable code, not message substring',
    () {
      test(
        'renamed server message with code P0409 still returns PriceChangedFailure',
        () async {
          final remote = _MockBookingRemoteDataSource();
          final repo = BookingRepositoryImpl(remote);

          when(
            () => remote.createBookingCheckout(
              holdToken: any(named: 'holdToken'),
              roomRequests: any(named: 'roomRequests'),
              extraItems: any(named: 'extraItems'),
              voucherCode: any(named: 'voucherCode'),
              paymentMethod: any(named: 'paymentMethod'),
              senderWalletPhone: any(named: 'senderWalletPhone'),
              receiptUrl: any(named: 'receiptUrl'),
              transactionReference: any(named: 'transactionReference'),
            ),
          ).thenThrow(
            const PostgrestException(
              code: 'P0409',
              message: 'TARIFF_SHIFTED_COMPLETELY_RENAMED',
              details:
                  '{"code":"CHECKOUT_PRICE_CHANGED","old_price":100,"new_price":140}',
            ),
          );

          final result = await repo.createBookingCheckout(
            holdToken: 'hold-1',
            roomRequests: const [],
            extraItems: const [],
            paymentMethod: 'cash',
          );

          expect(result.isLeft(), isTrue);
          result.fold((failure) {
            expect(failure, isA<PriceChangedFailure>());
            final pf = failure as PriceChangedFailure;
            expect(pf.oldPrice, 100.0);
            expect(pf.newPrice, 140.0);
          }, (_) => fail('Expected Left'));
        },
      );

      test(
        'unrelated error does NOT return PriceChangedFailure even if text mentions price',
        () async {
          final remote = _MockBookingRemoteDataSource();
          final repo = BookingRepositoryImpl(remote);

          when(
            () => remote.createBookingCheckout(
              holdToken: any(named: 'holdToken'),
              roomRequests: any(named: 'roomRequests'),
              extraItems: any(named: 'extraItems'),
              voucherCode: any(named: 'voucherCode'),
              paymentMethod: any(named: 'paymentMethod'),
              senderWalletPhone: any(named: 'senderWalletPhone'),
              receiptUrl: any(named: 'receiptUrl'),
              transactionReference: any(named: 'transactionReference'),
            ),
          ).thenThrow(
            const PostgrestException(
              code: '22023',
              message:
                  'PRICE_CHANGED mentioned in unrelated validation message',
            ),
          );

          final result = await repo.createBookingCheckout(
            holdToken: 'hold-1',
            roomRequests: const [],
            extraItems: const [],
            paymentMethod: 'cash',
          );

          expect(result.isLeft(), isTrue);
          result.fold((failure) {
            expect(failure, isNot(isA<PriceChangedFailure>()));
          }, (_) => fail('Expected Left'));
        },
      );
    },
  );

  group('M-10: BookingCubit releases holds on duration change and close()', () {
    test(
      'releases hold token before clearing on duration change and close()',
      () async {
        final bookingRepo = _MockBookingRepository();
        final waitlistRepo = _MockBookingWaitlistRepository();
        final slotStrategy = _MockSlotStrategy();

        when(
          () => slotStrategy.calculateBookedSlots(
            rawBookings: any(named: 'rawBookings'),
            roomId: any(named: 'roomId'),
            date: any(named: 'date'),
          ),
        ).thenReturn(const []);
        when(
          () => bookingRepo.getRoomBookingsForDate(
            any(),
            any(),
            roomId: any(named: 'roomId'),
          ),
        ).thenAnswer((_) async => const Right([]));
        when(
          () => bookingRepo.getRoomSlotsWithPrices(
            roomId: any(named: 'roomId'),
            date: any(named: 'date'),
          ),
        ).thenAnswer((_) async => const Right([]));
        when(
          () => bookingRepo.quoteBookingPrice(
            roomId: any(named: 'roomId'),
            date: any(named: 'date'),
            startTime: any(named: 'startTime'),
            endTime: any(named: 'endTime'),
            playMode: any(named: 'playMode'),
            extraControllers: any(named: 'extraControllers'),
            couponCode: any(named: 'couponCode'),
          ),
        ).thenAnswer(
          (_) async => const Right(
            BookingPriceQuote(
              segments: [],
              roomSubtotal: 100,
              extraControllersAmount: 0,
              discountAmount: 0,
              total: 100,
              hasPeak: false,
              pricingVersion: 1,
            ),
          ),
        );
        when(
          () => bookingRepo.releaseBookingHold(any()),
        ).thenAnswer((_) async => const Right(null));

        final cubit = BookingCubit(
          bookingRepo,
          slotStrategy,
          BookingDetailsParams(
            lounge: _lounge(),
            rooms: [_room()],
            extras: const [],
            selectedDate: DateTime(2026, 12, 20),
          ),
          joinWaitlist: JoinBookingWaitlistUseCase(waitlistRepo),
          waitlistRepository: waitlistRepo,
        );

        cubit.emit(cubit.state.copyWith(holdToken: 'hold-token-1'));
        cubit.setDurationMinutes(120);
        verify(() => bookingRepo.releaseBookingHold('hold-token-1')).called(1);
        expect(cubit.state.holdToken, isNull);

        cubit.emit(cubit.state.copyWith(holdToken: 'hold-token-2'));
        await cubit.close();
        verify(() => bookingRepo.releaseBookingHold('hold-token-2')).called(1);
      },
    );

    test(
      'M-06: selectStartTime compares venue wall-clock consistently across device timezones',
      () async {
        final bookingRepo = _MockBookingRepository();
        final waitlistRepo = _MockBookingWaitlistRepository();
        final slotStrategy = _MockSlotStrategy();

        when(
          () => slotStrategy.calculateBookedSlots(
            rawBookings: any(named: 'rawBookings'),
            roomId: any(named: 'roomId'),
            date: any(named: 'date'),
          ),
        ).thenReturn(const []);
        when(
          () => bookingRepo.getRoomBookingsForDate(
            any(),
            any(),
            roomId: any(named: 'roomId'),
          ),
        ).thenAnswer((_) async => const Right([]));
        when(
          () => bookingRepo.getRoomSlotsWithPrices(
            roomId: any(named: 'roomId'),
            date: any(named: 'date'),
          ),
        ).thenAnswer((_) async => const Right([]));
        when(
          () => bookingRepo.quoteBookingPrice(
            roomId: any(named: 'roomId'),
            date: any(named: 'date'),
            startTime: any(named: 'startTime'),
            endTime: any(named: 'endTime'),
            playMode: any(named: 'playMode'),
            extraControllers: any(named: 'extraControllers'),
            couponCode: any(named: 'couponCode'),
          ),
        ).thenAnswer(
          (_) async => const Right(
            BookingPriceQuote(
              segments: [],
              roomSubtotal: 100,
              extraControllersAmount: 0,
              discountAmount: 0,
              total: 100,
              hasPeak: false,
              pricingVersion: 1,
            ),
          ),
        );

        // Instant is 12:00 UTC on 2026-12-20 (winter Cairo UTC+2 => 14:00 venue time).
        // Even when the device is in UTC+2 (or UTC-5 / UTC+0), 14:15 venue time is
        // 15 minutes ahead of venue now and must be selectable, while 14:00 is too close.
        final cubit = BookingCubit(
          bookingRepo,
          slotStrategy,
          BookingDetailsParams(
            lounge: _lounge(),
            rooms: [_room()],
            extras: const [],
            selectedDate: DateTime(2026, 12, 20),
          ),
          joinWaitlist: JoinBookingWaitlistUseCase(waitlistRepo),
          waitlistRepository: waitlistRepo,
          nowProvider: () => DateTime.utc(2026, 12, 20, 12, 0),
        );

        cubit.selectStartTime(const TimeOfDay(hour: 14, minute: 0));
        expect(cubit.state.startTime, isNull);

        cubit.selectStartTime(const TimeOfDay(hour: 14, minute: 15));
        expect(cubit.state.startTime, const TimeOfDay(hour: 14, minute: 15));

        await cubit.close();

        // Summer DST (Cairo UTC+3): 11:00 UTC => 14:00 venue time.
        final dstCubit = BookingCubit(
          bookingRepo,
          slotStrategy,
          BookingDetailsParams(
            lounge: _lounge(),
            rooms: [_room()],
            extras: const [],
            selectedDate: DateTime(2026, 7, 15),
          ),
          joinWaitlist: JoinBookingWaitlistUseCase(waitlistRepo),
          waitlistRepository: waitlistRepo,
          nowProvider: () => DateTime.utc(2026, 7, 15, 11, 0),
        );

        dstCubit.selectStartTime(const TimeOfDay(hour: 14, minute: 0));
        expect(dstCubit.state.startTime, isNull);

        dstCubit.selectStartTime(const TimeOfDay(hour: 14, minute: 15));
        expect(dstCubit.state.startTime, const TimeOfDay(hour: 14, minute: 15));

        await dstCubit.close();
      },
    );
  });

  group(
    'M-11, M-14, M-15: CheckoutState errorMessage, duplicate-key constraint, deposit error',
    () {
      test(
        'M-11: CheckoutState.copyWith preserves errorMessage unless clearErrorMessage is true',
        () {
          const s1 = CheckoutState(
            status: CheckoutStatus.failure,
            errorMessage: 'Some error',
          );
          final s2 = s1.copyWith(isHoldExpired: true);
          expect(s2.errorMessage, 'Some error');
          final s3 = s2.copyWith(clearErrorMessage: true);
          expect(s3.errorMessage, isNull);
        },
      );

      test(
        'M-14: RepositoryHelper matches unique_user_booking_review, not generic booking word',
        () async {
          final helper = _TestRepoHelper();
          final reviewDup = await helper.callRepository<void>(
            () => throw const PostgrestException(
              code: '23505',
              message:
                  'duplicate key value violates unique constraint "unique_user_booking_review"',
            ),
          );
          reviewDup.fold(
            (f) => expect(f.message, contains('review for this session')),
            (_) => fail('Expected Left'),
          );

          final bookingDup = await helper.callRepository<void>(
            () => throw const PostgrestException(
              code: '23505',
              message:
                  'duplicate key value violates unique constraint "bookings_external_ref_key"',
            ),
          );
          bookingDup.fold(
            (f) => expect(f.message, 'This record already exists.'),
            (_) => fail('Expected Left'),
          );
        },
      );

      test(
        'M-15 & M-05: booking_error_formatter maps DEPOSIT_REQUIRES_MANUAL_TRANSFER and BOOKING_START_IN_PAST',
        () {
          expect(
            getBookingErrorMessage('DEPOSIT_REQUIRES_MANUAL_TRANSFER', true),
            contains('deposit'),
          );
          expect(
            getBookingErrorMessage('DEPOSIT_REQUIRES_MANUAL_TRANSFER', false),
            contains('عربون'),
          );
          expect(
            getBookingErrorMessage('BOOKING_START_IN_PAST', true),
            contains('passed'),
          );
          expect(
            getBookingErrorMessage('BOOKING_START_IN_PAST', false),
            contains('فات'),
          );
        },
      );
    },
  );
}
