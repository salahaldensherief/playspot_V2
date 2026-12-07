import 'package:dartz/dartz.dart' hide State;
import '../../../art_core/app_strings.dart';
import 'dart:async';
import 'dart:developer' as dev;
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:playspot/core/services/play_spot_live_activity_service.dart';
import 'package:playspot/core/mixins/realtime_watcher_mixin.dart';
import '../../../../core/constants/booking_status.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/notifications/local_notification_service.dart';
import '../../../../core/notifications/native_notification_service.dart';
import '../domain/entities/active_session.dart';
import '../domain/entities/order_item.dart';
import '../domain/entities/out_of_stock_item.dart';
import '../domain/entities/upsell_suggestion.dart';
import '../domain/usecases/get_active_session_usecase.dart';
import '../domain/usecases/get_canteen_menu_usecase.dart';
import '../domain/usecases/get_upsell_suggestions_usecase.dart';
import '../domain/usecases/place_session_order_usecase.dart';
import '../domain/usecases/record_upsell_event_usecase.dart';
import '../domain/usecases/request_session_extension_usecase.dart';
import '../domain/usecases/request_staff_assistance_usecase.dart';
import '../domain/usecases/stream_active_session_usecase.dart';
import '../domain/usecases/submit_lounge_review_usecase.dart';
import '../domain/usecases/watch_user_active_session_usecase.dart';
import 'active_session_state.dart';
import 'package:get_storage/get_storage.dart';
import '../../../../core/cache/caching_key.dart';

part 'active_session_stream.dart';
part 'active_session_menu.dart';
part 'active_session_upsell.dart';
part 'active_session_extension.dart';
part 'active_session_review.dart';
part 'active_session_order.dart';

