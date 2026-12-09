import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../data/models/lounge_follow_preferences_model.dart';
import '../../data/models/wishlist_entry_model.dart';

abstract class FavoritesRepository {
  /// The wishlist: followed lounges with their effective notification settings.
  Future<Either<Failure, List<WishlistEntry>>> getWishlist();

  Future<Either<Failure, List<String>>> getFavoriteIds();
  Future<Either<Failure, void>> addFavorite(String loungeId);
  Future<Either<Failure, void>> removeFavorite(String loungeId);

  Future<Either<Failure, LoungeFollowPreferences>> getFollowPreferences(
    String loungeId,
  );
  Future<Either<Failure, LoungeFollowPreferences>> setFollowType(
    String loungeId,
    LoungeNotificationKind kind,
    bool enabled,
  );
  Future<Either<Failure, LoungeFollowPreferences>> setFollowMasterSwitch(
    String loungeId,
    bool enabled,
  );
  Future<Either<Failure, void>> muteLounge(String loungeId);
}
