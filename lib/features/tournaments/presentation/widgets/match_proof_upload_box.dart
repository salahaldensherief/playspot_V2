import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../art_core/app_strings.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/badges/play_spot_status_pill.dart';
import '../../../../art_core/widgets/images/x_file_image.dart';
import '../../../../art_core/widgets/text/app_text.dart';
import 'dashed_rrect_painter.dart';

/// Displays either a picked match proof image preview or camera/gallery upload actions.
class MatchProofUploadBox extends StatelessWidget {
  final XFile? proofFile;
  final ValueChanged<ImageSource> onPickSource;
  final VoidCallback onClear;

  const MatchProofUploadBox({
    super.key,
    required this.proofFile,
    required this.onPickSource,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final file = proofFile;

    if (file != null) {
      return Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14.r),
            child: XFileImage(
              file: file,
              height: 180.h,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
          PositionedDirectional(
            top: 8.h,
            end: 8.w,
            child: CircleAvatar(
              backgroundColor: const Color(0xCC0F172A),
              child: IconButton(
                icon: Icon(
                  Icons.close,
                  color: colors.onDarkSurface,
                  size: 18.sp,
                ),
                onPressed: onClear,
              ),
            ),
          ),
        ],
      );
    }

    return CustomPaint(
      painter: DashedRRectPainter(
        color: colors.borderStrong,
        radius: 14.r,
      ),
      child: Container(
        padding: EdgeInsets.all(18.w),
        decoration: BoxDecoration(
          color: colors.surfaceSubtle,
          borderRadius: BorderRadius.circular(14.r),
        ),
        child: Column(
          children: [
            Icon(
              TablerIcons.camera_plus,
              color: colors.isDark ? colors.secondaryAccent : colors.accent,
              size: 28.sp,
            ),
            SizedBox(height: 8.h),
            AppText(
              text: AppStrings.uploadMatchProof.tr(),
              color: colors.ink,
              fontSize: 13.sp,
              fontWeight: FontWeight.w700,
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 3.h),
            AppText(
              text: AppStrings.uploadProofHint.tr(),
              color: colors.inkMuted,
              fontSize: 11.sp,
              fontWeight: FontWeight.w500,
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 8.h),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                InkWell(
                  onTap: () => onPickSource(ImageSource.camera),
                  borderRadius: BorderRadius.circular(999),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Center(
                      child: PlaySpotStatusPill(
                        label: AppStrings.camera.tr(),
                        foregroundColor: colors.isDark
                            ? colors.secondaryAccent
                            : colors.accent,
                        backgroundColor: colors.accentSoft,
                        icon: TablerIcons.camera,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 10.w),
                InkWell(
                  onTap: () => onPickSource(ImageSource.gallery),
                  borderRadius: BorderRadius.circular(999),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Center(
                      child: PlaySpotStatusPill(
                        label: AppStrings.gallery.tr(),
                        foregroundColor: colors.inkSecondary,
                        backgroundColor: colors.surfaceSubtle,
                        borderColor: colors.border,
                        icon: TablerIcons.photo,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
