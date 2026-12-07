import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:playspot/core/services/supabase_storage_service.dart';
import 'package:playspot/features/booking/domain/repositories/booking_repository.dart';

enum ReceiptUploadStatus { idle, uploading, attached, failed }

class ReceiptUploadState extends Equatable {
  final ReceiptUploadStatus status;
  final String? path;
  const ReceiptUploadState(this.status, {this.path});

  @override
  List<Object?> get props => [status, path];
}

/// Recover proof attachment for an existing booking; never repeats checkout or
/// writes a payment. The canonical RPC authorizes the current customer/status.
class BookingReceiptUploadCubit extends Cubit<ReceiptUploadState> {
  final StorageService storage;
  final BookingRepository bookings;
  final String bookingId;
  final String? Function() currentUserId;

  BookingReceiptUploadCubit({
    required this.storage,
    required this.bookings,
    required this.bookingId,
    required this.currentUserId,
  }) : super(const ReceiptUploadState(ReceiptUploadStatus.idle));

  Future<void> upload(XFile file) async {
    if (isClosed ||
        state.status == ReceiptUploadStatus.uploading ||
        state.status == ReceiptUploadStatus.attached) {
      return;
    }
    final actor = currentUserId();
    if (actor == null || actor.isEmpty) {
      emit(const ReceiptUploadState(ReceiptUploadStatus.failed));
      return;
    }
    emit(const ReceiptUploadState(ReceiptUploadStatus.uploading));
    try {
      final path = await storage.uploadPaymentProof(
        userId: actor,
        bookingId: bookingId,
        file: file,
      );
      if (isClosed) return;
      if (currentUserId() != actor || path == null || path.isEmpty) {
        emit(const ReceiptUploadState(ReceiptUploadStatus.failed));
        return;
      }
      final result = await bookings.attachBookingReceipt(
        bookingId: bookingId,
        receiptPath: path,
      );
      if (isClosed) return;
      if (currentUserId() != actor || result.isLeft()) {
        emit(const ReceiptUploadState(ReceiptUploadStatus.failed));
        return;
      }
      emit(ReceiptUploadState(ReceiptUploadStatus.attached, path: path));
    } on Object catch (_) {
      if (!isClosed) emit(const ReceiptUploadState(ReceiptUploadStatus.failed));
    }
  }
}
