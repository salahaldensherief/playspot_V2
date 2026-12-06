import 'package:flutter_test/flutter_test.dart';
import 'package:playspot/features/booking/data/models/booking_params.dart';
import 'package:playspot/features/home/data/models/lounge_model.dart';
import 'package:playspot/features/lounge_details/data/models/room_model.dart';
import 'package:playspot/features/lounge_details/domain/entities/lounge_operating_status.dart';
import 'package:playspot/features/lounge_details/presentation/lounge_details/lounge_booking_selection.dart';
import 'package:playspot/features/lounge_details/presentation/lounge_details/lounge_details_state.dart';
import 'package:playspot/features/lounge_details/presentation/lounge_details/room_rate_presentation.dart';

void main() {
  RoomModel room(String id, List<String> activities) => RoomModel.fromJson({
    'id': id,
    'lounge_id': 'l',
    'is_available': true,
    'hourly_rate_single': 100,
    'hourly_rate_multi': 120,
    'activity_pricing': {
      'activities': [
        for (final activity in activities)
          {
            'activity_id': activity,
            'name': activity,
            'label': activity,
            'base_hourly_rate_single': activity == 'cards' ? 60 : 80,
            'base_hourly_rate_multi': activity == 'cards' ? 60 : 90,
          },
      ],
    },
  });
  final shared = room('shared', ['cards', 'game']);
  final gameRoom = room('game-room', ['game']);
  LoungeDetailsState state(dynamic ids) => LoungeDetailsState(
    status: LoungeDetailsStatus.success,
    lounge: LoungeModel.fromJson({'id': 'l', 'discovery_activity_ids': ids}),
    rooms: [shared, gameRoom],
    selectedRoomIds: {'shared'},
    operatingStatus: const LoungeOperatingStatus(
      status: 'open',
      canBookOnline: true,
    ),
  );

  test(
    'server discovery IDs survive lounge serialization/cache/navigation',
    () {
      final lounge = state(['cards']).lounge!;
      expect(LoungeModel.fromJson(lounge.toJson()), lounge);
      expect(lounge.discoveryActivityIds, ['cards']);
      expect(lounge, isNot(state(['game']).lounge));
    },
  );
  test('missing legacy metadata preserves normal PlayStation browsing', () {
    final legacy = state(null);
    expect(legacy.filteredRooms, [shared, gameRoom]);
    expect(
      LoungeBookingSelection(legacy, legacy.lounge!).params!.roomActivityIds,
      isEmpty,
    );
    expect(RoomRatePresentation.fromState(shared, legacy).effective, 100);
  });
  test(
    'explicit empty or malformed metadata cannot expose unrelated rooms',
    () {
      for (final ids in [
        [],
        true,
        'cards',
        [12],
      ]) {
        final current = state(ids);
        expect(current.filteredRooms, isEmpty);
        expect(LoungeBookingSelection(current, current.lounge!).params, isNull);
      }
    },
  );
  test(
    'Cards search shows only eligible rooms and carries activity into booking',
    () {
      final current = state(['cards']);
      expect(current.filteredRooms, [shared]);
      final params = LoungeBookingSelection(current, current.lounge!).params!;
      expect(params.roomActivityIds, {'shared': 'cards'});
      expect(BookingDetailsParams.fromMap(params.toJson()).roomActivityIds, {
        'shared': 'cards',
      });
      final rate = RoomRatePresentation.fromState(shared, current);
      expect(rate.effective, 60);
      expect(rate.original, 60);
      expect(rate.hasOffer, isFalse);
    },
  );
  test(
    'game interest selects the actual game and its single/multi base rates',
    () {
      final current = state(['game']);
      expect(current.filteredRooms, [shared, gameRoom]);
      expect(
        LoungeBookingSelection(
          current,
          current.lounge!,
        ).params!.roomActivityIds,
        {'shared': 'game'},
      );
      expect(RoomRatePresentation.fromState(shared, current).effective, 80);
      expect(
        RoomRatePresentation.fromState(
          shared,
          current.copyWith(roomPlayModes: {'shared': 'multi'}),
        ).effective,
        90,
      );
    },
  );
  test('multiple matches never guess a game or charge a different rate', () {
    final current = state(['cards', 'game']);
    expect(current.selectedActivityForRoom(shared), isNull);
    final rate = RoomRatePresentation.fromState(shared, current);
    expect(rate.effective, 60);
    expect(rate.isStartingPrice, isTrue);
    expect(current.selectedActivityForRoom(gameRoom), 'game');
    expect(
      current
          .copyWith(selectedCategory: 'cards')
          .selectedActivityForRoom(shared),
      'cards',
    );
  });
  test(
    'explicit All clears discovery selection without modifying room data',
    () {
      final current = state([
        'cards',
      ]).copyWith(discoverySelectionCleared: true);
      expect(current.filteredRooms, [shared, gameRoom]);
      expect(current.selectedActivityForRoom(shared), isNull);
      expect(shared.hourlyRateSingle, 100);
    },
  );
  test(
    'space display filter preserves selections from other room sections',
    () {
      for (final ids in [
        null,
        ['cards'],
      ]) {
        final current = state(ids).copyWith(selectedSpaceType: 'vip');
        expect(current.filteredRooms, isEmpty);
        expect(
          LoungeBookingSelection(current, current.lounge!).isEnabled,
          isTrue,
        );
      }
    },
  );
  test(
    'stale removed activity cannot be offered or enter the booking payload',
    () {
      final current = state([
        'cards',
      ]).copyWith(rooms: [gameRoom], selectedRoomIds: {'game-room'});
      expect(current.filteredRooms, isEmpty);
      expect(LoungeBookingSelection(current, current.lounge!).params, isNull);
    },
  );
}
