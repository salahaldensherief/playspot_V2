import 'package:image_picker/image_picker.dart' show XFile;

import 'package:playspot/art_core/utils/app_logger.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract class StorageService {
  Future<String?> uploadFile({
    required String bucket,
    required String path,
    required XFile file,
  });

  Future<String?> uploadAvatar({required String userId, required XFile file});

  Future<String?> uploadPaymentProof({
    required String userId,
    required String bookingId,
    required XFile file,
  });
}

class SupabaseStorageServiceImpl implements StorageService {
  final SupabaseClient _supabase;

  SupabaseStorageServiceImpl(this._supabase);

  @override
  Future<String?> uploadFile({
    required String bucket,
    required String path,
    required XFile file,
  }) async {
    try {
      await _supabase.storage
          .from(bucket)
          .uploadBinary(
            path,
            await file.readAsBytes(),
            fileOptions: const FileOptions(upsert: true),
          );
      return _supabase.storage.from(bucket).getPublicUrl(path);
    } on Object catch (e, st) {
      AppLogger.error('[StorageService] Upload failed', e, st);
      return null;
    }
  }

  @override
  Future<String?> uploadAvatar({
    required String userId,
    required XFile file,
  }) async {
    final length = await file.length();
    if (length > 2 * 1024 * 1024) {
      AppLogger.error(
        '[StorageService] Avatar size exceeds 2MB limit ($length bytes)',
      );
      return null;
    }

    final fileName = file.name.isNotEmpty ? file.name : file.path;
    final rawExt = fileName.split('.').last.toLowerCase();
    final allowedExts = {'jpg', 'jpeg', 'png', 'webp'};
    final fileExt = allowedExts.contains(rawExt) ? rawExt : 'jpg';
    final path = '$userId/avatar.$fileExt';

    return uploadFile(bucket: 'avatars', path: path, file: file);
  }

  @override
  Future<String?> uploadPaymentProof({
    required String userId,
    required String bookingId,
    required XFile file,
  }) async {
    try {
      final length = await file.length();
      if (length <= 0 || length > 5 * 1024 * 1024) return null;
      final rawExt = file.name.split('.').last.toLowerCase();
      final allowedExts = {'jpg', 'jpeg', 'png', 'webp', 'pdf'};
      final fileExt = allowedExts.contains(rawExt)
          ? rawExt
          : switch (file.mimeType) {
              'image/png' => 'png',
              'image/jpeg' => 'jpg',
              'image/webp' => 'webp',
              'application/pdf' => 'pdf',
              _ => null,
            };
      if (fileExt == null) return null;
      final cleanBookingId = bookingId.replaceAll(
        RegExp(r'\.(jpg|jpeg|png|webp|pdf)$', caseSensitive: false),
        '',
      );
      final path = '$userId/$cleanBookingId/receipt.$fileExt';

      await _supabase.storage
          .from('payment-proofs')
          .uploadBinary(
            path,
            await file.readAsBytes(),
            fileOptions: FileOptions(
              upsert: true,
              contentType: switch (fileExt) {
                'png' => 'image/png',
                'webp' => 'image/webp',
                'pdf' => 'application/pdf',
                _ => 'image/jpeg',
              },
            ),
          );
      return path;
    } on Object catch (e, st) {
      AppLogger.error('[StorageService] Payment proof upload failed', e, st);
      return null;
    }
  }
}
