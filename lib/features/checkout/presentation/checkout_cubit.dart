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
import 'package:playspot/features/home/data/models/lounge_model.dart';
import 'package:playspot/features/my_bookings/data/models/booking_model.dart';

import 'checkout_state.dart';

class CheckoutCubit extends Cubit<CheckoutState> {
  static const int transferHoldMinutes = 30;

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

    final hasVodafoneCash = LoungeModel.hasTransferWallet(lounge);
    final hasInstaPay = LoungeModel.hasTransferInstaPay(lounge);
    final allowCash = lounge.allowCashPayment;
    var isCashEnabled = true;

    if (allowCash && lounge.requirePrepaidFirstTime && userBookingsCount == 0) {
      isCashEnabled = false;
    }

    final cashAvailable = allowCash && isCashEnabled;
    final currentSupported = switch (state.selectedMethod) {
      PaymentMethod.vodafoneCash => hasVodafoneCash || !hasInstaPay,
      PaymentMethod.instaPay => hasInstaPay,
      PaymentMethod.cash => cashAvailable,
    };

    var defaultMethod = state.selectedMethod;
    if (!currentSupported) {
      if (hasInstaPay && !hasVodafoneCash) {
        defaultMethod = PaymentMethod.instaPay;
      } else {
        defaultMethod = PaymentMethod.vodafoneCash;
      }
    }

    emit(
      state.copyWith(
        allowCashPayment: allowCash,
        isCashEnabled: isCashEnabled,
        hasVodafoneCash: hasVodafoneCash,
        hasInstaPay: hasInstaPay,
        completedBookingsCount: userBookingsCount,
        selectedMethod: defaultMethod,
      ),
    );

