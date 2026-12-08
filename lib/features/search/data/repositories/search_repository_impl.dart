import 'package:dartz/dartz.dart';
import 'package:playspot/core/cache/preference_manager.dart';
import 'package:playspot/core/error/failures.dart';
import 'package:playspot/features/home/data/models/home_params.dart';
import 'package:playspot/features/home/data/models/lounge_model.dart';
import 'package:playspot/features/home/domain/usecases/discover_lounges_usecase.dart';
import '../../domain/repositories/search_repository.dart';

class SearchRepositoryImpl implements SearchRepository {
  final DiscoverLoungesUseCase _discoverLoungesUseCase;
  final PreferenceManager _preferenceManager;

  const SearchRepositoryImpl(
    this._discoverLoungesUseCase,
    this._preferenceManager,
  );

  @override
  Future<Either<Failure, List<LoungeModel>>> searchLounges({
    required String query,
    required bool isOpenOnly,
    required String sortType,
  }) {
    final coordinates = _preferenceManager.savedCoordinates();
    final trimmedQuery = query.trim();
    final hasTextQuery = trimmedQuery.isNotEmpty;

    return _discoverLoungesUseCase(
      GetLoungesParams(
        lat: coordinates?.latitude,
        lng: coordinates?.longitude,
        searchQuery: hasTextQuery ? trimmedQuery : null,
        sortType: sortType,
        isOpenOnly: isOpenOnly,
        limit: 100,
        offset: 0,
        radiusKm: hasTextQuery ? null : 100,
      ),
    );
  }
}
