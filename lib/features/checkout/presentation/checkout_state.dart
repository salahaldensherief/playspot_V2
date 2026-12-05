import 'package:equatable/equatable.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:playspot/core/constants/booking_status.dart';
import 'package:playspot/core/error/failures.dart';
import 'package:playspot/features/my_bookings/data/models/booking_model.dart';

enum PaymentMethod { vodafoneCash, instaPay, cash }

enum CheckoutStatus { initial, loading, success, failure }

class CheckoutState extends Equatable {
  final CheckoutStatus status;
  final PaymentMethod selectedMethod;
  final String? errorMessage;
  final Map<String, dynamic>? selectedVoucher;
  final double discountAmount;
  final bool allowCashPayment;
  final bool isCashEnabled;
  final bool hasVodafoneCash;
  final bool hasInstaPay;
  final int completedBookingsCount;
  final String? cashDisabledReason;
  final String? senderWalletNumber;
  final String? transactionReference;
  final XFile? pendingReceiptFile;
  final String? draftTransferMethod;
  final Map<String, dynamic>? serverQuote;
  final bool paymentProofUploadFailed;
  final bool paymentProofAttached;
  final bool isSlotTaken;
  final bool isReconciledPending;

  double? get serverFinalTotal =>
      (serverQuote?['final_total'] as num?)?.toDouble();

  double? get serverOriginalTotal =>
      (serverQuote?['original_total'] as num?)?.toDouble();

  double? get serverPromoDiscount =>
      (serverQuote?['promo_discount_total'] as num?)?.toDouble();

  double? get serverDeposit =>
      (serverQuote?['reservation_deposit']?['amount'] as num?)?.toDouble();
  bool get serverDepositRequired =>
      serverQuote?['reservation_deposit']?['required'] == true;
  bool get serverPaymentAfterPlayAllowed =>
      serverQuote?['payment_after_play_allowed'] == true;

  bool get hasAnyTransferChannel => hasVodafoneCash || hasInstaPay;

  bool isMethodSupported(PaymentMethod method) => switch (method) {
    PaymentMethod.vodafoneCash => hasVodafoneCash || !hasInstaPay,
    PaymentMethod.instaPay => hasInstaPay,
    PaymentMethod.cash => allowCashPayment && isCashEnabled,
  };

  /// Transfer instructions use the accepted server deposit even for room-only
  /// bookings. Missing/invalid required deposits must never become full payment.
  double? get serverTransferAmount {
    final total = serverFinalTotal;
    if (total == null || !total.isFinite || total < 0) return null;
    if (!serverDepositRequired) return total;
    final deposit = serverDeposit;
    return deposit != null &&
            deposit.isFinite &&
            deposit > 0 &&
            deposit <= total
        ? deposit
        : null;
  }

  // Hold Timer fields
  final int remainingSeconds;
  final bool isHoldExpired;
  final DateTime? holdExpiresAt;
  final String? holdToken;

  // Realtime Booking Listener fields
  final String? createdBookingId;
  final BookingStatus? liveBookingStatus;
  final String? rejectionReason;
  final BookingModel? confirmedBooking;
  final bool isRealtimeDisconnected;

  final PriceChangedFailure? priceChangedFailure;

  const CheckoutState({
    this.status = CheckoutStatus.initial,
    this.selectedMethod = PaymentMethod.vodafoneCash,
    this.errorMessage,
    this.selectedVoucher,
    this.discountAmount = 0,
    this.allowCashPayment = true,
    this.isCashEnabled = true,
    this.hasVodafoneCash = true,
    this.hasInstaPay = true,
    this.completedBookingsCount = 0,
    this.cashDisabledReason,
    this.senderWalletNumber,
    this.transactionReference,
    this.pendingReceiptFile,
    this.draftTransferMethod,
    this.serverQuote,
    this.paymentProofUploadFailed = false,
    this.paymentProofAttached = false,
    this.isSlotTaken = false,
    this.isReconciledPending = false,
    this.remainingSeconds = 600,
    this.isHoldExpired = false,
    this.holdExpiresAt,
    this.holdToken,
    this.createdBookingId,
    this.liveBookingStatus,
    this.rejectionReason,
    this.confirmedBooking,
    this.isRealtimeDisconnected = false,
    this.priceChangedFailure,
  });

