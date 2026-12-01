import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:playspot/art_core/widgets/cards/play_spot_surface_card.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../art_core/app_strings.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/buttons/app_button.dart';
import '../../../../art_core/widgets/buttons/res/button_behavior.dart';
import '../../../../art_core/widgets/buttons/res/button_content.dart';
import '../../../../art_core/widgets/buttons/res/button_style_config.dart';
import '../../../../art_core/widgets/logo/logo_widget.dart';
import '../../domain/entities/app_status_entity.dart';

class ForceUpdateScreen extends StatelessWidget {
  final AppStatusEntity? statusEntity;
  final String currentVersion;

  const ForceUpdateScreen({
    super.key,
    this.statusEntity,
    this.currentVersion = '1.0.0',
  });

  Future<void> _openStore() async {
    String? url;
    if (!kIsWeb && Platform.isAndroid) {
      url =
          statusEntity?.storeUrlAndroid ??
          'https://play.google.com/store/apps/details?id=com.playspot.app';
    } else if (!kIsWeb && Platform.isIOS) {
      url =
          statusEntity?.storeUrlIos ??
          'https://apps.apple.com/app/playspot/id123456789';
    } else {
      url = statusEntity?.storeUrlAndroid;
    }

    if (url != null && url.isNotEmpty) {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = AppStrings.updateRequiredTitle.tr();
    final localizedMessage = statusEntity?.updateMessageFor(
      context.locale.languageCode,
    );
    final message = localizedMessage != null && localizedMessage.isNotEmpty
        ? localizedMessage
        : AppStrings.updateRequiredDesc.tr();

    final minVersion = statusEntity?.minSupportedVersion ?? '1.0.0';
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
                    color: colors.accentSoft,
                    border: Border.all(
                      color: colors.accent.withValues(alpha: 0.45),
                      width: 2.w,
                    ),
                  ),
                  child: Center(
                    child: Icon(
                      TablerIcons.rocket,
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
                    fontWeight: FontWeight.bold,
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
                24.verticalSpace,
                PlaySpotSurfaceCard(
                  borderRadius: 16,
                  padding: EdgeInsets.symmetric(
                    horizontal: 20.w,
                    vertical: 12.h,
                  ),
                  borderColor: colors.accent.withValues(alpha: 0.3),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppText(
                          text: 'v$currentVersion',
                          style: TextStyle(
                            color: colors.inkMuted,
                            fontSize: 13.sp,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                        12.horizontalSpace,
                        Icon(
                          TablerIcons.arrow_right,
                          color: colors.accent,
                          size: 18.r,
                        ),
                        12.horizontalSpace,
                        AppText(
                          text: 'v$minVersion+',
                          style: TextStyle(
                            color: colors.accent,
                            fontSize: 14.sp,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                AppButton(
                  content: ButtonContent(
                    label: AppStrings.updateNow.tr(),
                    icon: Icon(
                      TablerIcons.download,
                      color: colors.onAccent,
                      size: 18.sp,
                    ),
                  ),
                  behavior: ButtonBehavior.tap(onTap: _openStore),
                  buttonConfig: ButtonConfig.gradient(
                    gradient: colors.primaryGradient,
                    glowColor: colors.accent,
                    width: double.infinity,
                    height: 52.h,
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
