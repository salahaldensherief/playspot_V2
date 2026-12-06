import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../art_core/app_strings.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/buttons/app_button.dart';
import '../../../../art_core/widgets/buttons/res/button_behavior.dart';
import '../../../../art_core/widgets/buttons/res/button_content.dart';
import '../../../../art_core/widgets/buttons/res/button_style_config.dart';
import '../../../../art_core/widgets/text/app_text.dart';
import '../active_session_cubit.dart';

class ActionCard extends StatelessWidget {
  final String label;
  final int mins;
  final double cost;
  final bool isLoading;

  const ActionCard({
    super.key,
    required this.label,
    required this.mins,
    required this.cost,
    required this.isLoading,
  });

  void _showConfirmationDialog(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    showDialog(
      context: context,
      builder: (dialogContext) => Dialog(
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
              Container(
                padding: EdgeInsets.all(14.w),
                decoration: BoxDecoration(
                  color: colors.accentSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.add_alarm_rounded,
                  color: colors.accent,
                  size: 32.sp,
                ),
              ),
              SizedBox(height: 16.h),
              AppText(
                text: AppStrings.confirmExtensionTitle.tr(),
                fontSize: 18.sp,
                fontWeight: FontWeight.w800,
                color: colors.ink,
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 10.h),
              AppText(
                text: AppStrings.confirmExtensionSubtitle.tr(
                  args: [label, cost.toInt().toString()],
                ),
                fontSize: 13.5.sp,
                color: colors.inkSecondary,
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 24.h),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      content: ButtonContent(label: AppStrings.cancel.tr()),
                      behavior: ButtonBehavior.tap(
                        onTap: () => Navigator.pop(dialogContext),
                      ),
                      buttonConfig: ButtonConfig(
                        height: 46.h,
                        backgroundColor: colors.surfaceSubtle,
                        borderRadius: 999,
                        textStyle: TextStyle(
                          color: colors.ink,
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: AppButton(
                      content: ButtonContent(label: AppStrings.next.tr()),
                      behavior: ButtonBehavior.tap(
                        onTap: () {
                          Navigator.pop(dialogContext);
                          context.read<ActiveSessionCubit>().requestExtension(
                            mins,
                          );
                        },
                      ),
                      buttonConfig: ButtonConfig.gradient(
                        gradient: colors.primaryGradient,
                        glowColor: colors.accent,
                        height: 46.h,
                        borderRadius: 999,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isLoading
              ? null
              : () {
                  HapticFeedback.mediumImpact();
                  _showConfirmationDialog(context);
                },
          borderRadius: BorderRadius.circular(18.r),
          child: Container(
            padding: EdgeInsets.symmetric(vertical: 14.h, horizontal: 8.w),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(18.r),
              border: Border.all(
                color: colors.border,
                width: 1,
              ),
              boxShadow: colors.cardShadow,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppText(
                  text: label,
                  fontWeight: FontWeight.bold,
                  fontSize: 14.sp,
                  color: colors.ink,
                ),
                SizedBox(height: 6.h),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                  decoration: BoxDecoration(
                    color: colors.accentSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: AppText(
                    text: "${cost.toInt()} ${AppStrings.egpSymbol.tr()}",
                    fontSize: 12.sp,
                    fontWeight: FontWeight.bold,
                    color: colors.accent,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
