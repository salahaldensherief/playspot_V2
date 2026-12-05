import 'dart:async';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/utils/app_logger.dart';
import 'package:playspot/core/constants/booking_status.dart';
import 'package:playspot/core/error/failures.dart';
import 'package:playspot/features/booking/data/models/booking_params.dart';
import 'package:playspot/features/checkout/domain/usecases/get_checkout_bookings_count_usecase.dart';
import 'package:playspot/features/checkout/domain/usecases/manage_checkout_hold_usecase.dart';
import 'package:playspot/features/checkout/domain/usecases/quote_checkout_usecase.dart';
import 'package:playspot/features/checkout/domain/usecases/submit_checkout_usecase.dart';
import 'package:playspot/features/checkout/domain/usecases/watch_checkout_booking_usecase.dart';
import 'package:playspot/features/my_bookings/data/models/booking_model.dart';

import 'checkout_state.dart';

class CheckoutCubit extends Cubit<CheckoutState> {
  final GetCheckoutBookingsCountUseCase _getBookingsCountUseCase;
  final QuoteCheckoutUseCase _quoteCheckoutUseCase;
  final SubmitCheckoutUseCase _submitCheckoutUseCase;
  final ManageCheckoutHoldUseCase _manageHoldUseCase;
  final WatchCheckoutBookingUseCase _watchBookingUseCase;

  CheckoutParams? _checkoutParams;
  Timer? _holdTimer;
  StreamSubscription<BookingModel>? _realtimeSubscription;
  bool _closing = false;
  bool _paymentInFlight = false;
  int _quoteRequestVersion = 0;
  int _initRequestVersion = 0;
  int _bookingStatusVersion = 0;
  bool get _inactive => _closing || isClosed;

  CheckoutCubit(
    this._getBookingsCountUseCase,
    this._quoteCheckoutUseCase,
    this._submitCheckoutUseCase,
    this._manageHoldUseCase,
    this._watchBookingUseCase,
  ) : super(const CheckoutState());

  @override
  Future<void> close() async {
    if (_closing) return;
    _closing = true;
    ++_quoteRequestVersion;
    ++_initRequestVersion;
    _holdTimer?.cancel();
    await _realtimeSubscription?.cancel();
    await _releaseHold();
    return super.close();
  }

  void _startHoldTimerUntil(DateTime expiresAt, String holdToken) {
    _holdTimer?.cancel();

    final initialRemaining = expiresAt.difference(DateTime.now()).inSeconds;
    if (initialRemaining <= 0) {
      emit(
        state.copyWith(
          remainingSeconds: 0,
          isHoldExpired: true,
          holdExpiresAt: expiresAt,
          holdToken: holdToken,
        ),
      );
      unawaited(_releaseHold());
      return;
    }

    emit(
      state.copyWith(
        remainingSeconds: initialRemaining,
        isHoldExpired: false,
        holdExpiresAt: expiresAt,
        holdToken: holdToken,
      ),
    );

    _holdTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_inactive) {
        timer.cancel();
        return;
      }

      final remaining = expiresAt.difference(DateTime.now()).inSeconds;
      if (remaining <= 0) {
        timer.cancel();
        emit(state.copyWith(remainingSeconds: 0, isHoldExpired: true));
        unawaited(_releaseHold());
        return;
      }

