import 'package:dartz/dartz.dart';
import 'package:playspot/core/error/failures.dart';
import 'package:playspot/features/home/data/models/lounge_model.dart';

abstract class SearchRepository {
  Future<Either<Failure, List<LoungeModel>>> searchLounges({
    required String query,
    required bool isOpenOnly,
    required String sortType,
  });
}
