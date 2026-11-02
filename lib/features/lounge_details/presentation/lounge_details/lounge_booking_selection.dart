import 'package:equatable/equatable.dart';
import 'package:playspot/features/booking/data/models/booking_params.dart';
import 'package:playspot/features/home/data/models/lounge_model.dart';
import 'lounge_details_state.dart';

class LoungeBookingSelection extends Equatable {
  final LoungeDetailsState state;
  final LoungeModel lounge;
  const LoungeBookingSelection(this.state, this.lounge);

  bool get isEnabled {
    final opStatus = state.operatingStatus;
    // A cached lounge flag is not an online-booking authorization.
    final canBook = opStatus?.canBookOnDate(state.selectedDate) == true;
    return canBook &&
        !state.availabilityLoadFailed &&
        !state.isDateLoading &&
        state.status == LoungeDetailsStatus.success &&
        state.selectedRooms.isNotEmpty &&
        state.selectedRooms.every(
          (room) =>
              room.isEnabledForBooking &&
              state.filteredRooms.any((visible) => visible.id == room.id) &&
              !state.bookedRoomIds.contains(room.id),
        );
  }

  BookingDetailsParams? get params {
    if (!isEnabled) return null;
    final room = state.selectedRooms.first;
    return BookingDetailsParams(
      lounge: lounge,
      rooms: state.selectedRooms,
      roomActivityIds: {
        for (final room in state.selectedRooms)
          room.id: ?state.selectedActivityForRoom(room),
      },
      selectedDate: state.selectedDate ?? DateTime.now(),
      extras: _extras(),
      playMode: state.roomPlayModes[room.id] ?? 'single',
      extraControllers: state.roomExtraControllers[room.id] ?? 0,
      roomPlayModes: Map.of(state.roomPlayModes),
      roomExtraControllers: Map.of(state.roomExtraControllers),
    );
  }

  List<Map<String, dynamic>> _extras() => [
    for (final extra in state.extras)
      if (extra.isAvailable && (state.selectedExtras[extra.id] ?? 0) > 0)
        {
          'id': extra.id,
          'name': extra.name,
          'price': extra.price,
          'quantity': state.selectedExtras[extra.id],
        },
  ];

  @override
  List<Object> get props => [state, lounge];
}