      emit(state.copyWith(remainingSeconds: remaining));
    });
  }

  Future<void> _releaseHold() async {
    final holdToken = state.holdToken;
    if (holdToken == null || holdToken.isEmpty) return;

    final result = await _manageHoldUseCase.release(holdToken);
    result.fold(
      (failure) => AppLogger.warning(
        'Failed to release booking hold: ${failure.message}',
      ),
      (_) {
        if (!_inactive && state.holdToken == holdToken) {
          emit(state.copyWith(clearHold: true));
        }
      },
    );
  }

  void _clearLocalHold() {
    _holdTimer?.cancel();
    emit(state.copyWith(clearHold: true));
  }

  Future<void> initCheckout(
    CheckoutParams params, {
    int? completedBookingsCount,
  }) async {
    if (_inactive || _paymentInFlight) return;
    ++_quoteRequestVersion;
    final initVersion = ++_initRequestVersion;
    _checkoutParams = params;
    _holdTimer?.cancel();
    ++_bookingStatusVersion;
    unawaited(_realtimeSubscription?.cancel());
    _realtimeSubscription = null;
    emit(
      CheckoutState(
        status: CheckoutStatus.loading,
        selectedMethod: state.selectedMethod,
      ),
    );

    final lounge = params.lounge;
    final holdToken = params.holdToken;
    final holdExpiresAt = params.holdExpiresAt;

    if (holdToken == null ||
        holdToken.isEmpty ||
        holdExpiresAt == null ||
        !holdExpiresAt.isAfter(DateTime.now())) {
      emit(
        state.copyWith(
          status: CheckoutStatus.failure,
          isHoldExpired: true,
          remainingSeconds: 0,
          errorMessage: AppStrings.holdExpiredMessage.tr(),
          clearHold: true,
        ),
      );
      return;
    }

    _startHoldTimerUntil(holdExpiresAt, holdToken);

    int userBookingsCount = completedBookingsCount ?? 0;
    if (completedBookingsCount == null) {
      final result = await _getBookingsCountUseCase();
      result.fold(
        (_) => userBookingsCount = 0,
        (count) => userBookingsCount = count,
      );
    }
    if (_inactive || initVersion != _initRequestVersion) return;

    final allowCash = lounge.allowCashPayment;
    var isCashEnabled = true;

    if (allowCash && lounge.requirePrepaidFirstTime && userBookingsCount == 0) {
      isCashEnabled = false;
    }

    var defaultMethod = state.selectedMethod;
    if (!allowCash || (!isCashEnabled && defaultMethod == PaymentMethod.cash)) {
      defaultMethod = PaymentMethod.vodafoneCash;
    }

    emit(
      state.copyWith(
        allowCashPayment: allowCash,
        isCashEnabled: isCashEnabled,
        completedBookingsCount: userBookingsCount,
        selectedMethod: defaultMethod,
      ),
    );

    await _refreshServerQuote();
  }

  void selectPaymentMethod(PaymentMethod method) {
    if (_inactive || _paymentInFlight || state.createdBookingId != null) return;
    if (method == PaymentMethod.cash &&
        (!state.allowCashPayment || !state.isCashEnabled)) {
      HapticFeedback.vibrate();
      return;
    }

    HapticFeedback.selectionClick();
    emit(state.copyWith(selectedMethod: method));
  }

  void updateSenderWalletNumber(String value) {
    if (_inactive || _paymentInFlight || state.createdBookingId != null) return;
    emit(state.copyWith(senderWalletNumber: value.trim()));
  }

  void listenToBookingStatus(String bookingId) {
    if (_inactive) return;
    _realtimeSubscription?.cancel();
    final subscriptionVersion = ++_bookingStatusVersion;
    emit(state.copyWith(createdBookingId: bookingId));

    _realtimeSubscription = _watchBookingUseCase(bookingId).listen(
      (updatedBooking) {
        if (_inactive || subscriptionVersion != _bookingStatusVersion) {
          return;
        }

        if (updatedBooking.status == BookingStatus.upcoming) {
          emit(
            state.copyWith(
              liveBookingStatus: BookingStatus.upcoming,
              confirmedBooking: updatedBooking,
            ),
          );
        } else if (updatedBooking.status == BookingStatus.cancelled) {
          emit(
            state.copyWith(
              liveBookingStatus: BookingStatus.cancelled,
              rejectionReason:
                  updatedBooking.rejectionReason ??
                  updatedBooking.cancellationReason ??
                  AppStrings.bookingRejectedByLounge.tr(),
            ),
          );
        } else {
          emit(state.copyWith(liveBookingStatus: updatedBooking.status));
        }
      },
      onError: (error, stackTrace) {
        AppLogger.error(
          'Booking status realtime stream error',
          error,
          stackTrace,
        );
        if (_inactive || subscriptionVersion != _bookingStatusVersion) {
          return;
        }

        emit(
          state.copyWith(
            status: CheckoutStatus.failure,
            errorMessage: AppStrings.realtimeConnectionLost.tr(),
          ),
        );
      },
    );
  }

  Future<void> applyVoucher(String code) async {
    if (_inactive || _paymentInFlight || state.createdBookingId != null) return;
    final cleanCode = code.trim().toUpperCase();
    if (cleanCode.isEmpty) return;

    HapticFeedback.mediumImpact();
    await _refreshServerQuote(voucherCode: cleanCode);
  }

  Future<void> selectVoucher(Map<String, dynamic> voucher) async {
    if (_inactive || _paymentInFlight || state.createdBookingId != null) return;
    final code =
        (voucher['code'] ?? voucher['id'])?.toString().trim().toUpperCase() ??
        '';
    if (code.isEmpty) return;

    await _refreshServerQuote(voucherCode: code);
  }

  Future<void> removeVoucher() async {
    if (_inactive || _paymentInFlight || state.createdBookingId != null) return;
    HapticFeedback.lightImpact();
    emit(state.copyWith(clearVoucher: true, status: CheckoutStatus.loading));
    await _refreshServerQuote();
  }

  Future<void> retryServerQuote() async {
    if (state.isHoldExpired || state.status == CheckoutStatus.loading) {
      return;
    }
    await _refreshServerQuote(
      voucherCode: state.selectedVoucher?['code']?.toString(),
    );
  }

  /// Resets the rejected booking state and attempts to acquire a fresh hold so
  /// the customer can choose another payment method without restarting from scratch.
  Future<void> retryAfterRejection() async {
    if (_inactive || _paymentInFlight) return;
    ++_bookingStatusVersion;
    ++_quoteRequestVersion;
    await _realtimeSubscription?.cancel();
    _realtimeSubscription = null;

    final params = _checkoutParams;
    if (params == null) {
      emit(
        state.copyWith(
          status: CheckoutStatus.failure,
          clearCreatedBooking: true,
          clearHold: true,
          isHoldExpired: true,
          remainingSeconds: 0,
          errorMessage: AppStrings.holdExpiredMessage.tr(),
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        status: CheckoutStatus.loading,
        clearCreatedBooking: true,
        clearPriceChangedFailure: true,
        paymentProofUploadFailed: false,
        paymentProofAttached: false,
      ),
    );

    final roomIds = (params.rooms.isNotEmpty ? params.rooms : [params.room])
        .map((r) => r.id)
        .toList();
    final startTime = params.effectiveStartAt;
    final endTime = startTime.add(Duration(minutes: params.duration));

    final holdResult = await _manageHoldUseCase.acquire(
      roomIds: roomIds,
      startTime: startTime,
      endTime: endTime,
    );
    if (_inactive) return;

    String? holdFailureMessage;
    Map<String, dynamic>? holdData;
    holdResult.fold(
      (failure) => holdFailureMessage = failure.message,
      (data) => holdData = data,
    );

    final token = holdData?['hold_token']?.toString();
    final expiresAt = DateTime.tryParse(
      holdData?['hold_expires_at']?.toString() ??
          holdData?['expires_at']?.toString() ??
          '',
    );

    if (holdFailureMessage != null ||
        holdData?['success'] != true ||
        token == null ||
        token.isEmpty ||
        expiresAt == null) {
      emit(
        state.copyWith(
          status: CheckoutStatus.failure,
          clearHold: true,
          isHoldExpired: true,
          remainingSeconds: 0,
          errorMessage: holdFailureMessage ?? AppStrings.holdExpiredMessage.tr(),
        ),
      );
      return;
    }

    _startHoldTimerUntil(expiresAt, token);
    await _refreshServerQuote(
      voucherCode: state.selectedVoucher?['code']?.toString(),
    );
  }

  Future<void> _refreshServerQuote({String? voucherCode}) async {
    if (_inactive || _paymentInFlight || state.createdBookingId != null) return;
    final requestVersion = ++_quoteRequestVersion;
    final params = _checkoutParams;
    final holdToken = state.holdToken ?? params?.holdToken;

    if (params == null || holdToken == null || holdToken.isEmpty) {
      return;
    }

    emit(state.copyWith(status: CheckoutStatus.loading));

    final result = await _quoteCheckoutUseCase(
      holdToken: holdToken,
      params: params,
      voucherCode: voucherCode,
    );

    if (_inactive || requestVersion != _quoteRequestVersion) return;

    result.fold(
      (failure) {
        emit(
          state.copyWith(
            status: CheckoutStatus.failure,
            errorMessage: failure.message,
          ),
        );
      },
      (quote) {
        final deposit = quote['reservation_deposit'];
        final requiresTransfer =
            (quote['activity_quote_id'] != null ||
                params.roomActivityIds.isNotEmpty) &&
            deposit is Map &&
            deposit['required'] == true &&
            (deposit['amount'] as num? ?? 0) > 0;
        final cashEnabled =
            state.allowCashPayment &&
            !(params.lounge.requirePrepaidFirstTime &&
                state.completedBookingsCount == 0) &&
            !requiresTransfer;
        final voucherDiscount =
            (quote['voucher_discount'] as num?)?.toDouble() ?? 0.0;
        final quotedVoucherCode = quote['voucher_code']?.toString();

        emit(
          state.copyWith(
            status: CheckoutStatus.initial,
            clearPriceChangedFailure: true,
            serverQuote: quote,
            isCashEnabled: cashEnabled,
            cashDisabledReason: requiresTransfer
                ? AppStrings.activityDepositTransferReason
                : '',
            selectedMethod:
                requiresTransfer && state.selectedMethod == PaymentMethod.cash
                ? PaymentMethod.vodafoneCash
                : state.selectedMethod,
            selectedVoucher:
                quotedVoucherCode == null || quotedVoucherCode.isEmpty
                ? null
                : <String, dynamic>{'code': quotedVoucherCode},
            clearVoucher:
                quotedVoucherCode == null || quotedVoucherCode.isEmpty,
            discountAmount: voucherDiscount,
          ),
        );
      },
    );
  }

  Future<void> processPayment(
    CheckoutParams checkoutParams, {
    bool isArabic = false,
    XFile? receiptFile,
    String? paymentMethod,
    String? senderWalletPhone,
    String? senderAccount,
    String? transactionReference,
  }) async {
    if (_inactive ||
        _paymentInFlight ||
        state.createdBookingId != null ||
        state.status == CheckoutStatus.loading) {
      return;
    }
    if (state.priceChangedFailure != null) {
      return;
    }
    ++_quoteRequestVersion;

    final holdToken = state.holdToken ?? checkoutParams.holdToken;
    if (state.isHoldExpired || holdToken == null || holdToken.isEmpty) {
      emit(
        state.copyWith(
          status: CheckoutStatus.failure,
          errorMessage: AppStrings.holdExpiredMessage.tr(),
        ),
      );
      return;
    }

    if (checkoutParams.roomActivityIds.isNotEmpty &&
        state.serverQuote?['activity_quote_id'] == null) {
      emit(
        state.copyWith(
          status: CheckoutStatus.failure,
          errorMessage: AppStrings.activityPriceAtCheckout.tr(),
        ),
      );
      return;
    }
    _paymentInFlight = true;
    try {
      emit(
        state.copyWith(
          status: CheckoutStatus.loading,
          paymentProofUploadFailed: false,
          paymentProofAttached: false,
          isReconciledPending: false,
          clearPriceChangedFailure: true,
        ),
      );

      final method =
          (paymentMethod == null
              ? state.selectedMethod == PaymentMethod.cash
              : paymentMethod.toLowerCase() == 'cash')
          ? 'cash'
          : 'manual_transfer';

      if (method == 'cash' &&
          (state.serverQuote?['activity_quote_id'] != null ||
              checkoutParams.roomActivityIds.isNotEmpty) &&
          state.serverDepositRequired &&
          (state.serverDeposit ?? 0) > 0) {
        emit(
          state.copyWith(
            status: CheckoutStatus.failure,
            errorMessage: AppStrings.activityDepositTransferReason.tr(),
          ),
        );
        return;
      }
      final effectiveAccount =
          senderAccount ?? senderWalletPhone ?? state.senderWalletNumber;

      final voucherCode = state.selectedVoucher?['code']?.toString();
      final activityQuoteId = state.serverQuote?['activity_quote_id']
          ?.toString();

      final result = await _submitCheckoutUseCase.createCheckout(
        holdToken: holdToken,
        params: checkoutParams,
        paymentMethod: method,
        activityQuoteId: activityQuoteId,
        voucherCode: voucherCode,
        senderWalletPhone: method == 'manual_transfer'
            ? effectiveAccount
            : null,
      );

      if (_inactive) return;

      Failure? checkoutFailure;
      Map<String, dynamic>? checkoutData;
      result.fold((failure) {
        if (failure is PriceChangedFailure) {
          emit(
            state.copyWith(
              status: CheckoutStatus.failure,
              priceChangedFailure: failure,
              errorMessage: failure.message,
            ),
          );
        } else {
          checkoutFailure = failure;
        }
      }, (data) => checkoutData = data);

      if (state.priceChangedFailure != null) {
        return;
      }

      if (checkoutFailure is NetworkFailure) {
        final reconciled = await _reconcileAmbiguousCheckout(
          checkoutParams,
          method: method,
          receiptFile: receiptFile,
        );
        if (reconciled || _inactive) return;
      }

      final data = checkoutData;
      if (checkoutFailure != null || data == null) {
        emit(
          state.copyWith(
            status: CheckoutStatus.failure,
            errorMessage:
                checkoutFailure?.message ?? AppStrings.somethingWentWrong.tr(),
          ),
        );
        return;
      }

      final primaryBookingId = data['primary_booking_id']?.toString();
      final quote = data['quote'];

      if (primaryBookingId == null || primaryBookingId.isEmpty) {
        emit(
          state.copyWith(
            status: CheckoutStatus.failure,
            errorMessage: AppStrings.somethingWentWrong.tr(),
          ),
        );
        return;
      }

      await _finalizeBookingSuccess(
        primaryBookingId: primaryBookingId,
        method: method,
        receiptFile: receiptFile,
        quote: quote,
      );
    } finally {
      _paymentInFlight = false;
    }
  }

  Future<bool> _reconcileAmbiguousCheckout(
    CheckoutParams checkoutParams, {
    required String method,
    XFile? receiptFile,
  }) async {
    final reconcileResult = await _submitCheckoutUseCase
        .reconcileRecentBooking(params: checkoutParams);
    if (_inactive) return true;

    String? reconciledId;
    reconcileResult.fold((_) {}, (id) => reconciledId = id);
    if (reconciledId == null || reconciledId!.isEmpty) {
      return false;
    }

    await _finalizeBookingSuccess(
      primaryBookingId: reconciledId!,
      method: method,
      receiptFile: receiptFile,
      isReconciledPending: true,
    );
    return true;
  }

  Future<void> _finalizeBookingSuccess({
    required String primaryBookingId,
    required String method,
    XFile? receiptFile,
    dynamic quote,
    bool isReconciledPending = false,
  }) async {
    _clearLocalHold();

    if (receiptFile != null && method == 'manual_transfer') {
      final proofResult = await _submitCheckoutUseCase.uploadAndAttachProof(
        bookingId: primaryBookingId,
        receiptFile: receiptFile,
      );
      if (_inactive) return;

      proofResult.fold(
        (failure) {
          AppLogger.error(
            'Payment proof attach failed for booking $primaryBookingId: ${failure.message}',
          );
          // The authoritative checkout already committed the booking. Treat
          // the receipt as a follow-up failure so the user cannot mistake an
          // existing booking for a failed checkout and submit it again.
          emit(
            state.copyWith(
              createdBookingId: primaryBookingId,
              paymentProofUploadFailed: true,
            ),
          );
        },
        (_) => emit(state.copyWith(paymentProofAttached: true)),
      );
    }

    if (quote is Map) {
      emit(state.copyWith(serverQuote: Map<String, dynamic>.from(quote)));
    }

    listenToBookingStatus(primaryBookingId);

    emit(
      state.copyWith(
        status: CheckoutStatus.success,
        createdBookingId: primaryBookingId,
        isReconciledPending: isReconciledPending,
      ),
    );
  }
}
