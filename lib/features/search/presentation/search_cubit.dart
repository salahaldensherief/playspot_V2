import 'package:flutter_bloc/flutter_bloc.dart';
import '../domain/usecases/search_lounges_usecase.dart';
import 'search_state.dart';

class SearchCubit extends Cubit<SearchState> {
  final SearchLoungesUseCase _searchLoungesUseCase;

  int _requestToken = 0;

  SearchCubit(this._searchLoungesUseCase) : super(const SearchState());

  Future<void> search({
    String query = '',
    bool isOpenOnly = false,
    String sortType = 'nearest',
  }) async {
    final requestToken = ++_requestToken;

    emit(state.copyWith(status: SearchStatus.loading, clearError: true));

    final result = await _searchLoungesUseCase(
      query: query,
      isOpenOnly: isOpenOnly,
      sortType: sortType,
    );

    if (requestToken != _requestToken || isClosed) return;

    result.fold(
      (failure) => emit(
        state.copyWith(
          status: SearchStatus.failure,
          errorMessage: failure.message,
        ),
      ),
      (lounges) => emit(
        state.copyWith(
          status: SearchStatus.success,
          lounges: lounges,
          clearError: true,
        ),
      ),
    );
  }
}
