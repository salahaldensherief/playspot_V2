import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/auth/data/models/user_model.dart';
import '../models/geo_coordinates.dart';
import '../services/play_spot_secure_storage.dart';

import 'caching_key.dart';

/// Q-09: Single key-value store backed by SharedPreferences (replacing GetStorage).
/// Falls back to a shared in-memory map if accessed in tests before init().
class PreferenceManager {
  static SharedPreferences? _sharedPrefs;
  static final Map<String, Object?> _memoryFallback = {};

  static Future<void> init() async {
    try {
      _sharedPrefs = await SharedPreferences.getInstance();
    } on Object catch (_) {
      _sharedPrefs = null;
    }
  }

  @visibleForTesting
  static void setMockPrefs(SharedPreferences? prefs) {
    _sharedPrefs = prefs;
    _memoryFallback.clear();
  }

  final SharedPreferences? _overridePrefs;

  PreferenceManager({SharedPreferences? prefs}) : _overridePrefs = prefs;

  SharedPreferences? get _prefs => _overridePrefs ?? _sharedPrefs;

  Object? _readRaw(String key) {
    final prefs = _prefs;
    if (prefs != null) return prefs.get(key);
    return _memoryFallback[key];
  }

  Future<void> _writeString(String key, String value) async {
    final prefs = _prefs;
    if (prefs != null) {
      await prefs.setString(key, value);
    } else {
      _memoryFallback[key] = value;
    }
  }

  Future<void> _writeBool(String key, bool value) async {
    final prefs = _prefs;
    if (prefs != null) {
      await prefs.setBool(key, value);
    } else {
      _memoryFallback[key] = value;
    }
  }

  Future<void> _writeDouble(String key, double value) async {
    final prefs = _prefs;
    if (prefs != null) {
      await prefs.setDouble(key, value);
    } else {
      _memoryFallback[key] = value;
    }
  }

  Future<void> _writeStringList(String key, List<String> value) async {
    final prefs = _prefs;
    if (prefs != null) {
      await prefs.setStringList(key, value);
    } else {
      _memoryFallback[key] = List<String>.from(value);
    }
  }

  Future<void> _removeKey(String key) async {
    final prefs = _prefs;
    if (prefs != null) {
      await prefs.remove(key);
    } else {
      _memoryFallback.remove(key);
    }
  }

  Set<String> _allKeys() {
    final prefs = _prefs;
    if (prefs != null) return prefs.getKeys();
    return _memoryFallback.keys.toSet();
  }

  /// L-12: Atomically persists a latitude/longitude pair under a single key.
  Future<void> saveCoordinates(double latitude, double longitude) =>
      _writeString(
        CachingKey.coordinates,
        jsonEncode({'lat': latitude, 'lng': longitude}),
      );

