import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../../art_core/app_strings.dart';
import '../../../../../art_core/theme/play_spot_theme.dart';
import '../../../../../art_core/widgets/text/app_text.dart';

class CanteenNoteField extends StatelessWidget {
  final ValueChanged<String> onChanged;

  const CanteenNoteField({super.key, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppText(
          text: AppStrings.orderNoteHint.tr(),
          fontSize: 12.sp,
          fontWeight: FontWeight.w600,
          color: colors.inkSecondary,
        ),
        SizedBox(height: 6.h),
        Container(
          decoration: BoxDecoration(
            color: colors.surfaceSubtle,
            borderRadius: BorderRadius.circular(13.r),
            border: Border.all(color: colors.border),
          ),
          child: TextField(
            onChanged: onChanged,
            maxLength: 1000,
            decoration: InputDecoration(
              counterText: '',
              prefixIcon: Icon(
                Icons.edit_note_rounded,
                color: colors.purple,
                size: 22.sp,
              ),
              hintText: AppStrings.orderNoteHint.tr(),
              hintStyle: TextStyle(
                color: colors.inkMuted,
                fontSize: 12.5.sp,
              ),
              border: InputBorder.none,
              contentPadding: EdgeInsetsDirectional.symmetric(
                horizontal: 14.w,
                vertical: 12.h,
              ),
            ),
            style: TextStyle(color: colors.ink, fontSize: 13.5.sp),
          ),
        ),
      ],
    );
  }
}
