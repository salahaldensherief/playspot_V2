import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/utils/repository_helper.dart';
import '../../data/models/lounge_follow_preferences_model.dart';
import '../../data/models/wishlist_entry_model.dart';
import '../../domain/repositories/favorites_repository.dart';
import '../datasources/remote/favorites_remote_data_source.dart';

class FavoritesRepositoryImpl
    with RepositoryHelper
    implements FavoritesRepository {
  final FavoritesRemoteDataSource _remoteDataSource;

  FavoritesRepositoryImpl(this._remoteDataSource);

  @override
  Future<Either<Failure, List<WishlistEntry>>> getWishlist() async {
    return await callRepository(() => _remoteDataSource.getWishlist());
  }

  @override
  Future<Either<Failure, void>> addFavorite(String loungeId) async {
    final result = await callRepository(
      () => _remoteDataSource.addFavorite(loungeId),
    );
    return result.fold((failure) {
      if (failure is DuplicateRecordFailure) {
        return const Right(null); // Silent success if already followed
      }
      return Left(failure);
    }, (success) => Right(success));
  }

  @override
  Future<Either<Failure, void>> removeFavorite(String loungeId) async {
    return await callRepository(
      () => _remoteDataSource.removeFavorite(loungeId),
    );
  }

  @override
  Future<Either<Failure, List<String>>> getFavoriteIds() async {
    return await callRepository(() => _remoteDataSource.getFavoriteIds());
  }

  @override
  Future<Either<Failure, LoungeFollowPreferences>> getFollowPreferences(
    String loungeId,
  ) async {
    return await callRepository(
      () => _remoteDataSource.getFollowPreferences(loungeId),
    );
  }

  @override
  Future<Either<Failure, LoungeFollowPreferences>> setFollowType(
    String loungeId,
    LoungeNotificationKind kind,
    bool enabled,
  ) async {
    return await callRepository(
      () => _remoteDataSource.setFollowType(loungeId, kind, enabled),
    );
  }

  @override
  Future<Either<Failure, LoungeFollowPreferences>> setFollowMasterSwitch(
    String loungeId,
    bool enabled,
  ) async {
    return await callRepository(
      () => _remoteDataSource.setFollowMasterSwitch(loungeId, enabled),
    );
  }

  @override
  Future<Either<Failure, void>> muteLounge(String loungeId) async {
    return await callRepository(() => _remoteDataSource.muteLounge(loungeId));
  }
}