  String get formattedRemainingTime {
    final minutes = (remainingSeconds / 60).floor();
    final seconds = remainingSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  CheckoutState copyWith({
    CheckoutStatus? status,
    PaymentMethod? selectedMethod,
    String? errorMessage,
    bool clearErrorMessage = false,
    Map<String, dynamic>? selectedVoucher,
    double? discountAmount,
    bool? allowCashPayment,
    bool? isCashEnabled,
    bool? hasVodafoneCash,
    bool? hasInstaPay,
    int? completedBookingsCount,
    String? cashDisabledReason,
    String? senderWalletNumber,
    String? transactionReference,
    XFile? pendingReceiptFile,
    String? draftTransferMethod,
    bool clearTransferDraft = false,
    bool clearPendingReceipt = false,
    Map<String, dynamic>? serverQuote,
    bool? paymentProofUploadFailed,
    bool? paymentProofAttached,
    bool? isSlotTaken,
    bool? isReconciledPending,
    bool clearVoucher = false,
    int? remainingSeconds,
    bool? isHoldExpired,
    DateTime? holdExpiresAt,
    String? holdToken,
    bool clearHold = false,
    String? createdBookingId,
    BookingStatus? liveBookingStatus,
    String? rejectionReason,
    BookingModel? confirmedBooking,
    bool? isRealtimeDisconnected,
    bool clearCreatedBooking = false,
    PriceChangedFailure? priceChangedFailure,
    bool clearPriceChangedFailure = false,
  }) {
    return CheckoutState(
      status: status ?? this.status,
      selectedMethod: selectedMethod ?? this.selectedMethod,
      errorMessage: clearErrorMessage
          ? null
          : (errorMessage ?? this.errorMessage),
      selectedVoucher: clearVoucher
          ? null
          : (selectedVoucher ?? this.selectedVoucher),
      discountAmount: clearVoucher
          ? 0
          : (discountAmount ?? this.discountAmount),
      allowCashPayment: allowCashPayment ?? this.allowCashPayment,
      isCashEnabled: isCashEnabled ?? this.isCashEnabled,
      hasVodafoneCash: hasVodafoneCash ?? this.hasVodafoneCash,
      hasInstaPay: hasInstaPay ?? this.hasInstaPay,
      completedBookingsCount:
          completedBookingsCount ?? this.completedBookingsCount,
      cashDisabledReason: cashDisabledReason ?? this.cashDisabledReason,
      senderWalletNumber: clearTransferDraft
          ? null
          : (senderWalletNumber ?? this.senderWalletNumber),
      transactionReference: clearTransferDraft
          ? null
          : (transactionReference ?? this.transactionReference),
      pendingReceiptFile: (clearTransferDraft || clearPendingReceipt)
          ? null
          : (pendingReceiptFile ?? this.pendingReceiptFile),
      draftTransferMethod: clearTransferDraft
          ? null
          : (draftTransferMethod ?? this.draftTransferMethod),
      serverQuote: serverQuote ?? this.serverQuote,
      paymentProofUploadFailed:
          paymentProofUploadFailed ?? this.paymentProofUploadFailed,
      paymentProofAttached: paymentProofAttached ?? this.paymentProofAttached,
      isSlotTaken: isSlotTaken ?? this.isSlotTaken,
      isReconciledPending: isReconciledPending ?? this.isReconciledPending,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      isHoldExpired: isHoldExpired ?? this.isHoldExpired,
      holdExpiresAt: clearHold ? null : (holdExpiresAt ?? this.holdExpiresAt),
      holdToken: clearHold ? null : (holdToken ?? this.holdToken),
      createdBookingId: clearCreatedBooking
          ? null
          : (createdBookingId ?? this.createdBookingId),
      liveBookingStatus: clearCreatedBooking
          ? null
          : (liveBookingStatus ?? this.liveBookingStatus),
      rejectionReason: clearCreatedBooking
          ? null
          : (rejectionReason ?? this.rejectionReason),
      confirmedBooking: clearCreatedBooking
          ? null
          : (confirmedBooking ?? this.confirmedBooking),
      isRealtimeDisconnected: clearCreatedBooking
          ? false
          : (isRealtimeDisconnected ?? this.isRealtimeDisconnected),
      priceChangedFailure: clearPriceChangedFailure
          ? null
          : (priceChangedFailure ?? this.priceChangedFailure),
    );
  }

  @override
  List<Object?> get props => [
    status,
    selectedMethod,
    errorMessage,
    selectedVoucher,
    discountAmount,
    allowCashPayment,
    isCashEnabled,
    hasVodafoneCash,
    hasInstaPay,
    completedBookingsCount,
    cashDisabledReason,
    senderWalletNumber,
    transactionReference,
    pendingReceiptFile?.path,
    draftTransferMethod,
    serverQuote,
    paymentProofUploadFailed,
    paymentProofAttached,
    isSlotTaken,
    isReconciledPending,
    remainingSeconds,
    isHoldExpired,
    holdExpiresAt,
    holdToken,
    createdBookingId,
    liveBookingStatus,
    rejectionReason,
    confirmedBooking,
    isRealtimeDisconnected,
    priceChangedFailure,
  ];
}
