import 'package:equatable/equatable.dart';
import 'package:playspot/features/lounge_details/data/models/room_model.dart';
import 'lounge_details_state.dart';

class RoomRatePresentation extends Equatable {
  final double effective;
  final double original;
  final bool isStartingPrice;
  const RoomRatePresentation({
    required this.effective,
    required this.original,
    this.isStartingPrice = false,
  });
  bool get hasOffer => effective < original;

  factory RoomRatePresentation.fromState(
    RoomModel room,
    LoungeDetailsState state,
  ) {
    final lounge = state.lounge;
    final discount = lounge != null && lounge.isDiscountActive
        ? lounge.discountPercentage.toDouble()
        : 0.0;
    final mode = state.roomPlayModes[room.id] ?? 'single';
    final extra = state.roomExtraControllers[room.id] ?? 0;
    final activityId = state.selectedActivityForRoom(room);
    final activity = room.activityOptions
        .where((a) => a.id == activityId)
        .firstOrNull;
    if (activity != null) {
      // Canonical catalogue base-rate preview, not a final discounted quotation.
      final base = mode == 'multi'
          ? activity.multiRate ?? activity.singleRate!
          : activity.singleRate!;
      final rate = base + extra * room.extraControllerPrice;
      return RoomRatePresentation(effective: rate, original: rate);
    }
    final matching = state.discoverySelectionCleared
        ? const <double>[]
        : room.activityOptions
              .where(
                (a) =>
                    state.lounge?.discoveryActivityIds?.contains(a.id) == true,
              )
              .map(
                (a) => mode == 'multi'
                    ? a.multiRate ?? a.singleRate!
                    : a.singleRate!,
              )
              .toList();
    if (matching.isNotEmpty) {
      final rate =
          matching.reduce((a, b) => a < b ? a : b) +
          extra * room.extraControllerPrice;
      return RoomRatePresentation(
        effective: rate,
        original: rate,
        isStartingPrice: true,
      );
    }
    return RoomRatePresentation(
      effective: room.calculateEffectiveRate(
        playMode: mode,
        extraControllers: extra,
        loungeDiscountPercentage: discount,
      ),
      original: room.calculateOriginalRate(
        playMode: mode,
        extraControllers: extra,
      ),
    );
  }

  @override
  List<Object> get props => [effective, original, isStartingPrice];
}
