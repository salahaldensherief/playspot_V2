import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/utils/app_logger.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/cards/play_spot_surface_card.dart';
import 'package:playspot/art_core/widgets/layout/safe_bottom_spacer.dart';
import 'package:playspot/art_core/widgets/notifications/game_hud_toast.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/features/auth/domain/repositories/auth_repository.dart';
import 'package:playspot/core/di.dart';
import 'package:playspot/core/services/contact_launcher_service.dart';
import 'package:playspot/features/profile/data/datasources/remote/support_remote_data_source.dart';

class BannedAccountScreen extends StatefulWidget {
  final String? reason;

  const BannedAccountScreen({super.key, this.reason});

  @override
  State<BannedAccountScreen> createState() => _BannedAccountScreenState();
}

class _BannedAccountScreenState extends State<BannedAccountScreen> {
  bool _isLoadingSupport = false;

  Future<void> _contactSupport() async {
    setState(() => _isLoadingSupport = true);
    String targetPhone = '';
    try {
      final settings = await sl<SupportRemoteDataSource>().getSupportSettings();
      targetPhone =
          settings['whatsapp_phone']?.toString().trim() ??
          settings['support_phone']?.toString().trim() ??
          '';
    } on Object catch (e) {
      AppLogger.debug('BannedAccountScreen support settings lookup failed: $e');
    }

    if (mounted) {
      setState(() => _isLoadingSupport = false);
    }

    if (targetPhone.isNotEmpty) {
      await ContactLauncherService.launchWhatsApp(
        phone: targetPhone,
        message: AppStrings.bannedSupportWhatsAppMessage.tr(),
      );
    } else if (mounted) {
      GameHudToast.show(
        context,
        AppStrings.somethingWentWrong.tr(),
        type: ToastType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    EasyLocalization.of(context);
    final colors = PlaySpotColors.of(context);
    final reasonText = widget.reason?.trim() ?? '';

    return Scaffold(
      backgroundColor: colors.canvas,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 32.h),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),
              Container(
                padding: EdgeInsets.all(24.w),
                decoration: BoxDecoration(
                  color: colors.dangerSoft,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: colors.danger.withValues(alpha: 0.35),
                    width: 2.0,
                  ),
                ),
                child: Icon(
                  Icons.block_rounded,
                  color: colors.danger,
                  size: 64.sp,
                ),
              ),
              SizedBox(height: 28.h),
              AppText(
                text: AppStrings.accountBannedTitle.tr(),
                fontSize: 22.sp,
                fontWeight: FontWeight.bold,
                color: colors.ink,
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 12.h),
              AppText(
                text: AppStrings.accountBannedMsg.tr(),
                fontSize: 14.sp,
                color: colors.inkSecondary,
                textAlign: TextAlign.center,
                height: 1.5,
              ),
              if (reasonText.isNotEmpty) ...[
                SizedBox(height: 24.h),
                PlaySpotSurfaceCard(
                  borderRadius: 18,
                  padding: EdgeInsets.all(16.w),
                  backgroundColor: colors.dangerSoft,
                  borderColor: colors.danger.withValues(alpha: 0.4),
                  elevated: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(
                        text: AppStrings.bannedReasonLabel.tr(),
                        fontSize: 13.5.sp,
                        fontWeight: FontWeight.w800,
                        color: colors.danger,
                      ),
                      SizedBox(height: 6.h),
                      AppText(
                        text: reasonText,
                        fontSize: 12.5.sp,
                        color: colors.ink,
                        height: 1.4,
                      ),
                    ],
                  ),
                ),
              ],
              const Spacer(),
              AppButton(
                content: ButtonContent(
                  label: AppStrings.supportContactUs.tr(),
                  icon: Icon(
                    Icons.support_agent_rounded,
                    color: colors.onAccent,
                  ),
                ),
                behavior: ButtonBehavior.tap(
                  isLoading: _isLoadingSupport,
                  onTap: _contactSupport,
                ),
                buttonConfig: ButtonConfig(
                  height: 50.h,
                  borderRadius: 999,
                  gradient: colors.primaryGradient,
                ),
              ),
              SizedBox(height: 12.h),
              AppButton(
                content: ButtonContent(label: AppStrings.logOut.tr()),
                behavior: ButtonBehavior.tap(
                  onTap: () async {
                    await sl<AuthRepository>().signOut();
                    if (context.mounted) {
                      context.goNamed(RouterKeys.signIn);
                    }
                  },
                ),
                buttonConfig: ButtonConfig(
                  height: 46.h,
                  backgroundColor: Colors.transparent,
                  borderColor: colors.borderStrong,
                  isOutlined: true,
                  borderRadius: 999,
                  textStyle: TextStyle(
                    color: colors.inkSecondary,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SafeBottomSpacer(),
            ],
          ),
        ),
      ),
    );
  }
}
