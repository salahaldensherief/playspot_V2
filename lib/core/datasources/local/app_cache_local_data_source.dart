import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../cache/app_cache_manager.dart';
import '../../cache/caching_key.dart';
import '../../services/play_spot_secure_storage.dart';
import '../../../features/home/data/models/lounge_model.dart';
import '../../../features/home/data/models/category_model.dart';
import '../../../features/home/data/models/promo_model.dart';
import '../../../features/lounge_details/data/models/room_model.dart';
import '../../../features/lounge_details/data/models/extra_model.dart';
import '../../../features/my_bookings/data/models/booking_model.dart';
import '../../../art_core/utils/app_logger.dart';

typedef CacheClock = DateTime Function();

abstract class AppCacheLocalDataSource {
  // Lounge Profile Cache
  Future<void> cacheLoungeProfile(String loungeId, LoungeModel lounge);
  LoungeModel? getCachedLoungeProfile(String loungeId);
  Future<void> invalidateLoungeProfile(String loungeId);

  // Lounge Rooms Cache
  Future<void> cacheLoungeRooms(String loungeId, List<RoomModel> rooms);
  List<RoomModel>? getCachedLoungeRooms(String loungeId);
  Future<void> invalidateLoungeRooms(String loungeId);

  // Lounge Extras / Menu Cache
  Future<void> cacheLoungeMenu(String loungeId, List<ExtraModel> extras);
  List<ExtraModel>? getCachedLoungeMenu(String loungeId);
  Future<void> invalidateLoungeMenu(String loungeId);

  // Categories Cache
  Future<void> cacheCategories(List<CategoryModel> categories);
  List<CategoryModel>? getCachedCategories();
  Future<void> invalidateCategories();

  // Promotions Cache
  Future<void> cachePromotions(List<PromoModel> promotions);
  List<PromoModel>? getCachedPromotions();
  Future<void> invalidatePromotions();

  // My Bookings Cache (personal data -> encrypted secure storage + TTL)
  Future<void> cacheMyBookings(List<BookingModel> bookings);
  List<BookingModel>? getCachedMyBookings();
  Future<void> invalidateMyBookings();

  // Hydrate encrypted personal cache into memory if valid
  Future<void> hydratePersonalCache();

  // Clear all cache on Logout (catalog + secure personal + media caches)
  Future<void> clearAllCache();
}

/// Q-09: Unified local cache using SharedPreferences for public catalog data
/// (with explicit per-type TTLs) and FlutterSecureStorage for personal data
/// (user bookings). Never persists personal booking history in plaintext.
class AppCacheLocalDataSourceImpl implements AppCacheLocalDataSource {
  static const Duration loungeRoomsTtl = Duration(minutes: 5);
  static const Duration loungeMenuTtl = Duration(minutes: 5);
  static const Duration loungeProfileTtl = Duration(minutes: 15);
  static const Duration promotionsTtl = Duration(minutes: 10);
  static const Duration categoriesTtl = Duration(hours: 1);
  static const Duration myBookingsTtl = Duration(minutes: 5);

  final SharedPreferences? _prefs;
  final Map<String, String> _memoryCatalog = {};
  final FlutterSecureStorage _secureStorage;
  final CacheClock _now;
  final Future<void> Function()? _clearMediaCaches;

  // In-memory mirror for synchronous reads of encrypted personal bookings
  List<BookingModel>? _myBookingsMirror;
  DateTime? _myBookingsCachedAt;

  AppCacheLocalDataSourceImpl({
    SharedPreferences? prefs,
    FlutterSecureStorage? secureStorage,
    CacheClock? now,
    Future<void> Function()? clearMediaCaches,
  }) : _prefs = prefs,
       _secureStorage = secureStorage ?? PlaySpotSecureStorage.instance,
       _now = now ?? DateTime.now,
       _clearMediaCaches = clearMediaCaches;

  String _loungeKey(String id) => '${CachingKey.loungeProfilesPrefix}$id';
  String _roomsKey(String id) => '${CachingKey.loungeRoomsPrefix}$id';
  String _extrasKey(String id) => '${CachingKey.loungeExtrasPrefix}$id';

