part of 'active_session_cubit.dart';

extension _ActiveSessionStream on ActiveSessionCubit {
  void _subscribeToRealtime(String bookingId) {
    if (_subscribedBookingId == bookingId && _realtimeSubscription != null) {
      return;
    }

    dev.log(
      "[LIVESESSION_CUBIT] Subscribing to Realtime stream for booking: $bookingId",
    );
    _subscribedBookingId = bookingId;
    _realtimeSubscription?.cancel();

    _realtimeSubscription = subscribeWithRetry(
      streamFactory: () => _streamActiveSessionUseCase(bookingId),
      onData: (updatedSession) {
        if (isClosed || _subscribedBookingId != bookingId) return;
        ++_sessionLoadVersion;
        dev.log(
          "[LIVESESSION_CUBIT] REALTIME EVENT for $bookingId: status=${updatedSession.status}, end_time=${updatedSession.endTime}",
        );
        if (!_finishTerminalSession(updatedSession)) {
          dev.log(
            "[LIVESESSION_CUBIT] Realtime update applied directly without re-fetching...",
          );
          final currentSession = state.session;
          final mergedSession = updatedSession.copyWith(
            loungeName: updatedSession.loungeName.isNotEmpty
                ? updatedSession.loungeName
                : currentSession?.loungeName ?? '',
            roomName: updatedSession.roomName.isNotEmpty
                ? updatedSession.roomName
                : currentSession?.roomName ?? '',
            orders: updatedSession.orders.isNotEmpty
                ? updatedSession.orders
                : currentSession?.orders ?? const [],
          );

          _publish(
            state.copyWith(
              status: ActiveSessionStatus.loaded,
              session: mergedSession,
            ),
          );

          _syncLiveActivity(mergedSession);
        }
      },
      onError: (err) {
        dev.log("[LIVESESSION_CUBIT] REALTIME STREAM ERROR: $err");
      },
      isClosedCheck: () => isClosed || _subscribedBookingId != bookingId,
      retryDelay: const Duration(seconds: 3),
      tag: 'LIVESESSION_REALTIME',
    );
  }
}
