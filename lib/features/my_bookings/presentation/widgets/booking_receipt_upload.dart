import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/core/cache/preference_manager.dart';
import 'package:playspot/core/di.dart';
import 'package:playspot/core/services/supabase_storage_service.dart';
import 'package:playspot/core/utils/image_picker_utils.dart';
import 'package:playspot/features/booking/domain/repositories/booking_repository.dart';
import '../booking_receipt_upload_cubit.dart';

class BookingReceiptUpload extends StatelessWidget {
  final String bookingId;
  final ValueChanged<String> onAttached;
  const BookingReceiptUpload({
    super.key,
    required this.bookingId,
    required this.onAttached,
  });

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => BookingReceiptUploadCubit(
      storage: sl<StorageService>(),
      bookings: sl<BookingRepository>(),
      bookingId: bookingId,
      currentUserId: sl<PreferenceManager>().userId,
    ),
    child: BlocConsumer<BookingReceiptUploadCubit, ReceiptUploadState>(
      listener: (_, state) {
        if (state.status == ReceiptUploadStatus.attached &&
            state.path != null) {
          onAttached(state.path!);
        }
      },
      builder: (context, state) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (state.status == ReceiptUploadStatus.failed)
            AppText(text: AppStrings.receiptAttachmentRetryFailed.tr()),
          OutlinedButton.icon(
            onPressed:
                state.status == ReceiptUploadStatus.uploading ||
                    state.status == ReceiptUploadStatus.attached
                ? null
                : () async {
                    final cubit = context.read<BookingReceiptUploadCubit>();
                    final file = await ImagePickerUtils.pickAndCompressXFile(
                      ImageSource.gallery,
                    );
                    if (file != null && context.mounted) {
                      await cubit.upload(file);
                    }
                  },
            icon: state.status == ReceiptUploadStatus.uploading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.upload_file_outlined),
            label: AppText(text: AppStrings.uploadReceipt.tr()),
          ),
          AppText(text: AppStrings.receiptAttachmentPendingNotice.tr()),
        ],
      ),
    ),
  );
}