  Future<void> _writeEnvelope(String key, Object payload) async {
    final encoded = jsonEncode({
      'cachedAt': _now().millisecondsSinceEpoch,
      'data': payload,
    });
    final prefs = _prefs;
    if (prefs != null) {
      await prefs.setString(key, encoded);
    } else {
      _memoryCatalog[key] = encoded;
    }
  }

  Object? _readEnvelope(String key, Duration ttl) {
    final raw = _prefs != null ? _prefs.getString(key) : _memoryCatalog[key];
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final cachedAtMs = decoded['cachedAt'];
      if (cachedAtMs is! int) return null;
      final age = _now().millisecondsSinceEpoch - cachedAtMs;
      if (age < 0 || age > ttl.inMilliseconds) {
        // Expired: purge proactively and never serve stale data
        _removeCatalogKeySync(key);
        return null;
      }
      return decoded['data'];
    } on Object catch (_) {
      return null;
    }
  }

  void _removeCatalogKeySync(String key) {
    if (_prefs != null) {
      _prefs.remove(key);
    } else {
      _memoryCatalog.remove(key);
    }
  }

  Future<void> _removeCatalogKey(String key) async {
    final prefs = _prefs;
    if (prefs != null) {
      await prefs.remove(key);
    } else {
      _memoryCatalog.remove(key);
    }
  }

  @override
  Future<void> cacheLoungeProfile(String loungeId, LoungeModel lounge) async {
    await _writeEnvelope(_loungeKey(loungeId), lounge.toJson());
  }

  @override
  LoungeModel? getCachedLoungeProfile(String loungeId) {
    final data = _readEnvelope(_loungeKey(loungeId), loungeProfileTtl);
    if (data is! Map) return null;
    try {
      return LoungeModel.fromJson(Map<String, dynamic>.from(data));
    } on Object catch (_) {
      return null;
    }
  }

  @override
  Future<void> invalidateLoungeProfile(String loungeId) async {
    await _removeCatalogKey(_loungeKey(loungeId));
  }

  @override
  Future<void> cacheLoungeRooms(String loungeId, List<RoomModel> rooms) async {
    final jsonList = rooms.map((r) => r.toJson()).toList();
    await _writeEnvelope(_roomsKey(loungeId), jsonList);
  }

  @override
  List<RoomModel>? getCachedLoungeRooms(String loungeId) {
    final data = _readEnvelope(_roomsKey(loungeId), loungeRoomsTtl);
    if (data is! List) return null;
    try {
      return data
          .whereType<Map>()
          .map((e) => RoomModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } on Object catch (_) {
      return null;
    }
  }

  @override
  Future<void> invalidateLoungeRooms(String loungeId) async {
    await _removeCatalogKey(_roomsKey(loungeId));
  }

  @override
  Future<void> cacheLoungeMenu(String loungeId, List<ExtraModel> extras) async {
    final jsonList = extras.map((e) => e.toJson()).toList();
    await _writeEnvelope(_extrasKey(loungeId), jsonList);
  }

  @override
  List<ExtraModel>? getCachedLoungeMenu(String loungeId) {
    final data = _readEnvelope(_extrasKey(loungeId), loungeMenuTtl);
    if (data is! List) return null;
    try {
      return data
          .whereType<Map>()
          .map((e) => ExtraModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } on Object catch (_) {
      return null;
    }
  }

  @override
  Future<void> invalidateLoungeMenu(String loungeId) async {
    await _removeCatalogKey(_extrasKey(loungeId));
  }

  @override
  Future<void> cacheCategories(List<CategoryModel> categories) async {
    final jsonList = categories.map((c) => c.toJson()).toList();
    await _writeEnvelope(CachingKey.categoriesCache, jsonList);
  }

  @override
  List<CategoryModel>? getCachedCategories() {
    final data = _readEnvelope(CachingKey.categoriesCache, categoriesTtl);
    if (data is! List) return null;
    try {
      return data
          .whereType<Map>()
          .map((e) => CategoryModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } on Object catch (_) {
      return null;
    }
  }

  @override
  Future<void> invalidateCategories() async {
    await _removeCatalogKey(CachingKey.categoriesCache);
  }

  @override
  Future<void> cachePromotions(List<PromoModel> promotions) async {
    final jsonList = promotions.map((p) => p.toJson()).toList();
    await _writeEnvelope(CachingKey.promotionsCache, jsonList);
  }

  @override
  List<PromoModel>? getCachedPromotions() {
    final data = _readEnvelope(CachingKey.promotionsCache, promotionsTtl);
    if (data is! List) return null;
    try {
      return data
          .whereType<Map>()
          .map((e) => PromoModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } on Object catch (_) {
      return null;
    }
  }

  @override
  Future<void> invalidatePromotions() async {
    await _removeCatalogKey(CachingKey.promotionsCache);
  }

  @override
  Future<void> cacheMyBookings(List<BookingModel> bookings) async {
    final now = _now();
    _myBookingsMirror = List<BookingModel>.unmodifiable(bookings);
    _myBookingsCachedAt = now;

    final encoded = jsonEncode({
      'cachedAt': now.millisecondsSinceEpoch,
      'data': bookings.map((b) => b.toJson()).toList(),
    });
    try {
      await _secureStorage.write(
        key: CachingKey.myBookingsCache,
        value: encoded,
      );
    } on Object catch (e) {
      AppLogger.debug(
        'AppCacheLocalDataSourceImpl.cacheMyBookings secure write failed: $e',
      );
    }
  }

  @override
  List<BookingModel>? getCachedMyBookings() {
    final cachedAt = _myBookingsCachedAt;
    final mirror = _myBookingsMirror;
    if (mirror == null || cachedAt == null) return null;
    final age = _now().millisecondsSinceEpoch - cachedAt.millisecondsSinceEpoch;
    if (age < 0 || age > myBookingsTtl.inMilliseconds) {
      _myBookingsMirror = null;
      _myBookingsCachedAt = null;
      return null;
    }
    return List<BookingModel>.from(mirror);
  }

  @override
  Future<void> hydratePersonalCache() async {
    try {
      final raw = await _secureStorage.read(key: CachingKey.myBookingsCache);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      final cachedAtMs = decoded['cachedAt'];
      final data = decoded['data'];
      if (cachedAtMs is! int || data is! List) return;

      final age = _now().millisecondsSinceEpoch - cachedAtMs;
      if (age < 0 || age > myBookingsTtl.inMilliseconds) {
        await invalidateMyBookings();
        return;
      }

      _myBookingsMirror = data
          .whereType<Map>()
          .map((e) => BookingModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      _myBookingsCachedAt = DateTime.fromMillisecondsSinceEpoch(cachedAtMs);
    } on Object catch (e) {
      AppLogger.debug(
        'AppCacheLocalDataSourceImpl.hydratePersonalCache decode failed: $e',
      );
      await invalidateMyBookings();
    }
  }

  @override
  Future<void> invalidateMyBookings() async {
    _myBookingsMirror = null;
    _myBookingsCachedAt = null;
    try {
      await _secureStorage.delete(key: CachingKey.myBookingsCache);
    } on Object catch (e) {
      AppLogger.debug(
        'AppCacheLocalDataSourceImpl.invalidateMyBookings secure delete failed: $e',
      );
    }
  }

  @override
  Future<void> clearAllCache() async {
    await invalidateMyBookings();

    final keys = _prefs != null
        ? _prefs.getKeys().toList()
        : _memoryCatalog.keys.toList();
    final keysToRemove = keys
        .where(
          (k) =>
              k.startsWith(CachingKey.loungeProfilesPrefix) ||
              k.startsWith(CachingKey.loungeRoomsPrefix) ||
              k.startsWith(CachingKey.loungeExtrasPrefix) ||
              k == CachingKey.categoriesCache ||
              k == CachingKey.promotionsCache ||
              k == CachingKey.myBookingsCache,
        )
        .toList();

    for (final key in keysToRemove) {
      await _removeCatalogKey(key);
    }

    try {
      if (_clearMediaCaches != null) {
        await _clearMediaCaches();
      } else {
        await AppCacheManager.clearAllCaches();
      }
    } on Object catch (e) {
      AppLogger.debug(
        'AppCacheLocalDataSourceImpl.clearAllCache media clear failed: $e',
      );
    }
  }
}
