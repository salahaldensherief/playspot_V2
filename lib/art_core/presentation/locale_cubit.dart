import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:playspot/art_core/utils/app_logger.dart';
import 'package:playspot/core/cache/preference_manager.dart';
import 'package:playspot/core/di.dart';
import 'package:playspot/features/profile/domain/repositories/profile_repository.dart';

class LocaleCubit extends Cubit<Locale> {
  final PreferenceManager _preferences;
  final Set<String> _syncedUserIds = {};

  LocaleCubit({PreferenceManager? preferenceManager})
    : _preferences = preferenceManager ?? PreferenceManager(),
      super(Locale((preferenceManager ?? PreferenceManager()).currentLang()));

  static String _normalizeLanguage(String? raw) {
    final value = (raw ?? '').toLowerCase().trim();
    return value.startsWith('en') ? 'en' : 'ar';
  }

  /// N-04: Sync profiles.language once after auth when the server value
  /// differs from the app's current locale (e.g. existing English users
  /// whose profile defaulted to 'ar').
  Future<void> syncProfileLanguageIfNeeded({
    ProfileRepository? profileRepository,
  }) async {
    final repo =
        profileRepository ??
        (sl.isRegistered<ProfileRepository>() ? sl<ProfileRepository>() : null);
    if (repo == null) return;

    final userId = repo.getCurrentUser()?.id;
    if (userId == null || userId.isEmpty || _syncedUserIds.contains(userId)) {
      return;
    }

    try {
      final currentLang = _normalizeLanguage(state.languageCode);
      final remoteLang = await repo.getProfileLanguage();
      _syncedUserIds.add(userId);
      if (remoteLang == null || _normalizeLanguage(remoteLang) != currentLang) {
        await repo.updateLanguage(currentLang);
      }
    } on Object catch (e) {
      AppLogger.debug(
        '[LocaleCubit] Failed to sync profile language after auth: $e',
      );
    }
  }

  Future<void> setLocale(BuildContext context, String languageCode) async {
    if (state.languageCode == languageCode) return;

    final newLocale = Locale(languageCode);
    await _preferences.saveLanguage(languageCode);
    if (sl.isRegistered<ProfileRepository>()) {
      try {
        final repo = sl<ProfileRepository>();
        await repo.updateLanguage(languageCode);
        final userId = repo.getCurrentUser()?.id;
        if (userId != null && userId.isNotEmpty) {
          _syncedUserIds.add(userId);
        }
      } on Object catch (e) {
        AppLogger.debug('[LocaleCubit] Failed to sync profile language: $e');
      }
    }
    if (isClosed) return;
    if (context.mounted) {
      await context.setLocale(newLocale);
    }
    if (!isClosed) emit(newLocale);
  }

  void toggleLocale(BuildContext context) {
    final newCode = state.languageCode == 'ar' ? 'en' : 'ar';
    setLocale(context, newCode);
  }
}
