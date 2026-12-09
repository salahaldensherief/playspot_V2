import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/lounge_follow_preferences_model.dart';
import '../../models/wishlist_entry_model.dart';

abstract class FavoritesRemoteDataSource {
  /// The wishlist: every followed lounge, in follow order, each carrying the
  /// effective per-lounge notification preferences.
  ///
  /// Unlike the old `getFavorites`, a lounge that is no longer active is kept in
  /// the list rather than dropped, so a user does not silently lose a bookmark
  /// because a lounge had a bad month.
  Future<List<WishlistEntry>> getWishlist();

  Future<List<String>> getFavoriteIds();
  Future<void> addFavorite(String loungeId);
  Future<void> removeFavorite(String loungeId);

  Future<LoungeFollowPreferences> getFollowPreferences(String loungeId);
  Future<LoungeFollowPreferences> setFollowType(
    String loungeId,
    LoungeNotificationKind kind,
    bool enabled,
  );
  Future<LoungeFollowPreferences> setFollowMasterSwitch(
    String loungeId,
    bool enabled,
  );
  Future<void> muteLounge(String loungeId);
}

class FavoritesRemoteDataSourceImpl implements FavoritesRemoteDataSource {
  final SupabaseClient _client;

  FavoritesRemoteDataSourceImpl(this._client);

  String? get _currentUserId {
    final uid = _client.auth.currentUser?.id;
    if (uid == null || uid.trim().isEmpty) return null;
    return uid;
  }

  @override
  Future<List<WishlistEntry>> getWishlist() async {
    final userId = _currentUserId;
    if (userId == null) return [];

    final response = await _client.rpc(
      'get_my_wishlist',
      params: {'p_limit': 100, 'p_offset': 0},
    );

    if (response is! Map) return [];

    final rawItems = response['items'];
    if (rawItems is! List) return [];

    final entries = <WishlistEntry>[];
    for (final raw in rawItems) {
      if (raw is! Map) continue;
      final item = Map<String, dynamic>.from(raw);
      final id = item['id']?.toString() ?? '';
      if (id.isEmpty) continue;
      entries.add(WishlistEntry.fromJson(item));
    }
    return entries;
  }

  @override
  Future<void> addFavorite(String loungeId) async {
    final userId = _currentUserId;
    if (userId == null) {
      throw const AuthException('User is not authenticated');
    }

    await _client.from('favorites').upsert({
      'user_id': userId,
      'lounge_id': loungeId,
    }, onConflict: 'user_id,lounge_id');
  }

  @override
  Future<void> removeFavorite(String loungeId) async {
    final userId = _currentUserId;
    if (userId == null) {
      throw const AuthException('User is not authenticated');
    }

    await _client
        .from('favorites')
        .delete()
        .eq('user_id', userId)
        .eq('lounge_id', loungeId);
  }

  @override
  Future<List<String>> getFavoriteIds() async {
    final userId = _currentUserId;
    if (userId == null) return [];

    final response = await _client
        .from('favorites')
        .select('lounge_id')
        .eq('user_id', userId);

    return (response as List).map((e) => e['lounge_id'].toString()).toList();
  }

  @override
  Future<LoungeFollowPreferences> getFollowPreferences(String loungeId) async {
    final response = await _client.rpc(
      'get_my_follow_preferences',
      params: {'p_lounge_id': loungeId},
    );
    return _parsePreferences(response, loungeId);
  }

  @override
  Future<LoungeFollowPreferences> setFollowType(
    String loungeId,
    LoungeNotificationKind kind,
    bool enabled,
  ) async {
    final response = await _client.rpc(
      'set_my_follow_type',
      params: {
        'p_lounge_id': loungeId,
        'p_kind': kind.wireName,
        'p_enabled': enabled,
      },
    );
    return _parsePreferences(response, loungeId);
  }

  @override
  Future<LoungeFollowPreferences> setFollowMasterSwitch(
    String loungeId,
    bool enabled,
  ) async {
    // The whole-row RPC is used for the master switch because it is the only
    // writer that changes notify_enabled without also resetting the type flags.
    final current = await getFollowPreferences(loungeId);
    final response = await _client.rpc(
      'set_my_follow_preferences',
      params: {
        'p_lounge_id': loungeId,
        'p_notify_enabled': enabled,
        'p_notify_lounge_open': current.loungeOpen,
        'p_notify_good_slot': current.goodSlot,
        'p_notify_offer': current.offer,
        'p_notify_tournament': current.tournament,
        'p_notify_room_type': current.roomTypeFree,
      },
    );
    return _parsePreferences(response, loungeId);
  }

  @override
  Future<void> muteLounge(String loungeId) async {
    await _client.rpc(
      'mute_my_lounge_notifications',
      params: {'p_lounge_id': loungeId},
    );
  }

  LoungeFollowPreferences _parsePreferences(dynamic response, String loungeId) {
    if (response is Map) {
      final map = Map<String, dynamic>.from(response);
      if (map['lounge_id'] == null) {
        map['lounge_id'] = loungeId;
      }
      return LoungeFollowPreferences.fromJson(map);
    }
    return LoungeFollowPreferences.defaultsFor(loungeId);
  }
}