    await _refreshServerQuote();
  }

  void selectPaymentMethod(PaymentMethod method) {
    if (_inactive || _paymentInFlight || state.createdBookingId != null) return;
    if (!state.isMethodSupported(method)) {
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

  void saveTransferDraft({
    String? senderAccount,
    String? transactionReference,
    XFile? receiptFile,
    String? transferMethod,
    bool clearReceipt = false,
  }) {
    if (_inactive || state.createdBookingId != null) return;
    emit(
      state.copyWith(
        senderWalletNumber: senderAccount?.trim(),
        transactionReference: transactionReference?.trim(),
        pendingReceiptFile: receiptFile,
        clearPendingReceipt: clearReceipt,
        draftTransferMethod: transferMethod,
      ),
    );
  }

  /// Synchronous entry point for widgets so opening the transfer sheet works
  /// cleanly with both real Cubits and unstubbed MockCubits in widget tests.
  void requestExtendHoldForTransfer([CheckoutParams? params]) {
    unawaited(extendHoldForTransfer(params));
  }

  /// Extends the active hold to [transferHoldMinutes] (30 min SQL cap) when the
  /// manual-transfer sheet opens so leaving the app to send money does not
  /// expire a 10-minute hold prematurely.
  Future<void> extendHoldForTransfer([CheckoutParams? params]) async {
    if (_inactive || _paymentInFlight || state.createdBookingId != null) return;
    final effectiveParams = params ?? _checkoutParams;
    if (effectiveParams == null) return;
    _checkoutParams ??= effectiveParams;

    // Avoid redundant re-extension if already extended well past 10 minutes.
    if (!state.isHoldExpired &&
        state.holdToken != null &&
        state.remainingSeconds > 660) {
      return;
    }

    final acquired = await _acquireAndBindHold(
      effectiveParams,
      holdMinutes: transferHoldMinutes,
    );
    if (_inactive) return;

    if (!acquired && state.isHoldExpired) {
      final hasDraft =
          state.pendingReceiptFile != null ||
          (state.transactionReference?.isNotEmpty ?? false) ||
          (state.senderWalletNumber?.isNotEmpty ?? false);
      emit(
        state.copyWith(
          status: CheckoutStatus.failure,
          clearHold: true,
          isHoldExpired: true,
          isSlotTaken: true,
          remainingSeconds: 0,
          errorMessage: hasDraft
              ? AppStrings.slotTakenTransferSaved.tr()
              : AppStrings.slotTakenMessage.tr(),
        ),
      );
    }
  }

  /// Ensures an active hold before submitting transfer proof. If the hold
  /// expired while the customer was transferring money, attempts to re-acquire
  /// the slot before failing.
  Future<bool> ensureHoldForTransferSubmit([CheckoutParams? params]) async {
    if (_inactive || _paymentInFlight || state.createdBookingId != null) {
      return false;
    }
    final effectiveParams = params ?? _checkoutParams;
    if (effectiveParams == null) return false;
    _checkoutParams ??= effectiveParams;
    return _ensureHoldBeforeSubmit(
      effectiveParams,
      hasTransferDraft: true,
      holdMinutes: transferHoldMinutes,
    );
  }

  void listenToBookingStatus(String bookingId) {
    if (_inactive) return;
    _realtimeSubscription?.cancel();
    final subscriptionVersion = ++_bookingStatusVersion;
    emit(
      state.copyWith(
        createdBookingId: bookingId,
        isRealtimeDisconnected: false,
      ),
    );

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
              isRealtimeDisconnected: false,
            ),
          );
        } else if (updatedBooking.status == BookingStatus.cancelled) {
          emit(
            state.copyWith(
              liveBookingStatus: BookingStatus.cancelled,
              isRealtimeDisconnected: false,
              rejectionReason:
                  updatedBooking.rejectionReason ??
                  updatedBooking.cancellationReason ??
                  AppStrings.bookingRejectedByLounge.tr(),
            ),
          );
        } else {
          emit(
            state.copyWith(
              liveBookingStatus: updatedBooking.status,
              isRealtimeDisconnected: false,
            ),
          );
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

        // M-02: Once a booking is created, never overwrite success with a
        // failure state when the realtime socket drops. Surface a soft banner
        // flag so the customer can manually refresh status instead.
        if (state.createdBookingId != null) {
          emit(state.copyWith(isRealtimeDisconnected: true));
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

  /// Manually restarts the realtime booking-status stream after a socket drop.
  void refreshBookingStatus() {
    final bookingId = state.createdBookingId;
    if (_inactive || bookingId == null || bookingId.isEmpty) return;
    listenToBookingStatus(bookingId);
  }

  Future<void> applyVoucher(String code) async {
    if (_inactive || _paymentInFlight || state.createdBookingId != null) return;
    final cleanCode = code.trim().toUpperCase();
    if (cleanCode.isEmpty) return;

    unawaited(HapticFeedback.mediumImpact());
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
    unawaited(HapticFeedback.lightImpact());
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
          errorMessage:
              holdFailureMessage ?? AppStrings.holdExpiredMessage.tr(),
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

  Future<bool> _acquireAndBindHold(
    CheckoutParams params, {
    required int holdMinutes,
    bool checkPriceDrift = false,
  }) async {
    final roomIds = (params.rooms.isNotEmpty ? params.rooms : [params.room])
        .map((r) => r.id)
        .toList();
    final startTime = params.effectiveStartAt;
    final endTime = startTime.add(Duration(minutes: params.duration));

    final holdResult = await _manageHoldUseCase.acquire(
      roomIds: roomIds,
      startTime: startTime,
      endTime: endTime,
      holdMinutes: holdMinutes,
    );
    if (_inactive) return false;

    Map<String, dynamic>? holdData;
    holdResult.fold((_) {}, (data) => holdData = data);

    final token = holdData?['hold_token']?.toString();
    final expiresAt = DateTime.tryParse(
      holdData?['hold_expires_at']?.toString() ??
          holdData?['expires_at']?.toString() ??
          '',
    );

    if (holdData?['success'] != true ||
        token == null ||
        token.isEmpty ||
        expiresAt == null ||
        !expiresAt.isAfter(DateTime.now())) {
      return false;
    }

    emit(state.copyWith(isSlotTaken: false));
    _startHoldTimerUntil(expiresAt, token);

    final previousTotal = state.serverFinalTotal;
    final requestVersion = ++_quoteRequestVersion;
    final quoteResult = await _quoteCheckoutUseCase(
      holdToken: token,
      params: params,
      voucherCode: state.selectedVoucher?['code']?.toString(),
    );
    if (_inactive || requestVersion != _quoteRequestVersion) return true;

    var quoteAcceptable = true;
    quoteResult.fold((_) {}, (quote) {
      final newTotal = (quote['final_total'] as num?)?.toDouble();
      if (checkPriceDrift &&
          previousTotal != null &&
          newTotal != null &&
          (previousTotal - newTotal).abs() > 0.009) {
        emit(
          state.copyWith(
            status: CheckoutStatus.failure,
            priceChangedFailure: PriceChangedFailure(
              message: AppStrings.priceUpdatedDesc,
              oldPrice: previousTotal,
              newPrice: newTotal,
            ),
            errorMessage: AppStrings.priceUpdatedDesc,
          ),
        );
        quoteAcceptable = false;
        return;
      }
      final voucherDiscount =
          (quote['voucher_discount'] as num?)?.toDouble() ??
          state.discountAmount;
      emit(state.copyWith(serverQuote: quote, discountAmount: voucherDiscount));
    });

    return quoteAcceptable;
  }

  Future<bool> _ensureHoldBeforeSubmit(
    CheckoutParams checkoutParams, {
    required bool hasTransferDraft,
    required int holdMinutes,
  }) async {
    final currentToken = state.holdToken ?? checkoutParams.holdToken;
    final currentExpiresAt =
        state.holdExpiresAt ?? checkoutParams.holdExpiresAt;
    final isExpired =
        state.isHoldExpired ||
        currentToken == null ||
        currentToken.isEmpty ||
        (currentExpiresAt != null && !currentExpiresAt.isAfter(DateTime.now()));

    if (!isExpired) {
      return true;
    }

    final reacquired = await _acquireAndBindHold(
      checkoutParams,
      holdMinutes: holdMinutes,
      checkPriceDrift: true,
    );
    if (_inactive) return false;
    if (state.priceChangedFailure != null) return false;

    if (!reacquired) {
      _holdTimer?.cancel();
      emit(
        state.copyWith(
          status: CheckoutStatus.failure,
          clearHold: true,
          isHoldExpired: true,
          isSlotTaken: true,
          remainingSeconds: 0,
          errorMessage: hasTransferDraft
              ? AppStrings.slotTakenTransferSaved.tr()
              : AppStrings.slotTakenMessage.tr(),
        ),
      );
      return false;
    }

    return true;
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
    _checkoutParams ??= checkoutParams;
    ++_quoteRequestVersion;

    // Persist any customer-entered transfer proof/reference immediately so a
    // failed hold re-acquisition or retry never loses what they already typed.
    final incomingAccount = (senderAccount ?? senderWalletPhone)?.trim();
    final incomingRef = transactionReference?.trim();
    if (receiptFile != null ||
        (incomingAccount != null && incomingAccount.isNotEmpty) ||
        (incomingRef != null && incomingRef.isNotEmpty)) {
      emit(
        state.copyWith(
          senderWalletNumber:
              incomingAccount != null && incomingAccount.isNotEmpty
              ? incomingAccount
              : null,
          transactionReference: incomingRef != null && incomingRef.isNotEmpty
              ? incomingRef
              : null,
          pendingReceiptFile: receiptFile,
        ),
      );
    }

    final effectiveReceipt = receiptFile ?? state.pendingReceiptFile;
    final effectiveAccount =
        incomingAccount != null && incomingAccount.isNotEmpty
        ? incomingAccount
        : state.senderWalletNumber;
    final effectiveRef = incomingRef != null && incomingRef.isNotEmpty
        ? incomingRef
        : state.transactionReference;
    final method =
        (paymentMethod == null
            ? state.selectedMethod == PaymentMethod.cash
            : paymentMethod.toLowerCase() == 'cash')
        ? 'cash'
        : 'manual_transfer';
    final hasTransferDraft =
        method == 'manual_transfer' &&
        (effectiveReceipt != null ||
            (effectiveRef != null && effectiveRef.isNotEmpty) ||
            (effectiveAccount != null && effectiveAccount.isNotEmpty));

    _paymentInFlight = true;
    try {
      final holdReady = await _ensureHoldBeforeSubmit(
        checkoutParams,
        hasTransferDraft: hasTransferDraft,
        holdMinutes: method == 'manual_transfer' ? transferHoldMinutes : 10,
      );
      if (!holdReady || _inactive) {
        return;
      }

      var holdToken = state.holdToken ?? checkoutParams.holdToken;
      if (holdToken == null || holdToken.isEmpty) {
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

      emit(
        state.copyWith(
          status: CheckoutStatus.loading,
          paymentProofUploadFailed: false,
          paymentProofAttached: false,
          isSlotTaken: false,
          isReconciledPending: false,
          clearErrorMessage: true,
          clearPriceChangedFailure: true,
        ),
      );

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

      final agreedOldPrice = state.serverFinalTotal ?? 0.0;
      final voucherCode = state.selectedVoucher?['code']?.toString();
      var activityQuoteId = state.serverQuote?['activity_quote_id']?.toString();

      var result = await _submitCheckoutUseCase.createCheckout(
        holdToken: holdToken,
        params: checkoutParams,
        paymentMethod: method,
        activityQuoteId: activityQuoteId,
        voucherCode: voucherCode,
        senderWalletPhone: method == 'manual_transfer'
            ? effectiveAccount
            : null,
        transactionReference: method == 'manual_transfer' ? effectiveRef : null,
      );

      if (_inactive) return;

      Failure? checkoutFailure;
      Map<String, dynamic>? checkoutData;
      result.fold(
        (failure) => checkoutFailure = failure,
        (data) => checkoutData = data,
      );

      if (await _handlePriceChangedIfNeeded(
        checkoutFailure,
        holdToken: holdToken,
        params: checkoutParams,
        agreedOldPrice: agreedOldPrice,
        voucherCode: voucherCode,
      )) {
        return;
      }
      var checkoutError = checkoutFailure?.message;

      // If the hold expired on the server between local validation and RPC
      // execution, attempt a single hold re-acquisition before failing.
      if (checkoutError != null &&
          checkoutError.toUpperCase().contains('BOOKING_HOLD_EXPIRED')) {
        emit(state.copyWith(isHoldExpired: true, remainingSeconds: 0));
        final reacquired = await _ensureHoldBeforeSubmit(
          checkoutParams,
          hasTransferDraft: hasTransferDraft,
          holdMinutes: method == 'manual_transfer' ? transferHoldMinutes : 10,
        );
        if (!reacquired || _inactive) {
          return;
        }
        holdToken = state.holdToken ?? holdToken;
        activityQuoteId = state.serverQuote?['activity_quote_id']?.toString();
        checkoutFailure = null;
        checkoutError = null;
        result = await _submitCheckoutUseCase.createCheckout(
          holdToken: holdToken,
          params: checkoutParams,
          paymentMethod: method,
          activityQuoteId: activityQuoteId,
          voucherCode: voucherCode,
          senderWalletPhone: method == 'manual_transfer'
              ? effectiveAccount
              : null,
          transactionReference: method == 'manual_transfer'
              ? effectiveRef
              : null,
        );
        if (_inactive) return;
        result.fold(
          (failure) => checkoutFailure = failure,
          (data) => checkoutData = data,
        );
        if (await _handlePriceChangedIfNeeded(
          checkoutFailure,
          holdToken: holdToken,
          params: checkoutParams,
          agreedOldPrice: agreedOldPrice,
          voucherCode: voucherCode,
        )) {
          return;
        }
        checkoutError = checkoutFailure?.message;
      }

      if (checkoutFailure is NetworkFailure) {
        final reconciled = await _reconcileAmbiguousCheckout(
          checkoutParams,
          method: method,
          receiptFile: effectiveReceipt,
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
        receiptFile: effectiveReceipt,
        quote: quote,
      );
    } finally {
      _paymentInFlight = false;
    }
  }

  Future<bool> _handlePriceChangedIfNeeded(
    Failure? failure, {
    required String holdToken,
    required CheckoutParams params,
    required double agreedOldPrice,
    String? voucherCode,
  }) async {
    if (failure is! PriceChangedFailure) return false;
    final baseFailure = failure;

    final resolvedOld = baseFailure.oldPrice > 0
        ? baseFailure.oldPrice
        : agreedOldPrice;
    var resolvedNew = baseFailure.newPrice;
    if (resolvedNew <= 0) {
      final quoteResult = await _quoteCheckoutUseCase(
        holdToken: holdToken,
        params: params,
        voucherCode: voucherCode,
      );
      if (_inactive) return true;
      quoteResult.fold((_) {}, (quote) {
        resolvedNew = (quote['final_total'] as num?)?.toDouble() ?? 0.0;
      });
    }

    final enriched = PriceChangedFailure(
      message: baseFailure.message,
      oldPrice: resolvedOld,
      newPrice: resolvedNew,
      newQuote: baseFailure.newQuote,
    );
    emit(
      state.copyWith(
        status: CheckoutStatus.failure,
        priceChangedFailure: enriched,
        errorMessage: enriched.message,
      ),
    );
    return true;
  }

  Future<bool> _reconcileAmbiguousCheckout(
    CheckoutParams checkoutParams, {
    required String method,
    XFile? receiptFile,
  }) async {
    final reconcileResult = await _submitCheckoutUseCase.reconcileRecentBooking(
      params: checkoutParams,
    );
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

      proofResult.fold((failure) {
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
      }, (_) => emit(state.copyWith(paymentProofAttached: true)));
    }

    if (quote is Map) {
      emit(state.copyWith(serverQuote: Map<String, dynamic>.from(quote)));
    }

    listenToBookingStatus(primaryBookingId);

    emit(
      state.copyWith(
        status: CheckoutStatus.success,
        createdBookingId: primaryBookingId,
        clearTransferDraft: true,
        isSlotTaken: false,
        isReconciledPending: isReconciledPending,
      ),
    );
  }
}
