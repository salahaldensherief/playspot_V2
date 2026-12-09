import 'package:equatable/equatable.dart';
import '../../../home/data/models/lounge_model.dart';
import 'lounge_follow_preferences_model.dart';

/// One followed lounge plus its effective notification settings, as returned by
/// `public.get_my_wishlist()`.
///
/// Kept as a pair rather than folded into [LoungeModel] because the preferences
/// are per-user state, not a property of the lounge, and the same lounge is
/// rendered by [LoungeCard] elsewhere without them.
class WishlistEntry extends Equatable {
  final LoungeModel lounge;
  final LoungeFollowPreferences preferences;

  const WishlistEntry({required this.lounge, required this.preferences});

  factory WishlistEntry.fromJson(Map<String, dynamic> json) {
    return WishlistEntry(
      lounge: LoungeModel.fromJson(json),
      preferences: LoungeFollowPreferences.fromWishlistItem(json),
    );
  }

  String get loungeId => lounge.id;

  @override
  List<Object?> get props => [lounge, preferences];
}
