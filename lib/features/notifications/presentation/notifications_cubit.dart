import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:playspot/art_core/widgets/notifications/game_hud_toast.dart';
import 'package:playspot/core/models/paginated_response.dart';
import 'package:playspot/features/notifications/data/models/notification_model.dart';
import 'package:playspot/features/notifications/domain/repositories/notifications_repository.dart';
import 'notifications_state.dart';

class NotificationsCubit extends Cubit<NotificationsState> {
  static const int _pageSize = 20;
  final NotificationsRepository _repository;
  StreamSubscription? _subscription;
  String? _lastLang;
  int _requestVersion = 0;
  bool _closing = false;
  bool get _inactive => _closing || isClosed;

  // Set to track processed active session IDs so navigation triggers only once per session
  final Set<String> _processedActiveSessionIds = {};

  NotificationsCubit(this._repository) : super(const NotificationsState());

  /// N-07: Called at shell startup so the bell badge shows the true server
  /// unread count before NotificationsScreen is ever opened, and stays fresh
  /// via realtime inserts.
  Future<void> initializeUnreadAndRealtime(String lang) async {
    if (_inactive) return;
    _lastLang = lang;
    _subscribeToNotifications();
    await loadUnreadCount();
  }

  Future<void> loadUnreadCount() async {
    if (_inactive) return;
    final result = await _repository.getUnreadCount();
    if (_inactive) return;
    result.fold((_) {}, (count) {
      if (!isClosed) {
        emit(state.copyWith(serverUnreadCount: count));
      }
    });
  }

  void getNotifications(String lang, {bool silent = false}) {
    loadNotifications(lang, silent: silent);
  }

  Future<void> loadNotifications(String lang, {bool silent = false}) async {
    if (_inactive) return;
    final requestVersion = ++_requestVersion;
    _lastLang = lang;
    if (silent && state.isLoadingMore) {
      emit(state.copyWith(isLoadingMore: false));
    }
    if (!silent && !isClosed) {
      emit(
        state.copyWith(
          status: NotificationsStatus.loading,
          page: 1,
          hasMore: true,
        ),
      );
    }

    final result = await _repository.getNotifications(
      lang,
      page: 1,
      pageSize: _pageSize,
    );

    if (_inactive || requestVersion != _requestVersion) return;

    result.fold(
      (failure) {
        if (!isClosed && !silent) {
          emit(
            state.copyWith(
              status: NotificationsStatus.error,
              errorMessage: failure.message,
              isLoadingMore: false,
            ),
          );
        }
      },
      (PaginatedResponse<NotificationModel> paginatedRes) {
        if (!isClosed) {
          emit(
            state.copyWith(
              status: NotificationsStatus.success,
              notifications: paginatedRes.items,
              page: paginatedRes.page,
              totalCount: paginatedRes.totalCount,
              hasMore: paginatedRes.hasMore,
              isLoadingMore: false,
            ),
          );
          if (!silent && !isClosed) {
            _subscribeToNotifications();
          }
          unawaited(loadUnreadCount());
        }
      },
    );
  }

  Future<void> loadMoreNotifications(String lang) async {
    if (_inactive ||
        !state.hasMore ||
        state.isLoadingMore ||
        state.status == NotificationsStatus.loading) {
      return;
    }

    _lastLang = lang;
    final requestVersion = _requestVersion;
    final nextPage = state.page + 1;
    if (!isClosed) {
      emit(state.copyWith(isLoadingMore: true));
    }

    final result = await _repository.getNotifications(
      lang,
      page: nextPage,
      pageSize: _pageSize,
    );

    if (_inactive || requestVersion != _requestVersion) return;

    result.fold(
      (failure) {
        if (!isClosed) {
          emit(
            state.copyWith(isLoadingMore: false, errorMessage: failure.message),
          );
        }
      },
      (PaginatedResponse<NotificationModel> paginatedRes) {
        if (!isClosed) {
          final existingIds = state.notifications.map((n) => n.id).toSet();
          final newItems = paginatedRes.items
              .where((n) => !existingIds.contains(n.id))
              .toList();
          final updatedList = List<NotificationModel>.from(state.notifications)
            ..addAll(newItems);

          emit(
            state.copyWith(
              notifications: updatedList,
              page: paginatedRes.page,
              totalCount: paginatedRes.totalCount,
              hasMore: paginatedRes.hasMore,
              isLoadingMore: false,
            ),
          );
        }
      },
    );
  }

  Future<void> refreshNotifications(String lang) async {
    await loadNotifications(lang, silent: true);
  }

