import 'dart:async';
import 'dart:developer';

import 'package:dartz/dartz.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:playspot/core/error/failures.dart';
import 'package:playspot/features/booking/domain/repositories/booking_repository.dart';
import 'package:playspot/features/booking/domain/services/booking_availability_service.dart';
import 'package:playspot/features/home/data/models/category_model.dart';
import 'package:playspot/features/home/data/models/lounge_model.dart';
import 'package:playspot/features/home/domain/repositories/home_repository.dart';
import 'package:playspot/features/lounge_details/data/models/extra_model.dart';
import 'package:playspot/features/lounge_details/data/models/lounge_details_params.dart';
import 'package:playspot/features/lounge_details/data/models/review_model.dart';
import 'package:playspot/features/lounge_details/data/models/room_model.dart';
import 'package:playspot/features/lounge_details/domain/repositories/lounge_details_repository.dart';
import 'package:playspot/features/lounge_details/domain/entities/lounge_operating_status.dart';
import 'package:playspot/features/tournaments/domain/entities/tournament_entity.dart';
import 'package:playspot/features/tournaments/domain/usecases/get_tournaments_usecase.dart';

import 'lounge_details_state.dart';

class LoungeDetailsCubit extends Cubit<LoungeDetailsState> {
  int _detailsEpoch = 0;
  int _categoryRequestVersion = 0;
  final LoungeDetailsRepository _loungeDetailsRepository;
  final HomeRepository _homeRepository;
  final BookingRepository _bookingRepository;
  final GetTournamentsUseCase _getTournamentsUseCase;
  final BookingAvailabilityService _availabilityService;

  LoungeDetailsCubit(
    this._loungeDetailsRepository,
    this._homeRepository,
    this._bookingRepository,
    this._getTournamentsUseCase, [
    BookingAvailabilityService? availabilityService,
  ]) : _availabilityService =
           availabilityService ?? const BookingAvailabilityService(),
       super(const LoungeDetailsState());

  @override
  void emit(LoungeDetailsState state) {
    if (isClosed) return;
    super.emit(state);
  }

  void init(LoungeModel lounge) {
    final ids = lounge.discoveryActivityIds;
    emit(
      LoungeDetailsState(
        lounge: lounge,
        selectedCategory: ids != null && ids.length == 1 ? ids.single : '',
      ),
    );
    getLoungeDetails(lounge.id);
  }

  Future<void> initById(String loungeId) async {
    final epoch = ++_detailsEpoch;
    emit(state.copyWith(status: LoungeDetailsStatus.loading));
    final result = await _homeRepository.getLoungeById(loungeId);
    if (isClosed || epoch != _detailsEpoch) return;
    result.fold(
      (failure) => emit(state.copyWith(status: LoungeDetailsStatus.error)),
      (lounge) {
        if (lounge != null) {
          init(lounge);
        } else {
          emit(state.copyWith(status: LoungeDetailsStatus.error));
        }
      },
    );
  }

