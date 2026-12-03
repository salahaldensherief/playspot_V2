import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:image_picker/image_picker.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/images/x_file_image.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';

/// Shared gallery/camera receipt selector & preview card for manual transfer sheets.
class PaymentReceiptPickerCard extends StatelessWidget {
  final XFile? receiptFile;
  final ValueChanged<ImageSource> onPickSource;
  final VoidCallback onClear;

  const PaymentReceiptPickerCard({
    super.key,
    required this.receiptFile,
    required this.onPickSource,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final selectedFile = receiptFile;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText(
          text: AppStrings.uploadReceipt.tr(),
          fontSize: 14.sp,
          fontWeight: FontWeight.bold,
          color: colors.ink,
        ),
        SizedBox(height: 8.h),
        if (selectedFile != null)
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14.r),
                child: XFileImage(
                  file: selectedFile,
                  height: 150.h,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
              PositionedDirectional(
                top: 8,
                end: 8,
                child: CircleAvatar(
                  backgroundColor: Colors.black.withValues(alpha: 0.7),
                  radius: 16,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    icon: const Icon(
                      Icons.close,
                      color: Colors.white,
                      size: 18,
                    ),
                    onPressed: onClear,
                  ),
                ),
              ),
            ],
          )
        else
          Row(
            children: [
              Expanded(
                child: _buildPickerTile(
                  colors: colors,
                  icon: TablerIcons.photo,
                  iconColor: colors.accent,
                  label: AppStrings.selectReceiptImage.tr(),
                  onTap: () => onPickSource(ImageSource.gallery),
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: _buildPickerTile(
                  colors: colors,
                  icon: TablerIcons.camera,
                  iconColor: colors.purple,
                  label: AppStrings.camera.tr(),
                  onTap: () => onPickSource(ImageSource.camera),
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildPickerTile({
    required PlaySpotColors colors,
    required IconData icon,
    required Color iconColor,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14.r),
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 20.h),
        decoration: BoxDecoration(
          color: colors.surfaceSunken,
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          children: [
            Icon(icon, color: iconColor, size: 24.sp),
            SizedBox(height: 6.h),
            AppText(
              text: label,
              fontSize: 11.sp,
              color: colors.inkSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
