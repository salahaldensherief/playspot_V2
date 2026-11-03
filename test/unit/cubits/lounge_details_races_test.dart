import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:playspot/core/error/failures.dart';
import 'package:playspot/features/booking/domain/repositories/booking_repository.dart';
import 'package:playspot/features/home/data/models/lounge_model.dart';
import 'package:playspot/features/lounge_details/data/models/room_model.dart';
import 'package:playspot/features/lounge_details/data/models/review_model.dart';
import 'package:playspot/features/lounge_details/domain/entities/lounge_operating_status.dart';
import 'package:playspot/features/lounge_details/domain/repositories/lounge_details_repository.dart';
import 'package:playspot/features/lounge_details/presentation/lounge_details/lounge_details_cubit.dart';
import 'package:playspot/features/lounge_details/presentation/lounge_details/lounge_details_state.dart';
import 'package:playspot/features/lounge_details/presentation/lounge_details/lounge_booking_selection.dart';
import 'package:playspot/features/lounge_details/presentation/lounge_details/room_card_presentation.dart';
import 'package:playspot/features/tournaments/domain/usecases/get_tournaments_usecase.dart';

import '../../support/mock_home_repository.dart';

class _Details extends Mock implements LoungeDetailsRepository {}

class _Bookings extends Mock implements BookingRepository {}

