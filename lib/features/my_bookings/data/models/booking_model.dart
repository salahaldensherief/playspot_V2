import 'package:equatable/equatable.dart';
import 'booking_json_decoder.dart';
import 'package:playspot/core/constants/booking_status.dart';
import 'package:playspot/core/models/payment_model.dart';

class BookingModel extends Equatable {
  final String? selectedActivityId;
  final String? selectedActivityName;
  final double? agreedActivityHourlyRate;
  final String id;
  final String? loungeId;
  final String? roomId;
  final String loungeName;
  final String loungeLocation;
  final String roomName;
  final String? spaceType;
  final String? spaceTypeName;
  final int controllersCount;
  final int extraControllers;
  final String screenSize;
  final DateTime date;
  final String startTime;
  final String endTime;
  final BookingStatus status;
  final String
  paymentStatus; // unpaid, partial, paid, refunded (legacy: partially_paid)
  final double totalPrice;
  final String? playMode;
  final String? mapsLink;
  final double? lat;
  final double? lng;
  final DateTime startDateTime;
  final List<Map<String, dynamic>> canteenItems;
  final String? paymentMethod;
  final bool? isFirstBooking;
  final DateTime? checkedInAt;
  final String? cancellationReason;
  final String? senderAccount;
  final String? transactionReference;
  final String? proofImageUrl;
  final DateTime? holdExpiresAt;
  final String? rejectionReason;
  final DateTime? paidAt;
  final PaymentModel? payment;

  const BookingModel({
    required this.id,
    this.selectedActivityId,
    this.selectedActivityName,
    this.agreedActivityHourlyRate,
    this.loungeId,
    this.roomId,
    required this.loungeName,
    required this.loungeLocation,
    required this.roomName,
    this.spaceType,
    this.spaceTypeName,
    required this.controllersCount,
    this.extraControllers = 0,
    required this.screenSize,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.status,
    required this.paymentStatus,
    required this.totalPrice,
    this.playMode,
    this.mapsLink,
    this.lat,
    this.lng,
    required this.startDateTime,
    this.canteenItems = const [],
    this.paymentMethod,
    this.isFirstBooking,
    this.checkedInAt,
    this.cancellationReason,
    this.senderAccount,
    this.transactionReference,
    this.proofImageUrl,
    this.holdExpiresAt,
    this.rejectionReason,
    this.paidAt,
    this.payment,
  });

  bool get isUpcoming =>
      status == BookingStatus.upcoming || status == BookingStatus.pending;
  bool get hasCanteenOrders => canteenItems.isNotEmpty;

  @override
  List<Object?> get props => [
    id,
    selectedActivityId,
    selectedActivityName,
    agreedActivityHourlyRate,
    loungeId,
    roomId,
    loungeName,
    loungeLocation,
    roomName,
    spaceType,
    spaceTypeName,
    controllersCount,
    extraControllers,
    screenSize,
    date,
    startTime,
    endTime,
    status,
    paymentStatus,
    totalPrice,
    playMode,
    mapsLink,
    lat,
    lng,
    startDateTime,
    canteenItems,
    paymentMethod,
    isFirstBooking,
    checkedInAt,
    cancellationReason,
    senderAccount,
    transactionReference,
    proofImageUrl,
    holdExpiresAt,
    rejectionReason,
    paidAt,
    payment,
  ];

  factory BookingModel.fromJson(Map<String, dynamic> json) =>
      BookingJsonDecoder.decode(json);

  Map<String, dynamic> toJson() {
    final checkedIn = checkedInAt;
    final hold = holdExpiresAt;
    final paid = paidAt;
    final currentPayment = payment;
    return {
      'id': id,
      if (selectedActivityId != null)
        'selected_activity_id': selectedActivityId,
      if (selectedActivityId != null)
        'pricing_snapshot': {
          'activity': {'label': selectedActivityName},
          'effective_hourly_rate': agreedActivityHourlyRate,
        },
      if (loungeId != null) 'lounge_id': loungeId,
      if (roomId != null) 'room_id': roomId,
      'lounges': {
        if (loungeId != null) 'id': loungeId,
        'name': loungeName,
        'location': loungeLocation,
        if (mapsLink != null) 'maps_link': mapsLink,
        if (lat != null) 'latitude': lat,
        if (lng != null) 'longitude': lng,
      },
      'rooms': {
        if (roomId != null) 'id': roomId,
        'name_en': roomName,
        'name': roomName,
        'controllers_count': controllersCount,
        'screen_size': screenSize,
        if (spaceType != null || spaceTypeName != null)
          'space_types': {
            if (spaceType != null) 'label': spaceType,
            if (spaceTypeName != null) 'name': spaceTypeName,
          },
      },
      'extra_controllers': extraControllers,
      'date': date.toIso8601String(),
      'start_time': startTime,
      'end_time': endTime,
      'status': status.value,
      'payment_status': paymentStatus,
      'total_price': totalPrice,
      if (playMode != null) 'play_mode': playMode,
      if (canteenItems.isNotEmpty) 'items': canteenItems,
      if (paymentMethod != null) 'payment_method': paymentMethod,
      if (isFirstBooking != null) 'is_first_booking': isFirstBooking,
      if (checkedIn != null) 'checked_in_at': checkedIn.toIso8601String(),
      if (cancellationReason != null) 'cancellation_reason': cancellationReason,
      if (senderAccount != null) 'sender_account': senderAccount,
      if (transactionReference != null)
        'transaction_reference': transactionReference,
      if (proofImageUrl != null) 'proof_image_url': proofImageUrl,
      if (hold != null) 'hold_expires_at': hold.toIso8601String(),
      if (rejectionReason != null) 'rejection_reason': rejectionReason,
      if (paid != null) 'paid_at': paid.toIso8601String(),
      if (currentPayment != null) 'payments': currentPayment.toJson(),
    };
  }
}