  Future<void> getLoungeDetails(String loungeId) async {
    if (loungeId.isEmpty) return;
    final epoch = ++_detailsEpoch;
    ++_categoryRequestVersion;
    emit(
      state.copyWith(
        status: LoungeDetailsStatus.loading,
        clearOperatingStatus: true,
      ),
    );

    try {
      log("FETCHING LOUNGE DETAILS IN PARALLEL...");
      final results = await Future.wait([
        _loungeDetailsRepository.getRoomsByLoungeId(
          loungeId,
          forceRefresh: false,
          categoryId: state.selectedCategory.isEmpty
              ? null
              : state.selectedCategory,
        ),
        _loungeDetailsRepository.getExtras(loungeId),
        _loungeDetailsRepository.getLoungeCategories(loungeId),
        _loungeDetailsRepository.getLoungeReviews(loungeId),
        _getTournamentsUseCase(loungeId: loungeId),
        _loungeDetailsRepository.getLoungeOperatingStatus(loungeId),
      ]);
      if (isClosed || epoch != _detailsEpoch) return;

      final roomsRes = results[0] as Either<Failure, List<RoomModel>>;
      final extrasRes = results[1] as Either<Failure, List<ExtraModel>>;
      final categoriesRes = results[2] as Either<Failure, List<CategoryModel>>;
      final reviewsRes = results[3] as Either<Failure, List<ReviewModel>>;
      final tournamentsRes =
          results[4] as Either<Failure, List<TournamentEntity>>;
      final operatingStatusRes =
          results[5] as Either<Failure, LoungeOperatingStatus?>;

      List<RoomModel>? rooms;
      List<ExtraModel>? extras;
      List<CategoryModel>? deviceCategories;
      List<ReviewModel>? reviews;
      List<TournamentEntity> tournaments = [];
      LoungeOperatingStatus? operatingStatus;

      roomsRes.fold(
        (l) {
          log("Rooms Fold Failure");
          throw Exception("Rooms: ${l.message}");
        },
        (r) {
          rooms = r;
        },
      );
      extrasRes.fold(
        (l) {
          log("Extras Fold Failure: ${l.message}");
          extras = [];
        },
        (r) {
          extras = r;
        },
      );
      categoriesRes.fold(
        (l) {
          log("Categories Fold Failure: ${l.message}");
          deviceCategories = [];
        },
        (r) {
          deviceCategories = r;
        },
      );
      reviewsRes.fold(
        (l) {
          log("Reviews Fold Failure: ${l.message}");
        },
        (r) {
          reviews = r;
        },
      );
      tournamentsRes.fold(
        (l) {
          log("Tournaments Fold Failure: ${l.message}");
          tournaments = [];
        },
        (t) {
          tournaments = t;
        },
      );
      operatingStatusRes.fold(
        (_) => operatingStatus = const LoungeOperatingStatus(
          status: 'unavailable',
          canBookOnline: false,
        ),
        (s) => operatingStatus =
            s ??
            const LoungeOperatingStatus(
              status: 'unavailable',
              canBookOnline: false,
            ),
      );
      emit(state.copyWith(operatingStatus: operatingStatus));

      var resolvedRooms =
          rooms ??
          (state.rooms.isNotEmpty
              ? state.rooms
              : throw Exception('Critical room data loading failed'));
      final discoveryIds = state.discoverySelectionCleared
          ? null
          : state.lounge?.discoveryActivityIds;
      if (discoveryIds != null) {
        resolvedRooms = resolvedRooms.where(state.matchesDiscovery).toList();
      }
      final date = state.selectedDate ?? DateTime.now();

      final loadedLounge = state.lounge;
      if (loadedLounge == null) {
        throw Exception('Lounge details missing');
      }
      final loadedReviews = reviews;
      final currentLounge = loadedReviews == null
          ? loadedLounge
          : LoungeModel.fromJson({
              ...loadedLounge.toJson(),
              'total_reviews': loadedReviews.length,
              'rating': loadedReviews.isEmpty
                  ? 0
                  : loadedReviews.fold<double>(
                          0,
                          (sum, review) => sum + review.rating,
                        ) /
                        loadedReviews.length,
            });

      final updateParams = UpdateBookingsParams(
        loungeId: loungeId,
        date: date,
        rooms: resolvedRooms,
        extras: extras ?? [],
        lounge: currentLounge,
        deviceCategories: deviceCategories ?? [],
        reviews: loadedReviews,
        operatingStatus: operatingStatus,
      );

      await _updateBookings(
        updateParams,
        tournaments: tournaments,
        detailsEpoch: epoch,
        requestToken: _selectDateFetchToken,
      );
      log("getLoungeDetails COMPLETED");
    } on Object catch (e, stack) {
      if (isClosed || epoch != _detailsEpoch) return;
      log("CUBIT ERROR: $e", stackTrace: stack);
      emit(state.copyWith(status: LoungeDetailsStatus.error));
    }
  }

  int _selectDateFetchToken = 0;

  /// Non-flickering date selection: Only sets `isDateLoading: true` without toggling global status to loading
  Future<void> selectDate(DateTime date) async {
    unawaited(HapticFeedback.selectionClick());
    final currentLounge = state.lounge;
    if (state.rooms.isEmpty || currentLounge == null) {
      emit(state.copyWith(selectedDate: date));
      return;
    }

    final currentToken = ++_selectDateFetchToken;
    emit(state.copyWith(selectedDate: date, isDateLoading: true));

    try {
      await _updateBookings(
        UpdateBookingsParams(
          loungeId: currentLounge.id,
          date: date,
          rooms: state.rooms,
          extras: state.extras,
          lounge: currentLounge,
          deviceCategories: state.deviceCategories,
          reviews: state.reviews,
        ),
        requestToken: currentToken,
        detailsEpoch: _detailsEpoch,
      );
    } on Object {
      if (currentToken == _selectDateFetchToken) {
        emit(state.copyWith(isDateLoading: false));
      }
    }
  }