  /// L-12: Reads the atomic coordinate pair, falling back to legacy split keys.
  GeoCoordinates? savedCoordinates() {
    final raw = _readRaw(CachingKey.coordinates);
    if (raw is String && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          final parsed = GeoCoordinates.fromPair(
            decoded['lat'],
            decoded['lng'],
          );
          if (parsed != null) return parsed;
        }
      } on Object catch (_) {}
    } else if (raw is Map) {
      final parsed = GeoCoordinates.fromPair(raw['lat'], raw['lng']);
      if (parsed != null) return parsed;
    }
    return GeoCoordinates.fromPair(latitude(), longitude());
  }

  Future<void> saveLatitude(double latitude) =>
      _writeDouble(CachingKey.latitude, latitude);

  String latitude() => _readRaw(CachingKey.latitude)?.toString() ?? '';

  Future<void> saveLongitude(double longitude) =>
      _writeDouble(CachingKey.longitude, longitude);

  String longitude() => _readRaw(CachingKey.longitude)?.toString() ?? '';

  Future<void> saveFCMToken(String fcmToken) =>
      _writeString(CachingKey.fcmToken, fcmToken);

  String fcmToken() => _readRaw(CachingKey.fcmToken) as String? ?? '';

  Future<void> saveIsFirstTime(bool isFirstTime) =>
      _writeBool(CachingKey.isFirstTime, isFirstTime);

  bool isFirstTime() => _readRaw(CachingKey.isFirstTime) as bool? ?? true;

  Future<void> saveIsOpenAsGuestUser(bool isGuestUser) =>
      _writeBool(CachingKey.isGuestUser, isGuestUser);

  bool isOpenAsGuestUser() =>
      _readRaw(CachingKey.isGuestUser) as bool? ?? false;

  Future<void> saveIsLoggedIn(bool isLoggedIn) =>
      _writeBool(CachingKey.isLoggedIn, isLoggedIn);

  bool get isLoggedIn => _readRaw(CachingKey.isLoggedIn) as bool? ?? false;

  Future<void> saveAuthToken(String? authToken) =>
      _writeString(CachingKey.authToken, authToken ?? '');

  String authToken() => _readRaw(CachingKey.authToken) as String? ?? '';

  Future<void> saveToken(String? token) =>
      _writeString(CachingKey.token, token ?? '');

  String token() => _readRaw(CachingKey.token) as String? ?? '';

  Future<void> saveFullName(String? fullName) =>
      _writeString(CachingKey.fullName, fullName ?? '');

  String? fullName() => _readRaw(CachingKey.fullName) as String? ?? '';

  Future<void> savePhoneNumber(String? phone) =>
      _writeString(CachingKey.phoneNumber, phone ?? '');

  String? phoneNumber() =>
      _readRaw(CachingKey.phoneNumber) as String? ?? getUserData()?.phone ?? '';

  Future<void> saveValue(String cachingKey, String value) =>
      _writeString(cachingKey, value);

  String getValue(String cachingKey) => _readRaw(cachingKey)?.toString() ?? '';

  Future<void> saveLanguage(String lang) =>
      _writeString(CachingKey.language, lang);

  String currentLang() {
    final savedLang = _readRaw(CachingKey.language) as String?;
    if (savedLang != null) return savedLang;
    if (kIsWeb) return 'en';
    try {
      return Platform.localeName.split('_').firstOrNull ?? 'en';
    } on Object catch (_) {
      return 'en';
    }
  }

  Future<void> saveUserId(String? userId) =>
      _writeString(CachingKey.userId, userId ?? '');

  String? userId() => _readRaw(CachingKey.userId) as String? ?? '';

  Future<void> savePendingReferralCode(String? code) {
    if (code == null || code.trim().isEmpty) return Future.value();
    return _writeString(
      CachingKey.pendingReferralCode,
      code.trim().toUpperCase(),
    );
  }

  String getPendingReferralCode() {
    return _readRaw(CachingKey.pendingReferralCode) as String? ?? '';
  }

  Future<void> clearPendingReferralCode() {
    return _removeKey(CachingKey.pendingReferralCode);
  }

  List<String> getConfirmedReviewedBookings() {
    final raw = _readRaw(CachingKey.confirmedReviewedBookings);
    if (raw is List) {
      return raw.map((e) => e.toString()).toList();
    }
    return const [];
  }

  Future<void> addConfirmedReviewedBooking(String bookingId) async {
    final current = getConfirmedReviewedBookings();
    if (!current.contains(bookingId)) {
      await _writeStringList(CachingKey.confirmedReviewedBookings, [
        ...current,
        bookingId,
      ]);
    }
  }

  Future<void> clearConfirmedReviewedBookings() =>
      _removeKey(CachingKey.confirmedReviewedBookings);

  Future<void> saveUserData(UserModel user) {
    return _writeString(CachingKey.userData, jsonEncode(user.toJson()));
  }

  UserModel? getUserData() {
    final raw = _readRaw(CachingKey.userData);
    if (raw == null) return null;
    try {
      if (raw is String && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          return UserModel.fromJson(Map<String, dynamic>.from(decoded));
        }
      } else if (raw is Map) {
        return UserModel.fromJson(Map<String, dynamic>.from(raw));
      }
    } on Object catch (_) {}
    return null;
  }

  Future<void> clearUserData() async {
    await _removeKey(CachingKey.userData);
    await _removeKey(CachingKey.userId);
    await _removeKey(CachingKey.fullName);
    await _removeKey(CachingKey.phoneNumber);
    await _removeKey(CachingKey.authToken);
    await _removeKey(CachingKey.token);
    await _removeKey(CachingKey.fcmToken);
    await _removeKey(CachingKey.userDataBackup);
    await _removeKey(CachingKey.reviewedBookings);
    await _removeKey(CachingKey.confirmedReviewedBookings);
    await _removeKey(CachingKey.cachedLounges);
    await _removeKey(CachingKey.currentAddress);
    await _removeKey(CachingKey.latitude);
    await _removeKey(CachingKey.longitude);
    await _removeKey(CachingKey.coordinates);
    await _removeKey(CachingKey.pendingReferralCode);
    await saveIsLoggedIn(false);

    // Q-09: Clear all entity caches and Apple profile personal cache on logout
    final keysToRemove = _allKeys()
        .where(
          (k) =>
              k.startsWith(CachingKey.loungeProfilesPrefix) ||
              k.startsWith(CachingKey.loungeRoomsPrefix) ||
              k.startsWith(CachingKey.loungeExtrasPrefix) ||
              k.startsWith(CachingKey.appleProfilePrefix) ||
              k == CachingKey.categoriesCache ||
              k == CachingKey.promotionsCache ||
              k == CachingKey.myBookingsCache,
        )
        .toList();

    for (final key in keysToRemove) {
      await _removeKey(key);
    }

    // Also clear personal booking cache from secure storage (best-effort)
    try {
      await PlaySpotSecureStorage.instance.delete(
        key: CachingKey.myBookingsCache,
      );
    } on Object catch (_) {}
  }

  // =========================
  // Apple Profile Cache (email/name first time)
  // =========================
  String _appleProfileKey(String appleUserId) =>
      '${CachingKey.appleProfilePrefix}$appleUserId';

  Future<void> saveAppleProfile({
    required String appleUserId,
    String? email,
    String? name,
  }) {
    return _writeString(
      _appleProfileKey(appleUserId),
      jsonEncode({
        'email': email,
        'name': name,
        'updatedAt': DateTime.now().toIso8601String(),
      }),
    );
  }

  Map<String, dynamic>? getAppleProfile(String appleUserId) {
    final raw = _readRaw(_appleProfileKey(appleUserId));
    if (raw == null) return null;
    try {
      if (raw is String && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } else if (raw is Map) {
        return Map<String, dynamic>.from(raw);
      }
    } on Object catch (_) {}
    return null;
  }

  bool? isDarkMode() => _readRaw(CachingKey.isDarkMode) as bool?;

  void setDarkMode(bool? isDarkMode) {
    if (isDarkMode == null) {
      _removeKey(CachingKey.isDarkMode);
    } else {
      _writeBool(CachingKey.isDarkMode, isDarkMode);
    }
  }

  // --- Notification Settings ---
  Future<void> savePushEnabled(bool val) =>
      _writeBool(CachingKey.pushNotifEnabled, val);
  bool pushEnabled() => _readRaw(CachingKey.pushNotifEnabled) as bool? ?? true;

  Future<void> saveBookingUpdatesEnabled(bool val) =>
      _writeBool(CachingKey.bookingUpdatesEnabled, val);
  bool bookingUpdatesEnabled() =>
      _readRaw(CachingKey.bookingUpdatesEnabled) as bool? ?? true;

  Future<void> saveOffersEnabled(bool val) =>
      _writeBool(CachingKey.offersEnabled, val);
  bool offersEnabled() => _readRaw(CachingKey.offersEnabled) as bool? ?? true;

  Future<void> saveSystemNotifEnabled(bool val) =>
      _writeBool(CachingKey.systemNotifEnabled, val);
  bool systemNotifEnabled() =>
      _readRaw(CachingKey.systemNotifEnabled) as bool? ?? true;

  Future<void> saveTournamentsEnabled(bool val) =>
      _writeBool(CachingKey.tournamentsEnabled, val);
  bool tournamentsEnabled() =>
      _readRaw(CachingKey.tournamentsEnabled) as bool? ?? true;

  bool? isGuestUser() => authToken().isEmpty;
}
