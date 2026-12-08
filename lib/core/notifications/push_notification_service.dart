import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:playspot/art_core/utils/app_logger.dart';
import 'package:playspot/features/profile/domain/repositories/profile_repository.dart';

import 'local_notification_service.dart';
import 'notification_router.dart';
import 'remote_notification_content.dart';

class PushNotificationService {
  PushNotificationService._();

  static final PushNotificationService instance = PushNotificationService._();

  final StreamController<RemoteNotificationContent> _notificationEvents =
      StreamController<RemoteNotificationContent>.broadcast(sync: true);
  final StreamController<String> _tokenChanges =
      StreamController<String>.broadcast(sync: true);

  StreamSubscription<RemoteMessage>? _onMessageSubscription;
  StreamSubscription<RemoteMessage>? _onMessageOpenedAppSubscription;
  StreamSubscription<String>? _onTokenRefreshSubscription;

  bool _initialized = false;
  ProfileRepository? _profileRepository;
  AuthorizationStatus _authorizationStatus = AuthorizationStatus.notDetermined;
  String? _lastSyncedToken;

  FirebaseMessaging? get _messaging {
    try {
      if (Firebase.apps.isEmpty) return null;
      return FirebaseMessaging.instance;
    } on Object catch (_) {
      return null;
    }
  }

  Stream<RemoteNotificationContent> get notificationEvents =>
      _notificationEvents.stream;

  Stream<String> get tokenChanges => _tokenChanges.stream;

  AuthorizationStatus get lastAuthorizationStatus => _authorizationStatus;

  /// N-10: Reads the current OS notification permission status.
  Future<AuthorizationStatus> getNotificationAuthorizationStatus() async {
    try {
      final messaging = _messaging;
      if (messaging == null) return _authorizationStatus;
      final settings = await messaging.getNotificationSettings();
      _authorizationStatus = settings.authorizationStatus;
      return _authorizationStatus;
    } on Object catch (e, st) {
      AppLogger.error('Error reading notification authorization status', e, st);
      return _authorizationStatus;
    }
  }

  Future<void> initialize({
    required LocalNotificationService localNotifications,
    ProfileRepository? profileRepository,
  }) async {
    if (_initialized) return;
    _initialized = true;
    _profileRepository = profileRepository;

    try {
      final messaging = _messaging;
      if (messaging == null) {
        AppLogger.debug('[FCM] Firebase not initialized, skipping FCM setup');
        return;
      }

      await messaging.setAutoInitEnabled(true);
      final permissionSettings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      _authorizationStatus = permissionSettings.authorizationStatus;
      if (_authorizationStatus == AuthorizationStatus.denied) {
        AppLogger.warning('[FCM] Notification permission denied by user');
      }

      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      _cancelSubscriptions();

      _onMessageSubscription = FirebaseMessaging.onMessage.listen(
        (message) => _handleForegroundMessage(message, localNotifications),
      );
      _onMessageOpenedAppSubscription = FirebaseMessaging.onMessageOpenedApp
          .listen(_handleOpenedMessage);

      _onTokenRefreshSubscription = messaging.onTokenRefresh.listen((token) {
        _tokenChanges.add(token);
        unawaited(_syncToken(token));
      });

      final initialMessage = await messaging.getInitialMessage();
      if (initialMessage != null) {
        _handleOpenedMessage(initialMessage);
      }

      // Initial token sync (N-14: awaited inside try/catch)
      final token = await getToken();
      if (token != null) {
        await _syncToken(token);
      }
    } on Object catch (error, stackTrace) {
      AppLogger.error('FCM initialization error', error, stackTrace);
    }
  }

  /// N-20: Re-attempt FCM token registration on foreground resume when
  /// initial launch (e.g. slow APNs on iOS) did not yield a token yet.
  Future<void> retryTokenSyncIfNeeded() async {
    if (!_initialized || _lastSyncedToken != null) return;
    final token = await getToken();
    if (token != null && token.isNotEmpty) {
      await _syncToken(token);
    }
  }

  void _cancelSubscriptions() {
    _onMessageSubscription?.cancel();
    _onMessageSubscription = null;
    _onMessageOpenedAppSubscription?.cancel();
    _onMessageOpenedAppSubscription = null;
    _onTokenRefreshSubscription?.cancel();
    _onTokenRefreshSubscription = null;
  }

  void dispose() {
    _cancelSubscriptions();
    _lastSyncedToken = null;
    _initialized = false;
  }

  /// N-14: Await repository token sync inside try so failures are caught and logged.
  Future<void> _syncToken(String token) async {
    try {
      final repo = _profileRepository;
      if (repo == null) return;
      await repo.updateFcmToken(token);
      _lastSyncedToken = token;
    } on Object catch (e, st) {
      AppLogger.error('Error syncing FCM token with repository', e, st);
    }
  }

  @visibleForTesting
  Future<void> syncTokenForTest(
    String token,
    ProfileRepository repository,
  ) async {
    _profileRepository = repository;
    await _syncToken(token);
  }

  Future<void> deleteToken() async {
    try {
      final messaging = _messaging;
      if (messaging == null) return;
      await messaging.deleteToken();
      _lastSyncedToken = null;
      AppLogger.debug('[FCM] Token deleted successfully');
    } on Object catch (e, st) {
      AppLogger.error('Error deleting FCM token', e, st);
    }
  }

  Future<String?> getToken() async {
    try {
      final messaging = _messaging;
      if (messaging == null) return null;

      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        final apnsToken = await _waitForApnsToken();
        if (apnsToken == null) return null;
      }
      final token = await messaging.getToken();
      if (token != null) {
        AppLogger.debug('FCM token fetched successfully');
      }
      return token;
    } on Object catch (e, st) {
      AppLogger.error('FCM Token Error', e, st);
      return null;
    }
  }

  Future<void> _handleForegroundMessage(
    RemoteMessage message,
    LocalNotificationService localNotifications,
  ) async {
    final content = RemoteNotificationContent.fromMessage(message);
    _notificationEvents.add(content);

    if (!content.hasVisibleContent) return;

    // iOS auto-presents notification payloads in the foreground via
    // setForegroundNotificationPresentationOptions; Android does not, so a
    // local notification is required there or the message is invisible.
    final shouldShowLocal =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? true
        : message.notification == null;
    if (shouldShowLocal) {
      await localNotifications.showNotification(
        id: content.id,
        title: content.title,
        body: content.body,
        data: content.data,
      );
    }
  }

  void _handleOpenedMessage(RemoteMessage message) {
    final content = RemoteNotificationContent.fromMessage(message);
    _notificationEvents.add(content);
    NotificationRouter.navigate(Map<String, dynamic>.from(message.data));
  }

  /// N-20: Poll for APNs token on iOS, retrying once after a longer delay
  /// if the network is slow on first launch.
  Future<String?> _waitForApnsToken() async {
    final messaging = _messaging;
    if (messaging == null) return null;

    for (var attempt = 0; attempt < 8; attempt++) {
      final token = await messaging.getAPNSToken();
      if (token != null && token.isNotEmpty) return token;
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }

    // One longer fallback retry before deferring to onTokenRefresh / foreground resume
    await Future<void>.delayed(const Duration(seconds: 3));
    final retryToken = await messaging.getAPNSToken();
    if (retryToken != null && retryToken.isNotEmpty) return retryToken;

    return null;
  }
}
