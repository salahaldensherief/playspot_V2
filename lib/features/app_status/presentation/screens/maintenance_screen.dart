import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../art_core/app_strings.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/utils/app_logger.dart';
import '../../../../art_core/widgets/text/font_manager.dart';
import '../../../../art_core/widgets/buttons/app_button.dart';
import '../../../../art_core/widgets/buttons/res/button_behavior.dart';
import '../../../../art_core/widgets/buttons/res/button_content.dart';
import '../../../../art_core/widgets/buttons/res/button_style_config.dart';
import '../../../../art_core/widgets/cards/play_spot_surface_card.dart';
import '../../../../art_core/widgets/logo/logo_widget.dart';
import '../../domain/entities/app_status_entity.dart';

class MaintenanceScreen extends StatelessWidget {
  final AppStatusEntity? statusEntity;

  const MaintenanceScreen({super.key, this.statusEntity});

  Future<void> _contactSupport(BuildContext context) async {
    final supportNumber = statusEntity?.contactSupportNumber ?? '201000000000';
    final cleanNumber = supportNumber.replaceAll(RegExp(r'[^\d+]'), '');
    final whatsappUri = Uri.parse(
      "https://wa.me/$cleanNumber?text=${Uri.encodeComponent('مرحباً فريق بلاي سبوت، أستفسر عن موعد انتهاء الصيانة.')}",
    );

    try {
      if (await canLaunchUrl(whatsappUri)) {
        await launchUrl(whatsappUri, mode: LaunchMode.externalApplication);
      } else {
        final telUri = Uri.parse("tel:$cleanNumber");
        if (await canLaunchUrl(telUri)) {
          await launchUrl(telUri);
        }
      }
    } on Object catch (e) {
      AppLogger.debug('MaintenanceScreen support launch failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final entity = statusEntity;
    final rawTitle = entity?.maintenanceTitle;
    final title = (rawTitle != null && rawTitle.isNotEmpty)
        ? rawTitle
        : AppStrings.maintenanceModeTitle.tr();

    final localizedMessage = entity?.maintenanceMessageFor(
      context.locale.languageCode,
    );
    final message = (localizedMessage != null && localizedMessage.isNotEmpty)
        ? localizedMessage
        : AppStrings.maintenanceModeDesc.tr();

    final expectedTime = entity?.expectedEndTime;

    final colors = PlaySpotColors.of(context);
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: colors.canvas,
        body: SafeArea(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 20.h),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Spacer(),
                LogoWidget(
                  animate: false,
                  iconColor: colors.accent,
                  fontSize: 32.sp,
                  width: 32.w,
                  height: 32.h,
                ),
                32.verticalSpace,
                Container(
                  width: 110.r,
                  height: 110.r,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colors.surface,
                    border: Border.all(
                      color: colors.accent.withValues(alpha: 0.6),
                      width: 2.w,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: colors.accent.withValues(alpha: 0.25),
                        blurRadius: 20.r,
                        spreadRadius: 2.r,
                      ),
                    ],
                  ),
                  child: Center(
                    child: Icon(
                      TablerIcons.tools,
                      color: colors.accent,
                      size: 52.r,
                    ),
                  ),
                ),
                28.verticalSpace,
                AppText(
                  text: title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.ink,
                    fontSize: 22.sp,
                    fontWeight: FontWeight.w800,
                    fontFamily: FontsManager.getFontFamily(context),
                  ),
                ),
                12.verticalSpace,
                AppText(
                  text: message,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.inkSecondary,
                    fontSize: 14.sp,
                    height: 1.5,
                  ),
                ),
                if (expectedTime != null) ...[
                  24.verticalSpace,
                  PlaySpotSurfaceCard(
                    borderRadius: 18,
                    padding: EdgeInsets.symmetric(
                      horizontal: 15.w,
                      vertical: 12.h,
                    ),
                    borderColor: colors.accent.withValues(alpha: 0.3),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          TablerIcons.clock,
                          color: colors.accent,
                          size: 20.r,
                        ),
                        10.horizontalSpace,
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: AppText(
                              text: AppStrings.expectedReturnTime.tr(
                                args: [
                                  DateFormat(
                                    'yyyy-MM-dd hh:mm a',
                                    context.locale.languageCode,
                                  ).format(expectedTime.toLocal()),
                                ],
                              ),
                              style: TextStyle(
                                color: colors.accent,
                                fontSize: 13.sp,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const Spacer(),
                AppButton(
                  content: ButtonContent(
                    label: AppStrings.contactSupport.tr(),
                    icon: Icon(
                      TablerIcons.brand_whatsapp,
                      color: colors.onAccent,
                      size: 20.r,
                    ),
                  ),
                  behavior: TapBehavior(
                    isEnabled: true,
                    onTap: () => _contactSupport(context),
                  ),
                  buttonConfig: ButtonConfig.gradient(
                    gradient: colors.primaryGradient,
                    glowColor: colors.accent,
                    borderRadius: 999,
                    width: double.infinity,
                    height: 50.h,
                  ),
                ),
                16.verticalSpace,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
