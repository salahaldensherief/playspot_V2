import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:playspot/art_core/widgets/cards/play_spot_surface_card.dart';
import 'package:playspot/art_core/widgets/images/app_images.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../art_core/app_strings.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/buttons/app_button.dart';
import '../../../../art_core/widgets/buttons/res/button_behavior.dart';
import '../../../../art_core/widgets/buttons/res/button_content.dart';
import '../../../../art_core/widgets/buttons/res/button_style_config.dart';
import '../../../../art_core/widgets/text/app_text.dart';

class AnnouncementDialog extends StatelessWidget {
  final String title;
  final String body;
  final String? imageUrl;
  final String? actionUrl;

  const AnnouncementDialog({
    super.key,
    required this.title,
    required this.body,
    this.imageUrl,
    this.actionUrl,
  });

  static Future<void> show(
    BuildContext context, {
    required String title,
    required String body,
    String? imageUrl,
    String? actionUrl,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (context) => AnnouncementDialog(
        title: title,
        body: body,
        imageUrl: imageUrl,
        actionUrl: actionUrl,
      ),
    );
  }

  Future<void> _handleAction() async {
    final target = actionUrl;
    if (target != null && target.isNotEmpty) {
      final uri = Uri.parse(target);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final img = imageUrl;
    final hasAction = actionUrl != null && actionUrl!.isNotEmpty;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: 20.w),
      child: PlaySpotSurfaceCard(
        borderRadius: 24,
        padding: EdgeInsets.zero,
        borderColor: colors.accent.withValues(alpha: 0.35),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (img != null && img.isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.vertical(top: Radius.circular(23.r)),
                child: AppImage(
                  borderRadius: 0,
                  urlImg: img,
                  height: 180.h,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorWidget: const SizedBox.shrink(),
                ),
              ),
              16.verticalSpace,
            ] else ...[
              20.verticalSpace,
              Center(
                child: Container(
                  padding: EdgeInsets.all(14.r),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colors.accentSoft,
                  ),
                  child: Icon(
                    TablerIcons.speakerphone,
                    color: colors.accent,
                    size: 32.r,
                  ),
                ),
              ),
              12.verticalSpace,
            ],
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 20.w),
              child: Column(
                children: [
                  AppText(
                    text: title,
                    textAlign: TextAlign.center,
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                    color: colors.ink,
                  ),
                  10.verticalSpace,
                  AppText(
                    text: body,
                    textAlign: TextAlign.center,
                    fontSize: 13.sp,
                    color: colors.inkSecondary,
                  ),
                  20.verticalSpace,
                  Row(
                    children: [
                      Expanded(
                        child: AppButton(
                          buttonConfig: ButtonConfig(
                            backgroundColor: Colors.transparent,
                            borderColor: colors.borderStrong,
                            isOutlined: true,
                            height: 44.h,
                            borderRadius: 12.r,
                            textStyle: TextStyle(
                              color: colors.inkSecondary,
                              fontWeight: FontWeight.w600,
                              fontSize: 13.sp,
                            ),
                          ),
                          content: ButtonContent(label: AppStrings.close.tr()),
                          behavior: TapBehavior(
                            onTap: () => Navigator.of(context).pop(),
                          ),
                        ),
                      ),
                      if (hasAction) ...[
                        12.horizontalSpace,
                        Expanded(
                          child: AppButton(
                            content: ButtonContent(label: AppStrings.next.tr()),
                            behavior: TapBehavior(
                              isEnabled: true,
                              onTap: () {
                                Navigator.of(context).pop();
                                _handleAction();
                              },
                            ),
                            buttonConfig: ButtonConfig(
                              gradient: colors.primaryGradient,
                              borderRadius: 12.r,
                              height: 44.h,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  20.verticalSpace,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
