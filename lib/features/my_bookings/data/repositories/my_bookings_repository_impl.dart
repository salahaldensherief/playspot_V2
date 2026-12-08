import 'dart:async';
import 'package:dartz/dartz.dart';
import '../../../../core/datasources/local/app_cache_local_data_source.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/models/paginated_response.dart';
import '../../../../art_core/utils/app_logger.dart';
import '../../../../core/utils/repository_helper.dart';
import '../../domain/entities/booking_timeline_item.dart';
import '../../domain/repositories/my_bookings_repository.dart';
import '../datasources/remote/my_bookings_remote_data_source.dart';
import '../models/booking_model.dart';

class MyBookingsRepositoryImpl
    with RepositoryHelper
    implements MyBookingsRepository {
  final MyBookingsRemoteDataSource _remoteDataSource;
  final AppCacheLocalDataSource _cacheLocalDataSource;

  MyBookingsRepositoryImpl(this._remoteDataSource, this._cacheLocalDataSource);

  @override
  Future<Either<Failure, List<BookingModel>>> getMyBookings({
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) {
      final cached = _cacheLocalDataSource.getCachedMyBookings();
      if (cached != null && cached.isNotEmpty) {
        // Refresh local cache in background while rendering cached bookings immediately.
        unawaited(
          _remoteDataSource
              .getMyBookings()
              .then(
                (bookings) => _cacheLocalDataSource.cacheMyBookings(bookings),
              )
              .catchError((Object e) {
                AppLogger.debug(
                  'MyBookingsRepositoryImpl background refresh failed: $e',
                );
              }),
        );
        return Right(cached);
      }
    }

    final result = await callRepository(
      () => _remoteDataSource.getMyBookings(),
    );
    if (result.isRight()) {
      final bookings = result.getOrElse(() => const []);
      await _cacheLocalDataSource.cacheMyBookings(bookings);
      return result;
    }

    final fallback = _cacheLocalDataSource.getCachedMyBookings();
    if (fallback != null && fallback.isNotEmpty) {
      return Right(fallback);
    }
    return result;
  }

  @override
  Future<Either<Failure, PaginatedResponse<BookingModel>>>
  getLoungeBookingsPage({
    required String loungeId,
    int page = 1,
    int pageSize = 20,
  }) async {
    return await callRepository(
      () => _remoteDataSource.getLoungeBookingsPage(
        loungeId: loungeId,
        page: page,
        pageSize: pageSize,
      ),
    );
  }

  @override
  Future<Either<Failure, void>> cancelBooking(
    String bookingId,
    String reason,
  ) async {
    final result = await callRepository(
      () => _remoteDataSource.cancelBooking(bookingId, reason),
    );
    if (result.isRight()) {
      await _cacheLocalDataSource.invalidateMyBookings();
    }
    return result;
  }

  @override
  Future<Either<Failure, List<BookingTimelineItem>>> getBookingTimeline(
    String bookingId,
  ) async {
    return await callRepository(
      () => _remoteDataSource.getBookingTimeline(bookingId),
    );
  }
}
