import 'package:dartz/dartz.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:playspot/art_core/utils/app_logger.dart';
import 'package:playspot/core/cache/preference_manager.dart';
import 'package:playspot/core/error/failures.dart';
import 'package:playspot/core/services/supabase_storage_service.dart';
import 'package:playspot/features/booking/domain/repositories/booking_repository.dart';
import 'package:playspot/features/my_bookings/data/models/booking_model.dart';
import 'package:playspot/features/profile/domain/repositories/profile_repository.dart';
import '../../domain/repositories/checkout_repository.dart';

class CheckoutRepositoryImpl implements CheckoutRepository {
  final BookingRepository _bookingRepository;
  final ProfileRepository _profileRepository;
  final PreferenceManager _preferenceManager;
  final StorageService _storageService;

  const CheckoutRepositoryImpl(
    this._bookingRepository,
    this._profileRepository,
    this._preferenceManager,
    this._storageService,
  );

  @override
  Future<Either<Failure, int>> getTotalBookingsCount() =>
      _profileRepository.getTotalBookingsCount();

  @override
  Future<Either<Failure, Map<String, dynamic>>> quoteBookingCheckout({
    required String holdToken,
    required List<Map<String, dynamic>> roomRequests,
    required List<Map<String, dynamic>> extraItems,
    String? voucherCode,
  }) {
    return _bookingRepository.quoteBookingCheckout(
      holdToken: holdToken,
      roomRequests: roomRequests,
      extraItems: extraItems,
      voucherCode: voucherCode,
    );
  }

  @override
  Future<Either<Failure, Map<String, dynamic>>> createBookingCheckout({
    required String holdToken,
    required List<Map<String, dynamic>> roomRequests,
    required List<Map<String, dynamic>> extraItems,
    String? voucherCode,
    required String paymentMethod,
    String? senderWalletPhone,
    String? transactionReference,
  }) {
    return _bookingRepository.createBookingCheckout(
      holdToken: holdToken,
      roomRequests: roomRequests,
      extraItems: extraItems,
      voucherCode: voucherCode,
      paymentMethod: paymentMethod,
      senderWalletPhone: senderWalletPhone,
      receiptUrl: null,
      transactionReference: transactionReference,
    );
  }

  @override
  Future<Either<Failure, String?>> findRecentUserBookingId({
    required String roomId,
    required DateTime date,
    Duration window = const Duration(minutes: 10),
  }) async {
    final userId = _preferenceManager.userId();
    if (userId == null || userId.isEmpty) {
      return const Right(null);
    }
    return _bookingRepository.findRecentUserBookingId(
      userId: userId,
      roomId: roomId,
      date: date,
      window: window,
    );
  }

  @override
  Future<Either<Failure, Map<String, dynamic>>> acquireBookingHold({
    required List<String> roomIds,
    required DateTime startTime,
    required DateTime endTime,
    int holdMinutes = 10,
  }) {
    return _bookingRepository.acquireBookingHold(
      roomIds: roomIds,
      startTime: startTime,
      endTime: endTime,
      holdMinutes: holdMinutes,
    );
  }

  @override
  Future<Either<Failure, void>> releaseBookingHold(String holdToken) =>
      _bookingRepository.releaseBookingHold(holdToken);

  @override
  Future<Either<Failure, void>> uploadAndAttachPaymentProof({
    required String bookingId,
    required XFile receiptFile,
  }) async {
    try {
      final userId = _preferenceManager.userId();
      if (userId == null || userId.isEmpty) {
        return const Left(ServerFailure('Authenticated user id is missing'));
      }

      final receiptPath = await _storageService.uploadPaymentProof(
        userId: userId,
        bookingId: bookingId,
        file: receiptFile,
      );
      if (receiptPath == null || receiptPath.isEmpty) {
        return const Left(
          ServerFailure('Payment proof upload returned an empty path'),
        );
      }

      return await _bookingRepository.attachBookingReceipt(
        bookingId: bookingId,
        receiptPath: receiptPath,
      );
    } on Object catch (error, stackTrace) {
      AppLogger.error(
        'Payment proof upload threw for booking $bookingId',
        error,
        stackTrace,
      );
      return Left(ServerFailure(error.toString()));
    }
  }

  @override
  Stream<BookingModel> watchBookingStatus(String bookingId) =>
      _bookingRepository.watchBookingStatus(bookingId);
}
