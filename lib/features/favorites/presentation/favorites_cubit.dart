import 'package:flutter_bloc/flutter_bloc.dart';
import '../data/models/lounge_follow_preferences_model.dart';
import '../domain/repositories/favorites_repository.dart';
import 'favorites_state.dart';

class FavoritesCubit extends Cubit<FavoritesState> {
  final FavoritesRepository _repository;

  FavoritesCubit(this._repository) : super(const FavoritesState()) {
    getFavoriteIds();
  }

  Future<void> getFavoriteIds() async {
    final result = await _repository.getFavoriteIds();
    if (isClosed) return;
    result.fold(
      (failure) => null,
      (ids) => emit(state.copyWith(favoriteIds: ids)),
    );
  }

  Future<void> getFavoriteLounges() async {
    if (!isClosed) emit(state.copyWith(status: FavoritesStatus.loading));
    final result = await _repository.getWishlist();
    if (isClosed) return;
    result.fold(
      (failure) => emit(
        state.copyWith(
          status: FavoritesStatus.failure,
          errorMessage: failure.message,
        ),
      ),
      (entries) => emit(
        state.copyWith(
          status: FavoritesStatus.success,
          favoriteLounges: entries.map((entry) => entry.lounge).toList(),
          favoriteIds: entries.map((entry) => entry.loungeId).toList(),
          preferences: {
            for (final entry in entries) entry.loungeId: entry.preferences,
          },
          clearError: true,
        ),
      ),
    );
  }

  /// Follow / unfollow. Following is the love: one object, not two (decision D1).
  Future<void> toggleFavorite(String loungeId, [dynamic lounge]) async {
    final previousIds = List<String>.from(state.favoriteIds);
    final previousLounges = List<dynamic>.from(state.favoriteLounges);
    final isFavorite = previousIds.contains(loungeId);

    final updatedIds = List<String>.from(previousIds);
    final updatedLounges = List<dynamic>.from(previousLounges);

    if (isFavorite) {
      updatedIds.remove(loungeId);
      updatedLounges.removeWhere((l) => l.id == loungeId);
    } else {
      updatedIds.add(loungeId);
      if (lounge != null && !updatedLounges.any((l) => l.id == loungeId)) {
        updatedLounges.add(lounge);
      }
    }
    if (!isClosed) {
      emit(
        state.copyWith(
          favoriteIds: updatedIds,
          favoriteLounges: List.from(updatedLounges),
        ),
      );
    }

    final result = isFavorite
        ? await _repository.removeFavorite(loungeId)
        : await _repository.addFavorite(loungeId);

    if (isClosed) return;

    result.fold(
      (failure) {
        if (!isClosed) {
          emit(
            state.copyWith(
              favoriteIds: previousIds,
              favoriteLounges: List.from(previousLounges),
              errorMessage: failure.message,
            ),
          );
        }
      },
      (_) {
        if (!isClosed && state.status == FavoritesStatus.success) {
          getFavoriteLounges();
        }
      },
    );
  }

  bool isFavorite(String loungeId) => state.favoriteIds.contains(loungeId);

  // ---------------------------------------------------------------------------
  // Follow notification settings
  // ---------------------------------------------------------------------------

  LoungeFollowPreferences preferencesFor(String loungeId) =>
      state.preferencesFor(loungeId);

  /// Loads one lounge's settings for the per-lounge screen.
  ///
  /// Returns the loaded value so the caller can seed local screen state, and
  /// emits into the shared map so the wishlist list stays consistent.
  Future<LoungeFollowPreferences?> loadFollowPreferences(
    String loungeId,
  ) async {
    final result = await _repository.getFollowPreferences(loungeId);
    if (isClosed) return null;

    return result.fold(
      (failure) {
        emit(state.copyWith(errorMessage: failure.message));
        return null;
      },
      (preferences) {
        emit(
          state.copyWith(
            preferences: {...state.preferences, loungeId: preferences},
            clearError: true,
          ),
        );
        return preferences;
      },
    );
  }

  /// Toggles one notification type for one lounge.
  ///
  /// Optimistic, with a full revert and a retryable message on failure: a switch
  /// that silently springs back is worse than an error the user can act on.
  Future<bool> setFollowType(
    String loungeId,
    LoungeNotificationKind kind,
    bool enabled,
  ) async {
    if (state.isMutating) return false;

    final previous = preferencesFor(loungeId);
    final optimistic = previous.withKind(kind, enabled);

    emit(
      state.copyWith(
        preferences: {...state.preferences, loungeId: optimistic},
        isMutating: true,
        clearError: true,
      ),
    );

    final result = await _repository.setFollowType(loungeId, kind, enabled);
    if (isClosed) return false;

    return result.fold(
      (failure) {
        emit(
          state.copyWith(
            preferences: {...state.preferences, loungeId: previous},
            isMutating: false,
            errorMessage: failure.message,
          ),
        );
        return false;
      },
      (saved) {
        emit(
          state.copyWith(
            preferences: {...state.preferences, loungeId: saved},
            isMutating: false,
          ),
        );
        return true;
      },
    );
  }

  /// The whole-lounge switch. Does not unfollow.
  Future<bool> setFollowMasterSwitch(String loungeId, bool enabled) async {
    if (state.isMutating) return false;

    final previous = preferencesFor(loungeId);

    emit(
      state.copyWith(
        preferences: {
          ...state.preferences,
          loungeId: previous.copyWith(notifyEnabled: enabled, isDefault: false),
        },
        isMutating: true,
        clearError: true,
      ),
    );

    final result = await _repository.setFollowMasterSwitch(loungeId, enabled);
    if (isClosed) return false;

    return result.fold(
      (failure) {
        emit(
          state.copyWith(
            preferences: {...state.preferences, loungeId: previous},
            isMutating: false,
            errorMessage: failure.message,
          ),
        );
        return false;
      },
      (saved) {
        emit(
          state.copyWith(
            preferences: {...state.preferences, loungeId: saved},
            isMutating: false,
          ),
        );
        return true;
      },
    );
  }

  /// One-tap mute, used from a notification row.
  Future<bool> muteLounge(String loungeId) async {
    final previous = preferencesFor(loungeId);

    emit(
      state.copyWith(
        preferences: {
          ...state.preferences,
          loungeId: previous.copyWith(notifyEnabled: false, isDefault: false),
        },
        isMutating: true,
        clearError: true,
      ),
    );

    final result = await _repository.muteLounge(loungeId);
    if (isClosed) return false;

    return result.fold(
      (failure) {
        emit(
          state.copyWith(
            preferences: {...state.preferences, loungeId: previous},
            isMutating: false,
            errorMessage: failure.message,
          ),
        );
        return false;
      },
      (_) {
        emit(state.copyWith(isMutating: false));
        return true;
      },
    );
  }

  void clearError() {
    if (!isClosed && state.errorMessage != null) {
      emit(state.copyWith(clearError: true));
    }
  }
}
