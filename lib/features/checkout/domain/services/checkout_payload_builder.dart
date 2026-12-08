import 'package:playspot/features/booking/data/models/booking_params.dart';

/// Builds authoritative server checkout payloads from [CheckoutParams].
class CheckoutPayloadBuilder {
  const CheckoutPayloadBuilder._();

  static List<Map<String, dynamic>> buildRoomRequests(
    CheckoutParams params, {
    bool confirming = false,
    String? activityQuoteId,
  }) {
    final rooms = params.rooms.isNotEmpty ? params.rooms : [params.room];

    return rooms.map((room) {
      final breakdown = params.roomsBreakdown.firstWhere(
        (item) => item['roomId']?.toString() == room.id,
        orElse: () => const <String, dynamic>{},
      );

      final playMode =
          breakdown['playMode']?.toString() ??
          (rooms.length == 1 ? params.playMode : null) ??
          'single';

      final extraControllers =
          (breakdown['extraControllers'] as num?)?.toInt() ??
          (rooms.length == 1 ? params.extraControllers : null) ??
          0;

      return <String, dynamic>{
        'room_id': room.id,
        if (params.roomActivityIds.containsKey(room.id))
          'activity_id': params.roomActivityIds[room.id],
        if (confirming && activityQuoteId != null)
          'activity_quote_id': activityQuoteId,
        'play_mode': playMode,
        'extra_controllers': extraControllers,
      };
    }).toList();
  }

  static List<Map<String, dynamic>> buildExtraItems(CheckoutParams params) {
    return params.addOns.map((item) {
      final extraId =
          item['extra_id'] ??
          item['id'] ??
          item['product_id'] ??
          item['item_id'];

      return <String, dynamic>{
        'extra_id': extraId?.toString() ?? '',
        'quantity': (item['quantity'] as num?)?.toInt() ?? 1,
      };
    }).toList();
  }
}