  Future<void> _updateBookings(
    UpdateBookingsParams params, {
    List<TournamentEntity>? tournaments,
    int? requestToken,
    int? detailsEpoch,
  }) async {
    log("FETCHING BOOKINGS FOR DATE: ${params.date}");
    final bookingsResult = await _bookingRepository.getRoomBookingsForDate(
      params.loungeId,
      params.date,
    );
    if (isClosed ||
        (detailsEpoch != null && detailsEpoch != _detailsEpoch) ||
        state.lounge?.id != params.loungeId) {
      return;
    }

    if (requestToken != null && requestToken != _selectDateFetchToken) {
      log("STALE DATE FETCH DISCARDED for token: $requestToken");
      return;
    }

    bookingsResult.fold(
      (failure) {
        log("CRITICAL BOOKINGS ERROR: ${failure.message}");
        final currentRooms = state.rooms.isNotEmpty
            ? state.rooms
            : params.rooms;
        emit(
          state.copyWith(
            isDateLoading: false,
            availabilityLoadFailed: true,
            status: currentRooms.isNotEmpty
                ? LoungeDetailsStatus.success
                : LoungeDetailsStatus.error,
            rooms: currentRooms,
            extras: state.extras.isNotEmpty ? state.extras : params.extras,
            lounge: params.lounge,
            operatingStatus: params.operatingStatus ?? state.operatingStatus,
          ),
        );
      },
      (rawBookings) {
        log("BOOKINGS FETCHED SUCCESSFULLY: ${rawBookings.length} found");
        final List<String> fullyBookedIds = [];
        final opHours = _availabilityService.calculateOperationalHours(
          params.lounge.opensAt,
          params.lounge.closesAt,
        );
        final bookedSlotsByRoom = _availabilityService.groupBookedSlotsByRoom(
          rawBookings,
          params.date,
        );

        for (final room in params.rooms) {
          final slots = bookedSlotsByRoom[room.id] ?? [];
          double totalBookedHours = 0;
          for (final slot in slots) {
            totalBookedHours += slot.durationInHours;
          }

          if (totalBookedHours >= opHours) {
            fullyBookedIds.add(room.id);
          }
        }

        final allActivities =
            params.deviceCategories?.map((c) => c.nameEn).toList() ??
            params.rooms.expand((r) => r.activityNames).toSet().toList();

        allActivities.sort((a, b) {
          if (a.toLowerCase().contains('ps')) return -1;
          if (b.toLowerCase().contains('ps')) return 1;
          return a.compareTo(b);
        });

        final Set<String> updatedSelectedRooms =
            Set<String>.from(state.selectedRoomIds)..removeWhere(
              (id) =>
                  fullyBookedIds.contains(id) ||
                  !params.rooms.any((room) => room.id == id),
            );

        emit(
          state.copyWith(
            status: LoungeDetailsStatus.success,
            isDateLoading: false,
            availabilityLoadFailed: false,
            rooms: params.rooms,
            extras: params.extras,
            reviews: params.reviews ?? state.reviews,
            tournaments: tournaments ?? state.tournaments,
            bookedRoomIds: fullyBookedIds,
            bookedSlotsByRoom: bookedSlotsByRoom,
            categories: allActivities,
            deviceCategories: params.deviceCategories ?? state.deviceCategories,
            selectedDate: params.date,
            availableRoomsCount: params.rooms.length - fullyBookedIds.length,
            selectedCategory: state.selectedCategory,
            selectedRoomIds: updatedSelectedRooms,
            lounge: params.lounge,
            operatingStatus: params.operatingStatus ?? state.operatingStatus,
          ),
        );
      },
    );
  }

  void toggleRoomSelection(String roomId) {
    unawaited(HapticFeedback.selectionClick());
    final updated = Set<String>.from(state.selectedRoomIds);
    if (updated.contains(roomId)) {
      updated.remove(roomId);
    } else {
      updated.add(roomId);
    }
    emit(state.copyWith(selectedRoomIds: updated));
  }