  void _subscribeToNotifications() {
    if (_inactive || _subscription != null) return;
    _subscription = _repository.subscribeToNewNotifications().listen((record) {
      if (_inactive) return;
      final lang = _lastLang;
      if (lang != null) {
        final newNotification = NotificationModel.fromRawRecord(
          record,
          lang,
        );

        // Add to list locally and increment server unread count (N-07)
        final updatedList = [newNotification, ...state.notifications];
        final nextUnread = newNotification.isRead
            ? state.unreadCount
            : state.unreadCount + 1;
        if (!isClosed) {
          emit(
            state.copyWith(
              notifications: updatedList,
              totalCount: state.totalCount + 1,
              serverUnreadCount: nextUnread,
            ),
          );
        }

        // Show Toast safely
        GameHudToast.show(
          null,
          newNotification.getBody(lang),
          type: ToastType.info,
        );

        // Automated Active Session Navigation Trigger
        _checkAndTriggerActiveSessionNavigation(record, newNotification);
      }
    });
  }

  void _checkAndTriggerActiveSessionNavigation(
    Map<String, dynamic> record,
    NotificationModel notification,
  ) {
    final typeStr = (record['type'] ?? notification.type.name)
        .toString()
        .toLowerCase();
    final isRead = (record['is_read'] as bool?) ?? notification.isRead;

    if (typeStr.contains('active_session') && !isRead) {
      final data = notification.data ?? {};
      final bookingId = _extractBookingId(data, record, notification);
      final sessionKey = bookingId.isNotEmpty ? bookingId : notification.id;

      if (_processedActiveSessionIds.length > 50) {
        _processedActiveSessionIds.clear();
      }

      if (!_processedActiveSessionIds.contains(sessionKey)) {
        _processedActiveSessionIds.add(sessionKey);
        if (!_inactive) {
          emit(state.copyWith(pendingActiveSessionKey: sessionKey));
        }
      }
    }
  }

  void clearPendingActiveSessionNavigation() {
    if (!_inactive && state.pendingActiveSessionKey != null) {
      emit(state.copyWith(clearPendingActiveSession: true));
    }
  }

  String _extractBookingId(
    Map<String, dynamic> data,
    Map<String, dynamic> record,
    NotificationModel notification,
  ) {
    final possibleKeys = [
      'booking_id',
      'bookingId',
      'id',
      'target_id',
      'reference_id',
    ];
    for (final key in possibleKeys) {
      final val = data[key]?.toString() ?? record[key]?.toString();
      if (val != null && val.trim().isNotEmpty && val != 'null') {
        return val.trim();
      }
    }
    return '';
  }

  @override
  Future<void> close() async {
    _closing = true;
    _requestVersion++;
    await _subscription?.cancel();
    await super.close();
  }

  final Set<String> _inFlightMarkAsReadIds = {};
  bool _isMarkingAllAsRead = false;

  void markAsRead(String id) async {
    if (_inactive || _inFlightMarkAsReadIds.contains(id)) return;

    final targetIndex = state.notifications.indexWhere((n) => n.id == id);
    if (targetIndex != -1 && state.notifications[targetIndex].isRead) {
      return; // Already read, skip redundant update
    }

    _inFlightMarkAsReadIds.add(id);

    final previousServerUnread = state.serverUnreadCount;
    final nextServerUnread = previousServerUnread != null
        ? (previousServerUnread > 0 ? previousServerUnread - 1 : 0)
        : null;

    final updatedList = state.notifications.map((n) {
      if (n.id == id) return n.copyWith(isRead: true);
      return n;
    }).toList();

    emit(
      state.copyWith(
        notifications: updatedList,
        serverUnreadCount: nextServerUnread,
      ),
    );

    final result = await _repository.markAsRead(id);
    _inFlightMarkAsReadIds.remove(id);

    if (_inactive) return;

    result.fold((failure) {
      // Rollback local optimistic update on failure
      final revertedList = state.notifications.map((n) {
        if (n.id == id) return n.copyWith(isRead: false);
        return n;
      }).toList();
      if (!isClosed) {
        emit(
          state.copyWith(
            notifications: revertedList,
            serverUnreadCount: previousServerUnread,
            errorMessage: failure.message,
          ),
        );
      }
    }, (_) {});
  }

  void markAllAsRead() async {
    if (_inactive || _isMarkingAllAsRead) return;
    if (state.unreadCount == 0) return; // Skip if all already read

    _isMarkingAllAsRead = true;
    final previousServerUnread = state.serverUnreadCount;
    final previousReadStates = {
      for (final notification in state.notifications)
        notification.id: notification.isRead,
    };
    final updatedList = state.notifications
        .map((n) => n.copyWith(isRead: true))
        .toList();

    emit(state.copyWith(notifications: updatedList, serverUnreadCount: 0));

    final result = await _repository.markAllAsRead();
    _isMarkingAllAsRead = false;

    if (_inactive) return;

    result.fold((failure) {
      if (!isClosed) {
        emit(
          state.copyWith(
            notifications: state.notifications.map((notification) {
              final previous = previousReadStates[notification.id];
              return previous == null
                  ? notification
                  : notification.copyWith(isRead: previous);
            }).toList(),
            serverUnreadCount: previousServerUnread,
            errorMessage: failure.message,
          ),
        );
      }
    }, (_) {});
  }
}
