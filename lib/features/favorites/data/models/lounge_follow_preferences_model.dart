import 'package:equatable/equatable.dart';

/// The five things a followed lounge can notify about.
///
/// The wire names must match the `event_kind` values accepted by
/// `private.wishlist_event_priority()` and `public.set_my_follow_type()`.
enum LoungeNotificationKind {
  loungeOpen,
  goodSlot,
  offer,
  tournament,
  roomTypeFree;

  String get wireName => switch (this) {
    LoungeNotificationKind.loungeOpen => 'lounge_open',
    LoungeNotificationKind.goodSlot => 'good_slot',
    LoungeNotificationKind.offer => 'offer',
    LoungeNotificationKind.tournament => 'tournament',
    LoungeNotificationKind.roomTypeFree => 'room_type_free',
  };

  static LoungeNotificationKind? fromWire(String? value) {
    final raw = (value ?? '').trim().toLowerCase();
    for (final kind in LoungeNotificationKind.values) {
      if (kind.wireName == raw) return kind;
    }
    return null;
  }
}

/// Per-lounge notification preferences for one followed lounge.
///
/// Absence of a stored row means "followed with every type on", so the defaults
/// here are all true and [isDefault] tells the UI whether anything was ever set.
class LoungeFollowPreferences extends Equatable {
  final String loungeId;
  final bool notifyEnabled;
  final bool loungeOpen;
  final bool goodSlot;
  final bool offer;
  final bool tournament;
  final bool roomTypeFree;
  final bool isDefault;

  const LoungeFollowPreferences({
    required this.loungeId,
    this.notifyEnabled = true,
    this.loungeOpen = true,
    this.goodSlot = true,
    this.offer = true,
    this.tournament = true,
    this.roomTypeFree = true,
    this.isDefault = true,
  });

  /// Every type on, which is what a new follow starts as.
  factory LoungeFollowPreferences.defaultsFor(String loungeId) =>
      LoungeFollowPreferences(loungeId: loungeId);

  factory LoungeFollowPreferences.fromJson(Map<String, dynamic> json) {
    return LoungeFollowPreferences(
      loungeId: json['lounge_id']?.toString() ?? '',
      notifyEnabled: json['notify_enabled'] as bool? ?? true,
      loungeOpen: json['lounge_open'] as bool? ?? true,
      goodSlot: json['good_slot'] as bool? ?? true,
      offer: json['offer'] as bool? ?? true,
      tournament: json['tournament'] as bool? ?? true,
      roomTypeFree: json['room_type_free'] as bool? ?? true,
      isDefault: json['is_default'] as bool? ?? true,
    );
  }

  /// The `preferences` object embedded in a wishlist item.
  factory LoungeFollowPreferences.fromWishlistItem(Map<String, dynamic> json) {
    final raw = json['preferences'];
    final map = raw is Map
        ? Map<String, dynamic>.from(raw)
        : <String, dynamic>{};
    return LoungeFollowPreferences.fromJson({
      ...map,
      'lounge_id': json['id']?.toString() ?? map['lounge_id'],
    });
  }

  bool isEnabledFor(LoungeNotificationKind kind) => switch (kind) {
    LoungeNotificationKind.loungeOpen => loungeOpen,
    LoungeNotificationKind.goodSlot => goodSlot,
    LoungeNotificationKind.offer => offer,
    LoungeNotificationKind.tournament => tournament,
    LoungeNotificationKind.roomTypeFree => roomTypeFree,
  };

  /// True when this lounge is muted as a whole, which is the one-tap action on a
  /// notification. It is not an unfollow: the lounge stays in the wishlist.
  bool get isMuted => !notifyEnabled;

  int get enabledTypeCount => [
    loungeOpen,
    goodSlot,
    offer,
    tournament,
    roomTypeFree,
  ].where((enabled) => enabled).length;

  LoungeFollowPreferences copyWith({
    bool? notifyEnabled,
    bool? loungeOpen,
    bool? goodSlot,
    bool? offer,
    bool? tournament,
    bool? roomTypeFree,
    bool? isDefault,
  }) {
    return LoungeFollowPreferences(
      loungeId: loungeId,
      notifyEnabled: notifyEnabled ?? this.notifyEnabled,
      loungeOpen: loungeOpen ?? this.loungeOpen,
      goodSlot: goodSlot ?? this.goodSlot,
      offer: offer ?? this.offer,
      tournament: tournament ?? this.tournament,
      roomTypeFree: roomTypeFree ?? this.roomTypeFree,
      isDefault: isDefault ?? this.isDefault,
    );
  }

  LoungeFollowPreferences withKind(LoungeNotificationKind kind, bool enabled) {
    return switch (kind) {
      LoungeNotificationKind.loungeOpen => copyWith(
        loungeOpen: enabled,
        isDefault: false,
      ),
      LoungeNotificationKind.goodSlot => copyWith(
        goodSlot: enabled,
        isDefault: false,
      ),
      LoungeNotificationKind.offer => copyWith(
        offer: enabled,
        isDefault: false,
      ),
      LoungeNotificationKind.tournament => copyWith(
        tournament: enabled,
        isDefault: false,
      ),
      LoungeNotificationKind.roomTypeFree => copyWith(
        roomTypeFree: enabled,
        isDefault: false,
      ),
    };
  }

  @override
  List<Object?> get props => [
    loungeId,
    notifyEnabled,
    loungeOpen,
    goodSlot,
    offer,
    tournament,
    roomTypeFree,
    isDefault,
  ];
}
