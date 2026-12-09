import 'package:equatable/equatable.dart';
import '../data/models/lounge_follow_preferences_model.dart';
import '../../home/data/models/lounge_model.dart';

enum FavoritesStatus { initial, loading, success, failure }

class FavoritesState extends Equatable {
  final List<String> favoriteIds;
  final List<LoungeModel> favoriteLounges;
  final FavoritesStatus status;
  final String? errorMessage;

  /// Effective notification settings per followed lounge, keyed by lounge id.
  /// A lounge missing from this map is followed with every type on.
  final Map<String, LoungeFollowPreferences> preferences;

  /// A follow/unfollow or a settings write is in flight. Used to keep a switch
  /// from being tapped twice and to show a retryable error instead of a silent
  /// revert.
  final bool isMutating;

  const FavoritesState({
    this.favoriteIds = const [],
    this.favoriteLounges = const [],
    this.status = FavoritesStatus.initial,
    this.errorMessage,
    this.preferences = const {},
    this.isMutating = false,
  });

  LoungeFollowPreferences preferencesFor(String loungeId) =>
      preferences[loungeId] ?? LoungeFollowPreferences.defaultsFor(loungeId);

  bool get isEmpty =>
      status == FavoritesStatus.success && favoriteLounges.isEmpty;

  FavoritesState copyWith({
    List<String>? favoriteIds,
    List<LoungeModel>? favoriteLounges,
    FavoritesStatus? status,
    String? errorMessage,
    Map<String, LoungeFollowPreferences>? preferences,
    bool? isMutating,
    bool clearError = false,
  }) {
    return FavoritesState(
      favoriteIds: favoriteIds ?? this.favoriteIds,
      favoriteLounges: favoriteLounges ?? this.favoriteLounges,
      status: status ?? this.status,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      preferences: preferences ?? this.preferences,
      isMutating: isMutating ?? this.isMutating,
    );
  }

  @override
  List<Object?> get props => [
    favoriteIds,
    favoriteLounges,
    status,
    errorMessage,
    preferences,
    isMutating,
  ];
}