class _Tournaments extends Mock implements GetTournamentsUseCase {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => registerFallbackValue(DateTime(2026)));
  late _Details details;
  late _Bookings bookings;
  late LoungeDetailsCubit cubit;
  setUp(() {
    details = _Details();
    bookings = _Bookings();
    final tournaments = _Tournaments();
    when(
      () => tournaments(loungeId: any(named: 'loungeId')),
    ).thenAnswer((_) async => const Right([]));
    for (final id in ['a', 'b']) {
      when(
        () => details.getRoomsByLoungeId(id, forceRefresh: false),
      ).thenAnswer(
        (_) async => Right([
          RoomModel.fromJson({'id': '$id-room', 'lounge_id': id}),
        ]),
      );
      when(
        () => details.getExtras(id),
      ).thenAnswer((_) async => const Right([]));
      when(
        () => details.getLoungeCategories(id),
      ).thenAnswer((_) async => const Right([]));
      when(
        () => details.getLoungeReviews(id),
      ).thenAnswer((_) async => const Right([]));
      when(() => details.getLoungeOperatingStatus(id)).thenAnswer(
        (_) async => const Right(
          LoungeOperatingStatus(status: 'open', canBookOnline: true),
        ),
      );
      when(
        () => bookings.getRoomBookingsForDate(id, any()),
      ).thenAnswer((_) async => const Right([]));
    }
    cubit = LoungeDetailsCubit(
      details,
      MockHomeRepository(),
      bookings,
      tournaments,
    );
    addTearDown(cubit.close);
  });
  Future<void> ready(String id) async {
    cubit.init(LoungeModel.fromJson({'id': id}));
    await cubit.stream.firstWhere(
      (s) => s.status == LoungeDetailsStatus.success && s.lounge?.id == id,
    );
  }

  test(
    'discovery category reaches canonical room lookup and survives refresh',
    () async {
      final room = RoomModel.fromJson({
        'id': 'cards-room',
        'activity_pricing': {
          'activities': [
            {
              'activity_id': 'cards',
              'name': 'Cards',
              'base_hourly_rate_single': 60,
            },
          ],
        },
      });
      when(
        () => details.getRoomsByLoungeId(
          'a',
          forceRefresh: false,
          categoryId: 'cards',
        ),
      ).thenAnswer((_) async => Right([room]));
      cubit.init(
        LoungeModel.fromJson({
          'id': 'a',
          'discovery_activity_ids': ['cards'],
        }),
      );
      await cubit.stream.firstWhere(
        (s) => s.status == LoungeDetailsStatus.success,
      );
      expect(cubit.state.selectedCategory, 'cards');
      expect(cubit.state.filteredRooms.single.id, 'cards-room');
      await cubit.getLoungeDetails('a');
      verify(
        () => details.getRoomsByLoungeId(
          'a',
          forceRefresh: false,
          categoryId: 'cards',
        ),
      ).called(2);
    },
  );

  test(
    'explicit All exits multi-activity discovery and clears stale room selection',
    () async {
      cubit.init(
        LoungeModel.fromJson({
          'id': 'a',
          'discovery_activity_ids': ['cards', 'game'],
        }),
      );
      await cubit.stream.firstWhere(
        (s) => s.status == LoungeDetailsStatus.success,
      );
      expect(cubit.state.rooms, isEmpty);
      cubit.toggleRoomSelection('stale');
      when(() => details.getRoomsByLoungeId('a', categoryId: '')).thenAnswer(
        (_) async => Right([
          RoomModel.fromJson({'id': 'legacy'}),
        ]),
      );
      cubit.setCategory('');
      await cubit.stream.firstWhere(
        (s) =>
            s.status == LoungeDetailsStatus.success &&
            s.discoverySelectionCleared,
      );
      expect(cubit.state.filteredRooms.single.id, 'legacy');
      expect(cubit.state.selectedRoomIds, isEmpty);
    },
  );

  test('late category response cannot replace the latest category', () async {
    await ready('a');
    final first = Completer<Either<Failure, List<RoomModel>>>();
    final second = Completer<Either<Failure, List<RoomModel>>>();
    when(
      () => details.getRoomsByLoungeId('a', categoryId: 'ps5'),
    ).thenAnswer((_) => first.future);
    when(
      () => details.getRoomsByLoungeId('a', categoryId: 'vr'),
    ).thenAnswer((_) => second.future);
    cubit.setCategory('ps5');
    cubit.setCategory('vr');
    second.complete(
      Right([
        RoomModel.fromJson({'id': 'vr-room'}),
      ]),
    );
    await Future<void>.delayed(Duration.zero);
    first.complete(
      Right([
        RoomModel.fromJson({'id': 'ps5-room'}),
      ]),
    );
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.selectedCategory, 'vr');
    expect(cubit.state.rooms.single.id, 'vr-room');
  });

  test('category response from a previous lounge is ignored', () async {
    await ready('a');
    final pending = Completer<Either<Failure, List<RoomModel>>>();
    when(
      () => details.getRoomsByLoungeId('a', categoryId: 'ps5'),
    ).thenAnswer((_) => pending.future);
    cubit.setCategory('ps5');
    await ready('b');
    pending.complete(
      Right([
        RoomModel.fromJson({'id': 'a-ps5-room'}),
      ]),
    );
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.lounge?.id, 'b');
    expect(cubit.state.rooms.single.id, 'b-room');
  });

  test('late room/status response cannot overwrite another lounge', () async {
    final pending = Completer<Either<Failure, List<RoomModel>>>();
    when(
      () => details.getRoomsByLoungeId('a', forceRefresh: false),
    ).thenAnswer((_) => pending.future);
    cubit.init(LoungeModel.fromJson({'id': 'a'}));
    await ready('b');
    pending.complete(
      Right([
        RoomModel.fromJson({'id': 'a-room'}),
      ]),
    );
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.lounge?.id, 'b');
    expect(cubit.state.rooms.single.id, 'b-room');
  });
  test('late booking response cannot republish the previous lounge', () async {
    final pending = Completer<Either<Failure, List<Map<String, dynamic>>>>();
    when(
      () => bookings.getRoomBookingsForDate('a', any()),
    ).thenAnswer((_) => pending.future);
    cubit.init(LoungeModel.fromJson({'id': 'a'}));
    await Future<void>.delayed(Duration.zero);
    await ready('b');
    pending.complete(const Right([]));
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.lounge?.id, 'b');
    expect(cubit.state.rooms.single.id, 'b-room');
  });
  test(
    'failed operating status keeps browsing but denies online booking',
    () async {
      when(
        () => details.getLoungeOperatingStatus('a'),
      ).thenAnswer((_) async => const Left(ServerFailure('PGRST202')));
      await ready('a');
      expect(cubit.state.rooms, isNotEmpty);
      expect(cubit.state.operatingStatus?.status, 'unavailable');
      expect(cubit.state.operatingStatus?.canBookOnline, isFalse);
    },
  );
  test(
    'booking-date failure retains fresh operating status and venue phone',
    () async {
      when(() => details.getLoungeOperatingStatus('a')).thenAnswer(
        (_) async => const Right(
          LoungeOperatingStatus(
            status: 'technical_issue',
            canBookOnline: false,
            contactPhone: '01012345678',
          ),
        ),
      );
      when(
        () => bookings.getRoomBookingsForDate('a', any()),
      ).thenAnswer((_) async => const Left(ServerFailure('offline')));
      await ready('a');
      expect(cubit.state.operatingStatus?.status, 'technical_issue');
      expect(cubit.state.operatingStatus?.contactPhone, '01012345678');
      expect(cubit.state.operatingStatus?.canBookOnline, isFalse);
      expect(cubit.state.rooms, isNotEmpty);
    },
  );
  test(
    'failed date availability cannot reuse a previously free room; retry recovers',
    () async {
      await ready('a');
      cubit.toggleRoomSelection('a-room');
      when(
        () => bookings.getRoomBookingsForDate('a', any()),
      ).thenAnswer((_) async => const Left(ServerFailure('offline')));
      await cubit.selectDate(DateTime(2026, 10, 9));
      expect(cubit.state.availabilityLoadFailed, isTrue);
      expect(
        LoungeBookingSelection(cubit.state, cubit.state.lounge!).params,
        isNull,
      );
      expect(
        RoomCardPresentation.fromState(
          cubit.state.rooms.single,
          cubit.state,
        ).isAvailable,
        isFalse,
      );
      when(
        () => bookings.getRoomBookingsForDate('a', any()),
      ).thenAnswer((_) async => const Right([]));
      await cubit.selectDate(DateTime(2026, 10, 9));
      expect(cubit.state.availabilityLoadFailed, isFalse);
      expect(
        LoungeBookingSelection(cubit.state, cubit.state.lounge!).params,
        isNotNull,
      );
    },
  );
  for (final roomStatus in ['maintenance', 'available', 'occupied']) {
    test(
      'future room preview distinguishes $roomStatus from period occupancy',
      () async {
        await ready('a');
        final room = RoomModel.fromJson({
          'id': 'a-room',
          'lounge_id': 'a',
          'status': roomStatus,
          'is_available': false,
        });
        final state = cubit.state.copyWith(
          rooms: [room],
          selectedRoomIds: {'a-room'},
          selectedDate: DateTime.now().add(const Duration(days: 1)),
        );
        final expected = roomStatus == 'occupied';
        expect(
          RoomCardPresentation.fromState(room, state).isAvailable,
          expected,
        );
        expect(
          LoungeBookingSelection(state, state.lounge!).isEnabled,
          expected,
        );
      },
    );
  }
  test('technical issue recovers only after a fresh open status', () async {
    when(() => details.getLoungeOperatingStatus('a')).thenAnswer(
      (_) async => const Right(
        LoungeOperatingStatus(status: 'technical_issue', canBookOnline: false),
      ),
    );
    await ready('a');
    cubit.toggleRoomSelection('a-room');
    expect(
      RoomCardPresentation.fromState(
        cubit.state.rooms.single,
        cubit.state,
      ).isAvailable,
      isFalse,
    );
    when(() => details.getLoungeOperatingStatus('a')).thenAnswer(
      (_) async => const Right(
        LoungeOperatingStatus(status: 'open', canBookOnline: true),
      ),
    );
    await cubit.getLoungeDetails('a');
    expect(
      RoomCardPresentation.fromState(
        cubit.state.rooms.single,
        cubit.state,
      ).isAvailable,
      isTrue,
    );
    expect(
      LoungeBookingSelection(cubit.state, cubit.state.lounge!).isEnabled,
      isTrue,
    );
  });

  test('loaded reviews replace a stale lounge rating summary', () async {
    when(() => details.getLoungeReviews('a')).thenAnswer(
      (_) async => Right([
        ReviewModel(id: 'one', rating: 4, createdAt: DateTime(2026)),
        ReviewModel(id: 'two', rating: 5, createdAt: DateTime(2026)),
      ]),
    );
    cubit.init(
      LoungeModel.fromJson({'id': 'a', 'rating': 1, 'total_reviews': 0}),
    );
    await cubit.stream.firstWhere(
      (state) => state.status == LoungeDetailsStatus.success,
    );

    expect(cubit.state.lounge?.totalReviews, 2);
    expect(cubit.state.lounge?.rating, 4.5);
  });
  test(
    'activity filtering keeps selected rooms and permits returning to no activity',
    () async {
      await ready('a');
      cubit.toggleRoomSelection('a-room');
      when(
        () => details.getRoomsByLoungeId('a', categoryId: 'cards'),
      ).thenAnswer((_) async => const Right([]));
      cubit.setCategory('cards');
      await cubit.stream.firstWhere(
        (s) => s.status == LoungeDetailsStatus.success,
      );
      expect(cubit.state.selectedRoomIds, {'a-room'});
      expect(cubit.state.selectedRooms.single.id, 'a-room');
      when(() => details.getRoomsByLoungeId('a', categoryId: null)).thenAnswer(
        (_) async => Right([
          RoomModel.fromJson({'id': 'a-room', 'lounge_id': 'a'}),
        ]),
      );
      cubit.setCategory('all');
      await cubit.stream.firstWhere(
        (s) => s.status == LoungeDetailsStatus.success,
      );
      expect(cubit.state.selectedRoomIds, {'a-room'});
      expect(
        cubit.state.selectedActivityForRoom(cubit.state.selectedRooms.single),
        isNull,
      );
    },
  );
}
