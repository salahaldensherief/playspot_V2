import 'package:playspot/art_core/utils/app_logger.dart';
import 'package:playspot/features/profile/domain/repositories/profile_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Shared post-auth background helper that waits for profile creation before
/// syncing the device location once per sign-in/sign-up flow.
class PostAuthLocationSync {
  const PostAuthLocationSync._();

  static Future<void> run(
    ProfileRepository profileRepository, {
    String label = 'auth',
    SupabaseClient? client,
  }) async {
    final supabase = client ?? Supabase.instance.client;
    try {
      for (int i = 0; i < 5; i++) {
        final user = supabase.auth.currentUser;
        if (user == null) return;
        try {
          final res = await supabase
              .from('profiles')
              .select('id')
              .eq('id', user.id)
              .maybeSingle();
          if (res != null) {
            await profileRepository.updateUserLocation();
            return;
          }
        } on Object catch (e) {
          AppLogger.debug('Profile check retry $i failed after $label: $e');
        }
        await Future<void>.delayed(const Duration(seconds: 1));
      }
    } on Object catch (e) {
      AppLogger.debug('Background location update error after $label: $e');
    }
  }
}
