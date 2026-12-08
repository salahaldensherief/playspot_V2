import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../../art_core/app_strings.dart';
import '../../../../../art_core/theme/play_spot_theme.dart';
import '../../../../../art_core/widgets/text/app_text.dart';

class CanteenQtyStepper extends StatelessWidget {
  final int qty;
  final VoidCallback? onAdd;
  final VoidCallback onRemove;
  final Color? accentColor;

  const CanteenQtyStepper({
    super.key,
    required this.qty,
    required this.onAdd,
    required this.onRemove,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final effectiveAccent = accentColor ?? colors.accent;
    final canAdd = onAdd != null;
    if (qty == 0) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onAdd,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            padding: EdgeInsetsDirectional.symmetric(
              horizontal: 14.w,
              vertical: 8.h,
            ),
            decoration: BoxDecoration(
              color: effectiveAccent.withValues(alpha: canAdd ? 0.14 : 0.06),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: effectiveAccent.withValues(alpha: canAdd ? 0.55 : 0.2),
                width: 1.2,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.add_rounded,
                  size: 16.sp,
                  color: canAdd ? effectiveAccent : colors.inkMuted,
                ),
                SizedBox(width: 4.w),
                AppText(
                  text: AppStrings.addSuggestion.tr(),
                  fontSize: 12.sp,
                  fontWeight: FontWeight.bold,
                  color: canAdd ? effectiveAccent : colors.inkMuted,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: EdgeInsetsDirectional.symmetric(horizontal: 4.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: colors.surfaceSubtle,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: effectiveAccent.withValues(alpha: 0.45),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: onRemove,
              child: Container(
                width: 34.w,
                height: 34.w,
                decoration: BoxDecoration(
                  color: colors.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: colors.border),
                ),
                child: Center(
                  child: Icon(
                    Icons.remove_rounded,
                    size: 16,
                    color: colors.ink,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsetsDirectional.symmetric(horizontal: 10.w),
            child: AppText(
              text: '$qty',
              fontSize: 14.5.sp,
              fontWeight: FontWeight.bold,
              color: colors.ink,
            ),
          ),
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: onAdd,
              child: Container(
                width: 34.w,
                height: 34.w,
                decoration: BoxDecoration(
                  color: canAdd ? effectiveAccent : colors.inkMuted,
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: Icon(Icons.add_rounded, size: 16, color: Colors.white),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
