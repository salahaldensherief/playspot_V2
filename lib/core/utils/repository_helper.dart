import 'dart:async';
import 'dart:io';

import 'package:dartz/dartz.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../art_core/app_strings.dart';
import '../../art_core/exceptions/app_exceptions.dart';
import '../error/failures.dart';
import '../error/supabase_error_mapper.dart';

mixin RepositoryHelper {
  Future<Either<Failure, T>> callRepository<T>(
    Future<T> Function() call,
  ) async {
    try {
      final result = await call();
      return Right(result);
    } on PostgrestException catch (e) {
      return Left(SupabaseErrorMapper.mapPostgrestException(e));
    } on TimeoutException {
      return Left(NetworkFailure(AppStrings.noInternetConnection.tr()));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } on SocketException catch (e) {
      return Left(NetworkFailure(e.message));
    } on AuthException catch (e) {
      return Left(AuthFailure(e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } on AppException catch (e) {
      return Left(ServerFailure(e.message));
    } on Object catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }
}
