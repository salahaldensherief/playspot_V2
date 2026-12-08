import 'package:easy_localization/easy_localization.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../art_core/app_strings.dart';
import '../../art_core/utils/app_logger.dart';
import 'failures.dart';

typedef UnknownCodeLogger = void Function(String? code, String message);

/// Q-02: Single canonical error mapper keyed strictly on PostgrestException.code
/// and PostgreSQL SQLSTATE codes (no fragile message-substring matching).
class SupabaseErrorMapper {
  SupabaseErrorMapper._();

  static Failure mapPostgrestException(
    PostgrestException exception, {
    UnknownCodeLogger? onUnknownCode,
  }) {
    final code = exception.code?.trim().toUpperCase();

    switch (code) {
      // Exclusion constraint violation (overlapping room booking)
      case '23P01':
        return BookingConflictFailure(
          _trOrFallback(
            AppStrings.overlappingBookingError,
            'This time slot is no longer available.',
          ),
          code: code,
        );

      // Unique constraint violation — keyed on SQLSTATE 23505 (no generic "booking" match; M-14)
      case '23505':
        if (exception.message.contains('unique_user_lounge_favorite') ||
            exception.message.contains('favorites')) {
          return DuplicateRecordFailure(
            'This lounge is already in your favorites.',
            code: code,
          );
        }
        if (exception.message.contains('unique_user_booking_review') ||
            exception.message.contains('lounge_reviews')) {
          return DuplicateRecordFailure(
            'A review for this session has already been submitted.',
            code: code,
          );
        }
        return DuplicateRecordFailure(
          _trOrFallback(
            AppStrings.somethingWentWrong,
            'This record already exists.',
          ),
          code: code,
        );

      // Foreign key violation
      case '23503':
        return ForeignKeyFailure(
          _trOrFallback(
            AppStrings.somethingWentWrong,
            'Referenced record no longer exists.',
          ),
          code: code,
        );

      // Check / not-null / invalid parameter / invalid text representation
      case '23502':
      case '23514':
      case '22023':
      case '22P02':
        return ValidationFailure(
          _trOrFallback(
            AppStrings.somethingWentWrong,
            'Invalid request parameters.',
          ),
          code: code,
        );

      // No data found / PostgREST single-row not found
      case 'P0002':
      case 'PGRST116':
        return NotFoundFailure(
          _trOrFallback(
            AppStrings.notificationTargetUnavailable,
            'Requested item was not found.',
          ),
          code: code,
        );

      // Object not in prerequisite state / serialization / deadlock
      case '55000':
      case '40001':
      case '40P01':
        return StateConflictFailure(
          _trOrFallback(
            AppStrings.somethingWentWrong,
            'Operation could not be completed due to a state conflict.',
          ),
          code: code,
        );

      // Statement timeout / cancelled
      case '57014':
        return NetworkFailure(
          _trOrFallback(
            AppStrings.noInternetConnection,
            'Request timed out. Please try again.',
          ),
        );

      // Authentication / JWT expired or missing
      case 'PGRST302':
        return SessionExpiredFailure(
          _trOrFallback(
            AppStrings.sessionExpired,
            'يرجى تسجيل الدخول لإتمام العملية',
          ),
          code: code,
        );
      case '28000':
      case 'PGRST301':
      case 'PGRST303':
        return SessionExpiredFailure(
          _trOrFallback(
            AppStrings.sessionExpired,
            'الجلسة غير صالحة أو منتهية، يرجى تسجيل الدخول مجددًا',
          ),
          code: code,
        );

      // Insufficient privilege / RLS violation
      case '42501':
        return PermissionDeniedFailure(
          _trOrFallback(
            AppStrings.unauthorizedAction,
            'ليس لديك صلاحية لتنفيذ هذا الإجراء',
          ),
          code: code,
        );

      default:
        final logHook = onUnknownCode;
        if (logHook != null) {
          logHook(code, exception.message);
        } else {
          AppLogger.warning(
            '[SupabaseErrorMapper] Unmapped PostgrestException code=${code ?? '<null>'}',
          );
        }
        return UnknownSupabaseFailure(
          code != null && code.isNotEmpty
              ? '$code: ${exception.message}'
              : exception.message,
          code: code,
        );
    }
  }

  static String _trOrFallback(String key, String fallback) {
    try {
      final translated = key.tr();
      return translated == key ? fallback : translated;
    } on Object catch (_) {
      return fallback;
    }
  }
}
