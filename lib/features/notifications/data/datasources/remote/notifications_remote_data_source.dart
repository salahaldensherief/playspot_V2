import 'dart:async';
import 'dart:developer' as dev;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:playspot/core/models/paginated_response.dart';
import '../../models/notification_model.dart';

abstract class NotificationsRemoteDataSource {
  Future<PaginatedResponse<NotificationModel>> getNotifications(
    String lang, {
    int page = 1,
    int pageSize = 20,
  });
  Future<int> getUnreadCount();
  Future<void> markAsRead(String notificationId);
  Future<void> markAllAsRead();
  Stream<Map<String, dynamic>> subscribeToNewNotifications();
}

class NotificationsRemoteDataSourceImpl
    implements NotificationsRemoteDataSource {
  final SupabaseClient _client;
  RealtimeChannel? _channel;
  StreamController<Map<String, dynamic>>? _activeController;

  NotificationsRemoteDataSourceImpl(this._client);

  @override
  Future<PaginatedResponse<NotificationModel>> getNotifications(
    String lang, {
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      dev.log(
        "FETCHING_NOTIFICATIONS_PAGE: lang=$lang, page=$page, pageSize=$pageSize",
      );
      final response = await _client.rpc(
        'get_notifications_page',
        params: {'p_page': page, 'p_page_size': pageSize},
      );

      return PaginatedResponse.fromRpc(
        response: response,
        fromJson: (json) => NotificationModel.fromJson(json),
        requestedPage: page,
        requestedPageSize: pageSize,
      );
    } on Object catch (e) {
      dev.log("FETCH_NOTIFICATIONS_ERROR: $e");
      rethrow;
    }
  }

  @override
  Future<int> getUnreadCount() async {
    final response = await _client.rpc('get_unread_notification_count');
    if (response is int) return response;
    if (response is num) return response.toInt();
    return int.tryParse(response?.toString() ?? '') ?? 0;
  }

  @override
  Future<void> markAsRead(String notificationId) async {
    await _client.rpc(
      'mark_notification_read',
      params: {'p_notification_id': notificationId},
    );
  }

  @override
  Future<void> markAllAsRead() async {
    await _client.rpc('mark_all_notifications_read');
  }

  @override
  Stream<Map<String, dynamic>> subscribeToNewNotifications() {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return const Stream.empty();

    _cleanupRealtime();

    final controller = StreamController<Map<String, dynamic>>();
    _activeController = controller;

    try {
      _channel = _client
          .channel('public:notifications:user_$userId')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'notifications',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'user_id',
              value: userId,
            ),
            callback: (payload) {
              if (payload.newRecord.isNotEmpty && !controller.isClosed) {
                controller.add(payload.newRecord);
              }
            },
          )
          .subscribe((status, [error]) {
            if (status == RealtimeSubscribeStatus.timedOut ||
                status == RealtimeSubscribeStatus.channelError) {
              dev.log(
                "Realtime subscription error/timeout: status=$status, error=$error",
              );
            }
          });
    } on Object catch (e) {
      dev.log("Realtime subscription exception: $e");
    }

    controller.onCancel = () {
      _cleanupRealtime();
      if (!controller.isClosed) {
        controller.close();
      }
    };

    return controller.stream;
  }

  void _cleanupRealtime() {
    final channel = _channel;
    if (channel != null) {
      try {
        _client.removeChannel(channel);
      } on Object catch (e) {
        dev.log('NotificationsRemoteDataSource removeChannel failed: $e');
      }
      _channel = null;
    }
    final controller = _activeController;
    if (controller != null && !controller.isClosed) {
      controller.close();
      _activeController = null;
    }
  }
}
