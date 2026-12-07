import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:playspot/features/active_session/data/models/active_session_model.dart';
import 'package:playspot/features/active_session/data/models/canteen_menu_data_model.dart';
import 'package:playspot/features/active_session/domain/entities/active_session.dart';
import 'package:playspot/features/active_session/domain/repositories/active_session_repository.dart';
import 'package:playspot/features/active_session/domain/usecases/get_active_session_usecase.dart';
import 'package:playspot/features/active_session/domain/usecases/get_canteen_menu_usecase.dart';
import 'package:playspot/features/active_session/domain/usecases/get_upsell_suggestions_usecase.dart';
import 'package:playspot/features/active_session/domain/usecases/place_session_order_usecase.dart';
import 'package:playspot/features/active_session/domain/usecases/record_upsell_event_usecase.dart';
import 'package:playspot/features/active_session/domain/usecases/request_session_extension_usecase.dart';
import 'package:playspot/features/active_session/domain/usecases/request_staff_assistance_usecase.dart';
import 'package:playspot/features/active_session/domain/usecases/stream_active_session_usecase.dart';
import 'package:playspot/features/active_session/domain/usecases/submit_lounge_review_usecase.dart';
import 'package:playspot/features/active_session/domain/usecases/watch_user_active_session_usecase.dart';
import 'package:playspot/features/active_session/presentation/active_session_cubit.dart';

class _MockActiveSessionRepository extends Mock
    implements ActiveSessionRepository {}

void main() {
  group('S-03: Canteen orders are not double-counted when both lists arrive', () {
    test(
      'feeding both booking_items and canteen_orders produces phone grandTotal equal to server total_price',
      () {
        final model = ActiveSessionModel.fromJson({
          'id': 'booking-s03',
          'lounge_id': 'lounge-1',
          'status': 'in_progress',
          'date': '2026-12-07',
          'start_time': '14:00:00',
          'end_time': '15:00:00',
          'duration_minutes': 60,
          'room_price': 100.0,
          'addons_price': 30.0,
          'total_price': 130.0,
          'lounges': {'name': 'Arena', 'timezone': 'Africa/Cairo'},
          'rooms': {'name': 'Room 1'},
          'items': [
            {
              'id': 'bi-1',
              'extra_id': 'extra-pepsi',
              'name': 'Pepsi',
              'quantity': 1,
              'unit_price': 30.0,
              'total_price': 30.0,
              'status': 'confirmed',
            },
          ],
          'canteen_orders': [
            {
              'id': 'co-1',
              'status': 'confirmed',
              'total_price': 30.0,
              'items': [
                {
                  'extra_id': 'extra-pepsi',
                  'name': 'Pepsi',
                  'quantity': 1,
                  'unit_price': 30.0,
                  'total_price': 30.0,
                },
              ],
            },
          ],
        });

        expect(model.orders, hasLength(1));
        expect(model.ordersTotal, 30.0);
        expect(model.grandTotal, 130.0);
      },
    );
  });

  group('S-04: Countdown uses actual_start_time and server_now_utc', () {
    test(
      'session started 15m late with device clock 10m fast reports exact server remaining time',
      () {
        // Scheduled 14:00-15:00 UTC, actually started at 14:15 UTC (15m late) for 60m => ends 15:15 UTC.
        // Server time at fetch: 14:30 UTC (45m remaining).
        // Device clock at fetch: 14:40 UTC (10m fast).
        final deviceFetchNow = DateTime.utc(2026, 12, 7, 14, 40);
        final model = ActiveSessionModel.fromJson({
          'id': 'booking-s04',
          'lounge_id': 'lounge-1',
          'status': 'in_progress',
          'date': '2026-12-07',
          'start_time': '16:00:00',
          'end_time': '17:00:00',
          'duration_minutes': 60,
          'room_price': 100.0,
          'total_price': 100.0,
          'actual_start_time': '2026-12-07T14:15:00Z',
          'server_now_utc': '2026-12-07T14:30:00Z',
          '_fetched_at_utc': deviceFetchNow,
          'lounges': {'name': 'Arena', 'timezone': 'Africa/Cairo'},
          'rooms': {'name': 'Room 1'},
        });

        // 2 minutes later on the fast device clock (14:42 UTC => 14:32 UTC server time):
        // Remaining must be 43 minutes (15:15 - 14:32), not 18 minutes.
        final twoMinutesLaterOnFastDevice = deviceFetchNow.add(
          const Duration(minutes: 2),
        );
        expect(model.serverClockOffset, const Duration(minutes: -10));
        expect(model.remainingAt(twoMinutesLaterOnFastDevice).inMinutes, 43);
      },
    );
  });

  group('S-16: Extension cost uses server quote_booking_extension RPC', () {
    test('calculateExtensionCost returns server-quoted peak price', () async {
      final repo = _MockActiveSessionRepository();
      final session = ActiveSession(
        bookingId: 'booking-s16',
        loungeId: 'lounge-1',
        loungeName: 'Arena',
        roomName: 'Room 1',
        deviceName: 'PS5',
        startTime: DateTime.utc(2026, 12, 7, 14, 0),
        endTime: DateTime.utc(2026, 12, 7, 15, 0),
        basePrice: 100.0,
        status: 'in_progress',
      );

      when(
        () => repo.watchUserActiveSession(),
      ).thenAnswer((_) => const Stream<ActiveSession?>.empty());
      when(
        () => repo.streamActiveSession(any()),
      ).thenAnswer((_) => const Stream<ActiveSession>.empty());
      when(
        () => repo.getActiveSession(bookingId: any(named: 'bookingId')),
      ).thenAnswer((_) async => Right(session));
      when(
        () =>
            repo.getLoungeMenu(any(), forceRefresh: any(named: 'forceRefresh')),
      ).thenAnswer((_) async => const Right([]));
      when(
        () => repo.getCanteenMenu(any()),
      ).thenAnswer((_) async => const Right(CanteenMenuData()));
      when(
        () => repo.getUpsellSuggestions(any()),
      ).thenAnswer((_) async => const Right([]));
      when(
        () => repo.quoteExtension(
          bookingId: 'booking-s16',
          requestedMinutes: any(named: 'requestedMinutes'),
        ),
      ).thenAnswer((inv) async {
        final mins = inv.namedArguments[#requestedMinutes] as int;
        // Peak rate of 170 EGP/h => 30 mins = 85.0 (differs from basePrice-derived 50.0)
        return Right(mins == 30 ? 85.0 : mins * 2.0);
      });

      final cubit = ActiveSessionCubit(
        getActiveSessionUseCase: GetActiveSessionUseCase(repo),
        watchUserActiveSessionUseCase: WatchUserActiveSessionUseCase(repo),
        streamActiveSessionUseCase: StreamActiveSessionUseCase(repo),
        requestSessionExtensionUseCase: RequestSessionExtensionUseCase(repo),
        placeSessionOrderUseCase: PlaceSessionOrderUseCase(repo),
        getCanteenMenuUseCase: GetCanteenMenuUseCase(repo),
        getUpsellSuggestionsUseCase: GetUpsellSuggestionsUseCase(repo),
        recordUpsellEventUseCase: RecordUpsellEventUseCase(repo),
        requestStaffAssistanceUseCase: RequestStaffAssistanceUseCase(repo),
        submitLoungeReviewUseCase: SubmitLoungeReviewUseCase(repo),
      );

      await cubit.loadActiveSession(bookingId: 'booking-s16');
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(cubit.calculateExtensionCost(30), 85.0);
      await cubit.close();
    });
  });
}