  void clearSelectedRooms() {
    emit(state.copyWith(selectedRoomIds: const {}));
  }

  void setSpaceType(String spaceType) {
    if (state.selectedSpaceType == spaceType) return;
    unawaited(HapticFeedback.selectionClick());
    emit(state.copyWith(selectedSpaceType: spaceType));
  }

  void setRoomPlayMode(String roomId, String mode) {
    unawaited(HapticFeedback.selectionClick());
    final updated = Map<String, String>.from(state.roomPlayModes);
    updated[roomId] = mode;
    emit(state.copyWith(roomPlayModes: updated));
  }

  void updateRoomExtraControllers(String roomId, int delta) {
    unawaited(HapticFeedback.selectionClick());
    final current = state.roomExtraControllers[roomId] ?? 0;
    final updated = Map<String, int>.from(state.roomExtraControllers);
    updated[roomId] = (current + delta).clamp(0, 4);
    emit(state.copyWith(roomExtraControllers: updated));
  }

  void setCategory(String categoryId) async {
    if (state.selectedCategory == categoryId &&
        (state.discoverySelectionCleared ||
            state.lounge?.discoveryActivityIds == null)) {
      return;
    }

    final loungeId = state.lounge?.id ?? '';
    if (loungeId.isEmpty) return;
    final requestVersion = ++_categoryRequestVersion;
    final detailsEpoch = _detailsEpoch;

    unawaited(HapticFeedback.selectionClick());
    emit(
      state.copyWith(
        selectedCategory: categoryId,
        discoverySelectionCleared: true,
        status: LoungeDetailsStatus.loading,
      ),
    );

    final result = await _loungeDetailsRepository.getRoomsByLoungeId(
      loungeId,
      categoryId: categoryId.toLowerCase() == 'all' ? null : categoryId,
    );
    if (isClosed ||
        requestVersion != _categoryRequestVersion ||
        detailsEpoch != _detailsEpoch ||
        state.lounge?.id != loungeId) {
      return;
    }

    result.fold(
      (failure) => emit(state.copyWith(status: LoungeDetailsStatus.error)),
      (rooms) {
        final visibleAndSelected = [
          ...rooms,
          ...state.selectedRooms.where(
            (selected) => !rooms.any((room) => room.id == selected.id),
          ),
        ];
        emit(
          state.copyWith(
            status: LoungeDetailsStatus.success,
            rooms: visibleAndSelected,
            selectedRoomIds: state.selectedRoomIds.intersection(
              visibleAndSelected.map((room) => room.id).toSet(),
            ),
            selectedCategory: categoryId,
          ),
        );
      },
    );
  }

  void updateExtraQuantity(String extraId, int delta) {
    unawaited(HapticFeedback.selectionClick());
    final currentQty = state.selectedExtras[extraId] ?? 0;
    final newQty = (currentQty + delta).clamp(0, 99);
    final updatedExtras = Map<String, int>.from(state.selectedExtras);

    if (newQty == 0) {
      updatedExtras.remove(extraId);
    } else {
      updatedExtras[extraId] = newQty;
    }

    emit(state.copyWith(selectedExtras: updatedExtras));
  }

  void clearSelectedExtras() {
    if (state.selectedExtras.isEmpty) return;
    emit(state.copyWith(selectedExtras: const {}));
  }

  /// Check the live catalogue before offering food with a booking. Cached
  /// products may belong to a lounge that has stopped serving canteen items.
  /// Returns null when the catalogue could not be checked.
  Future<bool?> refreshBookingCanteen(String loungeId) async {
    final result = await _loungeDetailsRepository.getExtras(
      loungeId,
      forceRefresh: true,
    );
    if (isClosed || state.lounge?.id != loungeId) return null;
    return result.fold((_) => null, (extras) {
      final available = extras.where((extra) => extra.isAvailable).toList();
      final ids = available.map((extra) => extra.id).toSet();
      final selected = Map<String, int>.from(state.selectedExtras)
        ..removeWhere((id, _) => !ids.contains(id));
      emit(state.copyWith(extras: available, selectedExtras: selected));
      return available.isNotEmpty;
    });
  }
}
