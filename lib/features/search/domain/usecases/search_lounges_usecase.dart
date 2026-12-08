import 'package:dartz/dartz.dart';
import 'package:playspot/core/error/failures.dart';
import 'package:playspot/features/home/data/models/lounge_model.dart';
import '../repositories/search_repository.dart';

class SearchLoungesUseCase {
  final SearchRepository _repository;

  const SearchLoungesUseCase(this._repository);

  Future<Either<Failure, List<LoungeModel>>> call({
    required String query,
    required bool isOpenOnly,
    required String sortType,
  }) {
    return _repository.searchLounges(
      query: query,
      isOpenOnly: isOpenOnly,
      sortType: sortType,
    );
  }
}