class ActiveSessionCubit extends Cubit<ActiveSessionState>
    with RealtimeWatcherMixin {
  final GetActiveSessionUseCase _getActiveSessionUseCase;
  final WatchUserActiveSessionUseCase _watchUserActiveSessionUseCase;
  final StreamActiveSessionUseCase _streamActiveSessionUseCase;
  final RequestSessionExtensionUseCase _requestSessionExtensionUseCase;
  final PlaceSessionOrderUseCase _placeSessionOrderUseCase;
  final GetCanteenMenuUseCase _getCanteenMenuUseCase;
  final GetUpsellSuggestionsUseCase _getUpsellSuggestionsUseCase;
  final RecordUpsellEventUseCase _recordUpsellEventUseCase;
  final RequestStaffAssistanceUseCase _requestStaffAssistanceUseCase;
  final SubmitLoungeReviewUseCase _submitLoungeReviewUseCase;

  final Set<String> _reviewSubmissions = {};
  final Set<String> _reviewPromptBookings = {};
  final Set<String> _confirmedReviews = {};

  StreamSubscription? _realtimeSubscription;
  StreamSubscription? _userSessionsSubscription;
  String? _subscribedBookingId;
  int _sessionLoadVersion = 0;
  int _menuLoadVersion = 0;
  String? _loadedMenuLoungeId;
  int _upsellLoadVersion = 0;
  int _sessionEpoch = 0;
  String? _pendingBookingId;
  String? _requestedMenuLoungeId;

  ActiveSessionCubit({
    required GetActiveSessionUseCase getActiveSessionUseCase,
    required WatchUserActiveSessionUseCase watchUserActiveSessionUseCase,
    required StreamActiveSessionUseCase streamActiveSessionUseCase,
    required RequestSessionExtensionUseCase requestSessionExtensionUseCase,
    required PlaceSessionOrderUseCase placeSessionOrderUseCase,
    required GetCanteenMenuUseCase getCanteenMenuUseCase,
    required GetUpsellSuggestionsUseCase getUpsellSuggestionsUseCase,
    required RecordUpsellEventUseCase recordUpsellEventUseCase,
    required RequestStaffAssistanceUseCase requestStaffAssistanceUseCase,
    required SubmitLoungeReviewUseCase submitLoungeReviewUseCase,
  }) : _getActiveSessionUseCase = getActiveSessionUseCase,
       _watchUserActiveSessionUseCase = watchUserActiveSessionUseCase,
       _streamActiveSessionUseCase = streamActiveSessionUseCase,
       _requestSessionExtensionUseCase = requestSessionExtensionUseCase,
       _placeSessionOrderUseCase = placeSessionOrderUseCase,
       _getCanteenMenuUseCase = getCanteenMenuUseCase,
       _getUpsellSuggestionsUseCase = getUpsellSuggestionsUseCase,
       _recordUpsellEventUseCase = recordUpsellEventUseCase,
       _requestStaffAssistanceUseCase = requestStaffAssistanceUseCase,
       _submitLoungeReviewUseCase = submitLoungeReviewUseCase,
       super(const ActiveSessionState()) {
    _watchUserSessions();
  }

  void _watchUserSessions() {
    _userSessionsSubscription?.cancel();
    _userSessionsSubscription = subscribeWithRetry(
      streamFactory: () => _watchUserActiveSessionUseCase(),
      onData: (activeSession) {
        if (isClosed) return;
        if (activeSession == null) {
          _clearSession();
          return;
        }
        if (activeSession != null) {
          dev.log(
            "[LIVESESSION_CUBIT] Watch Stream detected active session: ${activeSession.bookingId}",
          );
          final currentSession = state.session;
          if (currentSession == null ||
              currentSession.bookingId != activeSession.bookingId ||
              state.status != ActiveSessionStatus.loaded) {
            if (_pendingBookingId == activeSession.bookingId) return;
            loadActiveSession(bookingId: activeSession.bookingId);
          }
        }
      },
      onError: (err) {
        dev.log("[LIVESESSION_CUBIT] WATCH USER SESSIONS STREAM ERROR: $err");
      },
      isClosedCheck: () => isClosed,
      retryDelay: const Duration(seconds: 5),
      tag: 'LIVESESSION_WATCH_USER',
    );
  }

  /// Returns the server-quoted extension cost when available, falling back
  /// to the entity estimate only before quotes have loaded.
  double calculateExtensionCost(int additionalMinutes) {
    final quoted = state.extensionQuotes[additionalMinutes];
    if (quoted != null) return quoted;
    final session = state.session ?? state.completedSession;
    if (session == null) return 0.0;
    return session.calculateExtensionCost(additionalMinutes);
  }

  /// S-16: Fetches authoritative server extension quote from quote_booking_extension.
  Future<double?> loadExtensionQuote(int requestedMinutes) async {
    final session = state.session;
    if (isClosed ||
        session == null ||
        session.isOpenTime ||
        requestedMinutes <= 0) {
      return null;
    }
    try {
      final result = await _requestSessionExtensionUseCase.quote(
        bookingId: session.bookingId,
        requestedMinutes: requestedMinutes,
      );
      if (isClosed || state.session?.bookingId != session.bookingId) {
        return null;
      }
      final double? quotedCost = result.fold<double?>((_) => null, (cost) {
        if (cost != null) {
          emit(
            state.copyWith(
              extensionQuotes: {
                ...state.extensionQuotes,
                requestedMinutes: cost,
              },
            ),
          );
        }
        return cost;
      });
      return quotedCost;
    } catch (_) {
      return null;
    }
  }

  bool _hasBeenReviewed(String bookingId) {
    final rawList =
        GetStorage().read<List>(CachingKey.confirmedReviewedBookings) ?? [];
    return _confirmedReviews.contains(bookingId) || rawList.contains(bookingId);
  }

  Future<void> _markAsReviewed(String bookingId) async {
    _confirmedReviews.add(bookingId);
    try {
      final rawList =
          GetStorage().read<List>(CachingKey.confirmedReviewedBookings) ?? [];
      if (!rawList.contains(bookingId)) {
        await GetStorage().write(CachingKey.confirmedReviewedBookings, [
          ...rawList,
          bookingId,
        ]);
      }
    } catch (_) {
      // The backend review has already succeeded; local cache is best effort.
      dev.log('[LIVESESSION_CUBIT] Review persisted; local cache write failed');
    }
  }

  void releaseReviewPrompt(String bookingId) {
    _reviewPromptBookings.remove(bookingId);
    if (!isClosed && state.pendingReviewSession?.bookingId == bookingId) {
      emit(state.copyWith(pendingReviewSession: null));
    }
  }

  Future<void> loadActiveSession({String? bookingId}) async {
    dev.log("[LIVESESSION_CUBIT] LOAD_ACTIVE_SESSION: bookingId=$bookingId");
    if (isClosed) return;
    final loadVersion = ++_sessionLoadVersion;
    if (bookingId != null && bookingId != state.session?.bookingId) {
      _resetSessionScope();
      emit(const ActiveSessionState(status: ActiveSessionStatus.loading));
    }
    _pendingBookingId = bookingId;
    if (state.status != ActiveSessionStatus.loaded) {
      emit(state.copyWith(status: ActiveSessionStatus.loading));
    }

    final result = await _getActiveSessionUseCase(bookingId: bookingId);

    if (isClosed || loadVersion != _sessionLoadVersion) return;
    _pendingBookingId = null;

    result.fold(
      (failure) {
        dev.log(
          "[LIVESESSION_CUBIT] LOAD_ACTIVE_SESSION FAILURE: ${failure.message}",
        );
        emit(
          state.copyWith(
            status: state.session == null
                ? ActiveSessionStatus.error
                : ActiveSessionStatus.loaded,
            errorMessage: failure.message,
          ),
        );
      },
      (session) {
        if (session == null) {
          dev.log(
            "[LIVESESSION_CUBIT] LOAD_ACTIVE_SESSION EMPTY: No session found",
          );
          _clearSession();
          LocalNotificationService.instance.cancelActiveSessionNotification();
          NativeNotificationService.instance.cancelCustomNotification();
          PlaySpotLiveActivityService.instance.endActivity();
        } else if (_finishTerminalSession(session)) {
          return;
        } else {
          if (state.session?.bookingId != session.bookingId) {
            _resetSessionScope();
          }
          dev.log(
            "[LIVESESSION_CUBIT] LOAD_ACTIVE_SESSION LOADED: bookingId=${session.bookingId}, status=${session.status}",
          );
          emit(
            (state.session?.bookingId == session.bookingId
                    ? state
                    : const ActiveSessionState())
                .copyWith(
                  status: ActiveSessionStatus.loaded,
                  session: session,
                  errorMessage: null,
                ),
          );
          _subscribeToRealtime(session.bookingId);
          loadMenu(session.loungeId);
          loadUpsellSuggestions(session.bookingId);
          if (!session.isOpenTime) {
            for (final mins in const [15, 30, 60]) {
              unawaited(loadExtensionQuote(mins));
            }
          }
          _syncLiveActivity(session);
        }
      },
    );
  }

  void _syncLiveActivity(
    ActiveSession session, {
    String fallbackLounge = 'Lounge',
  }) {
    try {
      if (session.isOpenTime) {
        LocalNotificationService.instance.cancelActiveSessionNotification();
        NativeNotificationService.instance.cancelCustomNotification();
        PlaySpotLiveActivityService.instance.endActivity();
      } else {
        final remaining = session.endTime.difference(session.serverNow);
        final deviceAdjustedEndTime = DateTime.now().add(remaining);
        PlaySpotLiveActivityService.instance.startActivity(
          sessionId: session.bookingId,
          hallName: session.loungeName.isNotEmpty
              ? session.loungeName
              : 'PlaySpot Lounge',
          deviceName: session.deviceName.isNotEmpty
              ? session.deviceName
              : session.roomName,
          endTimeTimestamp:
              deviceAdjustedEndTime.millisecondsSinceEpoch ~/ 1000,
        );

        final notificationId = session.bookingId.hashCode.abs() & 0x7FFFFFFF;
        LocalNotificationService.instance.scheduleSessionExpiryWarning(
          id: notificationId,
          loungeName: session.loungeName.isNotEmpty
              ? session.loungeName
              : fallbackLounge,
          expiryTime: deviceAdjustedEndTime,
        );
      }
    } catch (e) {
      dev.log('[LIVESESSION_CUBIT] Live activity sync skipped: $e');
    }
  }

  void clearUnavailableItems() {
    emit(state.copyWith(unavailableItems: []));
  }

  void _publish(ActiveSessionState next) => emit(next);
  Future<void> loadMenu(String loungeId, {bool forceRefresh = false}) =>
      _loadMenuImpl(loungeId, forceRefresh: forceRefresh);
  Future<void> loadUpsellSuggestions(String bookingId) =>
      _loadUpsellSuggestionsImpl(bookingId);
  Future<void> recordUpsellImpression(UpsellSuggestion suggestion) =>
      _recordUpsellImpressionImpl(suggestion);
  Future<void> dismissUpsellSuggestion(UpsellSuggestion suggestion) =>
      _dismissUpsellSuggestionImpl(suggestion);
  Future<void> acceptUpsellSuggestion(
    UpsellSuggestion suggestion, {
    String? orderId,
    double? amount,
  }) =>
      _acceptUpsellSuggestionImpl(suggestion, orderId: orderId, amount: amount);
  Future<void> extendTime(int additionalMinutes, [double? precalculatedCost]) =>
      requestExtension(additionalMinutes);
  Future<void> requestExtension(int requestedMinutes) =>
      _requestExtensionImpl(requestedMinutes);
  Future<void> requestStaffAssistance(String type, String? notes) =>
      _requestStaffAssistanceImpl(type, notes);
  Future<Either<Failure, void>> submitReview({
    required double rating,
    String? comment,
    ActiveSession? reviewSession,
  }) => _submitReviewImpl(
    rating: rating,
    comment: comment,
    reviewSession: reviewSession,
  );
  Future<void> placeOrder(List<OrderItem> items) => _placeOrderImpl(items);

  @override
  Future<void> close() async {
    ++_sessionLoadVersion;
    _resetSessionScope();
    await _userSessionsSubscription?.cancel();
    await super.close();
  }

  void _resetSessionScope() {
    ++_sessionEpoch;
    ++_menuLoadVersion;
    ++_upsellLoadVersion;
    _requestedMenuLoungeId = null;
    _loadedMenuLoungeId = null;
    _pendingBookingId = null;
    _subscribedBookingId = null;
    _realtimeSubscription?.cancel();
    _realtimeSubscription = null;
  }

  void _clearSession({
    ActiveSession? completed,
    ActiveSession? pendingReviewSession,
  }) {
    ++_sessionLoadVersion;
    _resetSessionScope();
    emit(
      ActiveSessionState(
        status: ActiveSessionStatus.empty,
        completedSession: completed,
        pendingReviewSession: pendingReviewSession,
      ),
    );
  }

  bool _finishTerminalSession(ActiveSession session) {
    final status = BookingStatus.fromString(session.status);
    if (status != BookingStatus.completed &&
        status != BookingStatus.cancelled) {
      return false;
    }
    final current = state.session;
    final ended = session.copyWith(
      loungeName: session.loungeName.isNotEmpty
          ? session.loungeName
          : current?.loungeName ?? '',
      roomName: session.roomName.isNotEmpty
          ? session.roomName
          : current?.roomName ?? '',
    );
    LocalNotificationService.instance.cancelActiveSessionNotification();
    NativeNotificationService.instance.cancelCustomNotification();
    PlaySpotLiveActivityService.instance.endActivity();
    ActiveSession? reviewSession;
    if (status == BookingStatus.completed &&
        !isClosed &&
        !_hasBeenReviewed(ended.bookingId) &&
        _reviewPromptBookings.add(ended.bookingId)) {
      reviewSession = ended;
    }
    _clearSession(completed: ended, pendingReviewSession: reviewSession);
    return true;
  }
}
