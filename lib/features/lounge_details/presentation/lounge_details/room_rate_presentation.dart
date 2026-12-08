import 'package:equatable/equatable.dart';
import 'package:playspot/features/lounge_details/data/models/room_model.dart';
import 'lounge_details_state.dart';
import '../../../booking/data/models/booking_offer_info.dart';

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
      final fallbackSingle =
          activity.singleRate ??
          room.calculateOriginalRate(playMode: 'single', extraControllers: 0);
      final base = mode == 'multi'
          ? (activity.multiRate ?? fallbackSingle)
          : fallbackSingle;
      final effectiveBase = lounge == null
          ? base
          : BookingOfferInfo.resolve(
              room: room,
              lounge: lounge,
              isSinglePlay: mode == 'single',
              isArabic: false,
              hourlyRateOverride: base,
            ).discountedHourlyRate;
      return RoomRatePresentation(
        effective: effectiveBase + extra * room.extraControllerPrice,
        original: base + extra * room.extraControllerPrice,
        isStartingPrice: true,
      );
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
                    ? (a.multiRate ?? a.singleRate)
                    : a.singleRate,
              )
              .nonNulls
              .toList();
    if (matching.isNotEmpty) {
      final rate =
          matching.reduce((a, b) => a < b ? a : b) +
          extra * room.extraControllerPrice;
      return RoomRatePresentation(
        effective: lounge == null
            ? rate
            : BookingOfferInfo.resolve(
                    room: room,
                    lounge: lounge,
                    isSinglePlay: mode == 'single',
                    isArabic: false,
                    hourlyRateOverride:
                        rate - extra * room.extraControllerPrice,
                  ).discountedHourlyRate +
                  extra * room.extraControllerPrice,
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
