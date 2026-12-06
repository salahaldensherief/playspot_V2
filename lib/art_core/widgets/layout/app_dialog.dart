import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../app_strings.dart';
import '../../theme/app_sizes.dart';
import '../../theme/play_spot_theme.dart';
import '../buttons/app_button.dart';
import '../buttons/res/button_behavior.dart';
import '../buttons/res/button_content.dart';
import '../buttons/res/button_style_config.dart';
import '../text/app_text.dart';

typedef AppConfirmDialog = AppDialog;

enum AppDialogType { success, error, confirm }

class AppDialog extends StatelessWidget {
  final AppDialogType type;
  final String title;
  final String description;
  final List<String>? titleArgs;
  final List<String>? descriptionArgs;
  final String? confirmText;
  final String? cancelText;
  final VoidCallback? onConfirm;
  final VoidCallback? onCancel;
  final IconData? icon;

  const AppDialog({
    super.key,
    required this.type,
    required this.title,
    required this.description,
    this.titleArgs,
    this.descriptionArgs,
    this.confirmText,
    this.cancelText,
    this.onConfirm,
    this.onCancel,
    this.icon,
  });

  static Future<void> show(
    BuildContext context, {
    required AppDialogType type,
    required String title,
    required String description,
    List<String>? titleArgs,
    List<String>? descriptionArgs,
    String? confirmText,
    String? cancelText,
    VoidCallback? onConfirm,
    VoidCallback? onCancel,
    IconData? icon,
    bool barrierDismissible = true,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: barrierDismissible,
      builder: (context) => AppDialog(
        type: type,
        title: title,
        description: description,
        titleArgs: titleArgs,
        descriptionArgs: descriptionArgs,
        confirmText: confirmText,
        cancelText: cancelText,
        onConfirm: onConfirm,
        onCancel: onCancel,
        icon: icon,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Dialog(
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20.r),
        side: BorderSide(color: colors.border),
      ),
      child: Padding(
        padding: EdgeInsets.all(20.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildIcon(colors),
            SizedBox(height: 14.h),
            AppText(
              text: title.tr(args: titleArgs),
              fontSize: 18.sp,
              fontWeight: FontWeight.w800,
              color: colors.ink,
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 6.h),
            AppText(
              text: description.tr(args: descriptionArgs),
              fontSize: 13.sp,
              color: colors.inkSecondary,
              textAlign: TextAlign.center,
              height: 1.45,
            ),
            SizedBox(height: 18.h),
            _buildActions(context, colors),
          ],
        ),
      ),
    );
  }

  Widget _buildIcon(PlaySpotColors colors) {
    final (IconData displayIcon, Color color, Color softColor) = switch (type) {
      AppDialogType.success => (
        icon ?? Icons.check_circle_rounded,
        colors.success,
        colors.successSoft,
      ),
      AppDialogType.error => (
        icon ?? Icons.error_outline_rounded,
        colors.danger,
        colors.dangerSoft,
      ),
      AppDialogType.confirm => (
        icon ?? Icons.warning_amber_rounded,
        colors.warning,
        colors.warningSoft,
      ),
    };

    return Container(
      width: 52.w,
      height: 52.w,
      decoration: BoxDecoration(
        color: softColor,
        shape: BoxShape.circle,
      ),
      child: Icon(displayIcon, color: color, size: 26.sp),
    );
  }

  Widget _buildActions(BuildContext context, PlaySpotColors colors) {
    if (type == AppDialogType.confirm) {
      return Row(
        children: [
          Expanded(
            child: AppButton(
              content: ButtonContent(
                label: (cancelText ?? AppStrings.cancel).tr(),
              ),
              behavior: ButtonBehavior.tap(
                onTap: () {
                  Navigator.pop(context);
                  onCancel?.call();
                },
              ),
              buttonConfig: ButtonConfig(
                height: 46.h,
                backgroundColor: colors.surfaceSubtle,
                borderColor: colors.border,
                borderRadius: 999,
                textStyle: TextStyle(
                  color: colors.ink,
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          SizedBox(width: AppSizes.w12),
          Expanded(
            child: AppButton(
              content: ButtonContent(
                label: (confirmText ?? AppStrings.next).tr(),
              ),
              behavior: ButtonBehavior.tap(
                onTap: () {
                  Navigator.pop(context);
                  onConfirm?.call();
                },
              ),
              buttonConfig: ButtonConfig(
                height: 46.h,
                backgroundColor: colors.danger,
                borderRadius: 999,
                textStyle: TextStyle(
                  color: colors.onAccent,
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      );
    }

    return AppButton(
      content: ButtonContent(label: (confirmText ?? AppStrings.continueText).tr()),
      behavior: ButtonBehavior.tap(
        onTap: () {
          Navigator.pop(context);
          onConfirm?.call();
        },
      ),
      buttonConfig: ButtonConfig(
        height: 46.h,
        borderRadius: 999,
        gradient: colors.primaryGradient,
        textStyle: TextStyle(
          color: colors.onAccent,
          fontSize: 13.sp,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
