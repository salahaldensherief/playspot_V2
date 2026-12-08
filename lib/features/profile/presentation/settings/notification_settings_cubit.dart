import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:playspot/art_core/utils/app_logger.dart';
import 'package:playspot/features/profile/domain/repositories/profile_repository.dart';
import '../../../../core/cache/preference_manager.dart';
import '../../../../core/notifications/push_notification_service.dart';
import '../../data/models/notification_settings_model.dart';
import 'notification_settings_state.dart';

typedef NotificationAuthorizationChecker =
    Future<AuthorizationStatus> Function();
typedef OpenSystemSettingsCallback = Future<bool> Function();

class NotificationSettingsCubit extends Cubit<NotificationSettingsState> {
  final ProfileRepository _profileRepository;
  final PreferenceManager _pref;
  final NotificationAuthorizationChecker _authorizationChecker;
  final OpenSystemSettingsCallback _openSystemSettings;

  NotificationSettingsCubit(
    this._profileRepository,
    this._pref, {
    NotificationAuthorizationChecker? authorizationChecker,
    OpenSystemSettingsCallback? openSystemSettings,
  }) : _authorizationChecker =
           authorizationChecker ??
           PushNotificationService.instance.getNotificationAuthorizationStatus,
       _openSystemSettings = openSystemSettings ?? openAppSettings,
       super(const NotificationSettingsState()) {
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    emit(
      state.copyWith(
        pushNotificationsEnabled: _pref.pushEnabled(),
        bookingUpdates: _pref.bookingUpdatesEnabled(),
        offersPromotions: _pref.offersEnabled(),
        systemStatus: _pref.systemNotifEnabled(),
        tournamentsAndEvents: _pref.tournamentsEnabled(),
      ),
    );

    await refreshOsPermissionStatus();

    final result = await _profileRepository.getNotificationSettings();
    result.fold((_) {}, (model) {
      if (!isClosed) {
        _pref.savePushEnabled(model.pushEnabled);
        _pref.saveBookingUpdatesEnabled(model.bookingUpdates);
        _pref.saveOffersEnabled(model.offersEnabled);
        _pref.saveTournamentsEnabled(model.eventsEnabled);
        _pref.saveSystemNotifEnabled(model.systemNotifications);

        emit(
          state.copyWith(
            pushNotificationsEnabled: model.pushEnabled,
            bookingUpdates: model.bookingUpdates,
            offersPromotions: model.offersEnabled,
            tournamentsAndEvents: model.eventsEnabled,
            systemStatus: model.systemNotifications,
          ),
        );
      }
    });
  }

  /// N-10: Check OS-level notification permission so blocked devices render
  /// an actionable "Open Settings" prompt instead of inert switches.
  Future<void> refreshOsPermissionStatus() async {
    try {
      final status = await _authorizationChecker();
      if (!isClosed) {
        emit(
          state.copyWith(
            isOsPermissionDenied: status == AuthorizationStatus.denied,
          ),
        );
      }
    } on Object catch (e) {
      AppLogger.debug(
        'NotificationSettingsCubit.refreshOsPermissionStatus failed: $e',
      );
    }
  }

  Future<void> openSystemNotificationSettings() async {
    try {
      await _openSystemSettings();
    } on Object catch (e) {
      AppLogger.debug(
        'NotificationSettingsCubit.openSystemNotificationSettings failed: $e',
      );
    }
  }

  /// N-19: Database notification_settings is the single source of truth;
  /// unused FCM topic subscriptions have been removed.
  Future<void> togglePreference(String key, bool value) async {
    NotificationSettingsState newState = state;

    switch (key) {
      case 'push':
        newState = state.copyWith(pushNotificationsEnabled: value);
        unawaited(_pref.savePushEnabled(value));
        break;
      case 'booking':
        newState = state.copyWith(bookingUpdates: value);
        unawaited(_pref.saveBookingUpdatesEnabled(value));
        break;
      case 'offers':
        newState = state.copyWith(offersPromotions: value);
        unawaited(_pref.saveOffersEnabled(value));
        break;
      case 'system':
        newState = state.copyWith(systemStatus: value);
        unawaited(_pref.saveSystemNotifEnabled(value));
        break;
      case 'tournaments':
        newState = state.copyWith(tournamentsAndEvents: value);
        unawaited(_pref.saveTournamentsEnabled(value));
        break;
    }

    if (!isClosed) {
      emit(newState);
    }
    await _syncToSupabase(newState);
  }

  Future<void> _syncToSupabase(NotificationSettingsState s) async {
    try {
      final model = NotificationSettingsModel(
        pushEnabled: s.pushNotificationsEnabled,
        bookingUpdates: s.bookingUpdates,
        offersEnabled: s.offersPromotions,
        eventsEnabled: s.tournamentsAndEvents,
        systemNotifications: s.systemStatus,
      );
      final result = await _profileRepository.updateNotificationSettings(model);
      result.fold((failure) {
        if (!isClosed) {
          emit(
            state.copyWith(
              status: NotificationSettingsStatus.failure,
              errorMessage: failure.message,
            ),
          );
        }
      }, (_) {});
    } on Object catch (e) {
      AppLogger.debug('NotificationSettingsCubit._syncSetting failed: $e');
    }
  }
}
