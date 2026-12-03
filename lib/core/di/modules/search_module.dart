import 'package:get_it/get_it.dart';
import '../../../features/home/domain/usecases/discover_lounges_usecase.dart';
import '../../../features/search/data/repositories/search_repository_impl.dart';
import '../../../features/search/domain/repositories/search_repository.dart';
import '../../../features/search/domain/usecases/search_lounges_usecase.dart';
import '../../../features/search/presentation/search_cubit.dart';
import '../../cache/preference_manager.dart';

final sl = GetIt.instance;

void initSearchModule() {
  sl.registerFactory<SearchRepository>(
    () => SearchRepositoryImpl(
      sl<DiscoverLoungesUseCase>(),
      sl<PreferenceManager>(),
    ),
  );
  sl.registerFactory<SearchLoungesUseCase>(
    () => SearchLoungesUseCase(sl<SearchRepository>()),
  );
  sl.registerFactory<SearchCubit>(
    () => SearchCubit(sl<SearchLoungesUseCase>()),
  );
}
