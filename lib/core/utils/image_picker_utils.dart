import 'package:image_picker/image_picker.dart';
import '../../art_core/utils/app_logger.dart';

/// Helper utility for client-side image picking & target compression (< 1080p and ~80% quality)
class ImagePickerUtils {
  static final ImagePicker _picker = ImagePicker();

  /// Picks an image from [source] and compresses it on device targeting < 1080p and ~80% quality.
  static Future<XFile?> pickAndCompressImage(ImageSource source) {
    return pickAndCompressXFile(source);
  }

  /// Keep the plugin's cross-platform file; web paths are blob URLs, not dart:io.
  static Future<XFile?> pickAndCompressXFile(ImageSource source) async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1080,
        maxHeight: 1080,
      );

      if (picked != null) {
        return picked;
      }
    } on Object catch (e) {
      AppLogger.debug('ImagePickerUtils.pickAndCompressXFile failed: $e');
    }
    return null;
  }
}
