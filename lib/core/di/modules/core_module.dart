import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../cache/preference_manager.dart';
import '../../datasources/local/app_cache_local_data_source.dart';
import '../../services/supabase_storage_service.dart';
import '../../services/social_auth_service.dart';
import '../../services/location_service.dart';
import '../../services/directions_service.dart';
import '../../services/directions_service_impl.dart';
import '../../services/deep_link_service.dart';
import '../../supabase/typed_supabase_client.dart';
import '../../../art_core/presentation/locale_cubit.dart';

final sl = GetIt.instance;

Future<void> initCoreModule() async {
  // Cache (Q-09: unified SharedPreferences + FlutterSecureStorage for personal data)
  await PreferenceManager.init();
  SharedPreferences? sharedPrefs;
  try {
    sharedPrefs = await SharedPreferences.getInstance();
  } on Object catch (_) {
    sharedPrefs = null;
  }
  sl.registerLazySingleton(() => PreferenceManager(prefs: sharedPrefs));
  sl.registerLazySingleton<AppCacheLocalDataSource>(
    () => AppCacheLocalDataSourceImpl(prefs: sharedPrefs),
  );

  // Locale Cubit
  sl.registerFactory(() => LocaleCubit());

  // Supabase
  sl.registerLazySingleton<SupabaseClient>(() => Supabase.instance.client);
  sl.registerLazySingleton<TypedSupabaseClient>(
    () => TypedSupabaseClient(sl<SupabaseClient>()),
  );

  // Services
  sl.registerLazySingleton<StorageService>(
    () => SupabaseStorageServiceImpl(sl()),
  );
  sl.registerLazySingleton<SocialAuthService>(() => SocialAuthServiceImpl());
  sl.registerLazySingleton<LocationService>(() => LocationServiceImpl());
  sl.registerLazySingleton<DirectionsService>(
    () => const DirectionsServiceImpl(),
  );
  sl.registerLazySingleton<DeepLinkService>(() => DeepLinkService(sl()));
}
