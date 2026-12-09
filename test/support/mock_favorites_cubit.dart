import 'package:bloc_test/bloc_test.dart';
import 'package:playspot/features/favorites/presentation/favorites_cubit.dart';
import 'package:playspot/features/favorites/presentation/favorites_state.dart';

/// Shared test double for [FavoritesCubit].
///
/// The follow heart and the follow-settings bell live in the lounge header, so
/// any test that mounts a lounge surface needs this provider even when it does
/// not care about favourites. Stub the state before pumping, e.g.
/// `whenListen(cubit, stream, initialState: const FavoritesState())`.
class MockFavoritesCubit extends MockCubit<FavoritesState>
    implements FavoritesCubit {}
