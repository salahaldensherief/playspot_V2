import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/text/font_manager.dart';
import 'package:playspot/core/services/contact_launcher_service.dart';

class LoungeTechnicalIssueBanner extends StatelessWidget {
  final String? contactPhone;
  final VoidCallback? onRetry;
  final bool statusUnavailable;

  const LoungeTechnicalIssueBanner({
    super.key,
    this.contactPhone,
    this.onRetry,
    this.statusUnavailable = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final phone = contactPhone?.trim() ?? '';
    final hasPhone = phone.isNotEmpty;

    final message = statusUnavailable
        ? AppStrings.operatingStatusUnavailable.tr()
        : hasPhone
        ? AppStrings.loungeTechnicalIssueCallToBook.tr(
            namedArgs: {'phone': phone},
          )
        : AppStrings.loungeTechnicalIssue.tr();

    return Container(
      width: double.infinity,
      margin: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
      padding: EdgeInsets.all(15.w),
      decoration: BoxDecoration(
        color: colors.warningSoft,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: colors.warning.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.wifi_off_rounded,
                color: colors.warning,
                size: 22.sp,
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: AppText(
                  text: message,
                  style: TextStyle(
                    fontFamily: FontsManager.getFontFamily(context),
                    fontSize: 13.5.sp,
                    fontWeight: FontWeight.w600,
                    color: colors.warning,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
          if (statusUnavailable && hasPhone) ...[
            const SizedBox(height: 8),
            AppText(
              text: phone,
              color: colors.ink,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.center,
            ),
          ],
          if (hasPhone) ...[
            SizedBox(height: 12.h),
            AppButton(
              content: ButtonContent(
                label: AppStrings.callLounge.tr(),
                icon: const Icon(
                  Icons.phone_outlined,
                  size: 18,
                  color: Colors.white,
                ),
              ),
              behavior: ButtonBehavior.tap(
                onTap: () => ContactLauncherService.launchPhoneCall(phone),
              ),
              buttonConfig: ButtonConfig(
                height: 44.h,
                backgroundColor: colors.warning,
                borderRadius: 999,
                textStyle: TextStyle(
                  fontSize: 13.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ],
          if (onRetry != null) ...[
            SizedBox(height: 8.h),
            AppButton(
              content: ButtonContent(label: AppStrings.retry.tr()),
              behavior: ButtonBehavior.tap(onTap: onRetry),
              buttonConfig: ButtonConfig(
                height: 48,
                isOutlined: true,
                backgroundColor: Colors.transparent,
                borderColor: colors.warning,
                borderRadius: 999,
                textStyle: TextStyle(color: colors.warning, fontSize: 12.sp),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
