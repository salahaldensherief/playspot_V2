import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_picker/image_picker.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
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
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);

    return BlocProvider(
      create: (_) => BookingReceiptUploadCubit(
        storage: sl<StorageService>(),
        bookings: sl<BookingRepository>(),
        bookingId: bookingId,
        currentUserId: sl<PreferenceManager>().userId,
      ),
      child: BlocConsumer<BookingReceiptUploadCubit, ReceiptUploadState>(
        listenWhen: (previous, current) =>
            previous.status != current.status || previous.path != current.path,
        listener: (_, state) {
          final attachedPath = state.path;
          if (state.status == ReceiptUploadStatus.attached &&
              attachedPath != null) {
            onAttached(attachedPath);
          }
        },
        buildWhen: (previous, current) => previous.status != current.status,
        builder: (context, state) {
          final isBusy =
              state.status == ReceiptUploadStatus.uploading ||
              state.status == ReceiptUploadStatus.attached;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (state.status == ReceiptUploadStatus.failed) ...[
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 12.w,
                    vertical: 8.h,
                  ),
                  margin: EdgeInsets.only(bottom: 10.h),
                  decoration: BoxDecoration(
                    color: colors.dangerSoft,
                    borderRadius: BorderRadius.circular(10.r),
                    border: Border.all(
                      color: colors.danger.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        size: 16.sp,
                        color: colors.danger,
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: AppText(
                          text: AppStrings.receiptAttachmentRetryFailed.tr(),
                          fontSize: 12.sp,
                          color: colors.danger,
                          maxLines: 3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              AppButton(
                content: ButtonContent(
                  label: AppStrings.uploadReceipt.tr(),
                  icon: Icon(
                    Icons.cloud_upload_outlined,
                    size: 18.sp,
                    color: colors.onAccent,
                  ),
                ),
                buttonConfig: ButtonConfig(
                  height: 46.h,
                  borderRadius: 14.r,
                  gradient: colors.primaryGradient,
                  textStyle: TextStyle(
                    color: colors.onAccent,
                    fontSize: 13.5.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                behavior: ButtonBehavior.tap(
                  isEnabled: !isBusy,
                  isLoading: state.status == ReceiptUploadStatus.uploading,
                  onTap: () async {
                    final cubit = context.read<BookingReceiptUploadCubit>();
                    final file = await ImagePickerUtils.pickAndCompressXFile(
                      ImageSource.gallery,
                    );
                    if (file != null && context.mounted) {
                      await cubit.upload(file);
                    }
                  },
                ),
              ),
              SizedBox(height: 8.h),
              AppText(
                text: AppStrings.receiptAttachmentPendingNotice.tr(),
                fontSize: 11.5.sp,
                color: colors.inkMuted,
                height: 1.4,
                textAlign: TextAlign.center,
                maxLines: 4,
              ),
            ],
          );
        },
      ),
    );
  }
}
