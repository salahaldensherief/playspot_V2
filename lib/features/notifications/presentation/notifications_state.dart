import 'package:equatable/equatable.dart';
import '../data/models/notification_model.dart';

enum NotificationsStatus { initial, loading, success, error }

class NotificationsState extends Equatable {
  final List<NotificationModel> notifications;
  final NotificationsStatus status;
  final String? errorMessage;
  final bool hasMore;
  final bool isLoadingMore;
  final int page;
  final int totalCount;
  final int? serverUnreadCount;
  final String? pendingActiveSessionKey;

  const NotificationsState({
    this.notifications = const [],
    this.status = NotificationsStatus.initial,
    this.errorMessage,
    this.hasMore = true,
    this.isLoadingMore = false,
    this.page = 1,
    this.totalCount = 0,
    this.serverUnreadCount,
    this.pendingActiveSessionKey,
  });

  NotificationsState copyWith({
    List<NotificationModel>? notifications,
    NotificationsStatus? status,
    String? errorMessage,
    bool? hasMore,
    bool? isLoadingMore,
    int? page,
    int? totalCount,
    int? serverUnreadCount,
    String? pendingActiveSessionKey,
    bool clearPendingActiveSession = false,
  }) {
    return NotificationsState(
      notifications: notifications ?? this.notifications,
      status: status ?? this.status,
      errorMessage: errorMessage ?? this.errorMessage,
      hasMore: hasMore ?? this.hasMore,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      page: page ?? this.page,
      totalCount: totalCount ?? this.totalCount,
      serverUnreadCount: serverUnreadCount ?? this.serverUnreadCount,
      pendingActiveSessionKey: clearPendingActiveSession
          ? null
          : (pendingActiveSessionKey ?? this.pendingActiveSessionKey),
    );
  }

  int get unreadCount =>
      serverUnreadCount ?? notifications.where((n) => !n.isRead).length;

  @override
  List<Object?> get props => [
    notifications,
    status,
    errorMessage,
    hasMore,
    isLoadingMore,
    page,
    totalCount,
    serverUnreadCount,
    pendingActiveSessionKey,
  ];
}
