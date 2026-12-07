import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/presentation/locale_cubit.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/back_button_widget.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/utils/extensions/spacing_extensions.dart';
import 'package:playspot/art_core/widgets/cards/play_spot_surface_card.dart';
import 'package:playspot/art_core/widgets/notifications/game_hud_toast.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import '../profile/widgets/theme_mode_selector.dart';
import 'notification_settings_cubit.dart';
import 'notification_settings_state.dart';

class NotificationSettingsScreen extends StatelessWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Scaffold(
      backgroundColor: colors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            _buildAppBar(context),
            Expanded(
              child:
                  BlocBuilder<
                    NotificationSettingsCubit,
                    NotificationSettingsState
                  >(
                    buildWhen: (previous, current) =>
                        previous.pushNotificationsEnabled !=
                            current.pushNotificationsEnabled ||
                        previous.bookingUpdates != current.bookingUpdates ||
                        previous.offersPromotions != current.offersPromotions ||
                        previous.systemStatus != current.systemStatus ||
                        previous.tournamentsAndEvents !=
                            current.tournamentsAndEvents ||
                        previous.isOsPermissionDenied !=
                            current.isOsPermissionDenied ||
                        previous.status != current.status,
                    builder: (context, state) {
                      return ListView(
                        padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 24.h),
                        children: [
                          const ThemeModeSelector(),
                          16.verticalSpace,
                          _buildSettingsGroup(
                            context: context,
                            title: AppStrings.general.tr(),
                            children: [
                              _buildActionTile(
                                context: context,
                                icon: TablerIcons.world,
                                title: AppStrings.language.tr(),
                                subtitle: context.locale.languageCode == 'ar'
                                    ? 'العربية'
                                    : 'English',
                                onTap: () => _showLanguagePicker(context),
                              ),
                              _buildActionTile(
                                context: context,
                                icon: TablerIcons.credit_card,
                                title: AppStrings.paymentMethods.tr(),
                                showBorder: true,
                                onTap: () => _showComingSoon(context),
                              ),
                            ],
                          ),
                          16.verticalSpace,
                          if (state.isOsPermissionDenied)
                            _buildSettingsGroup(
                              context: context,
                              title: AppStrings.notifications.tr(),
                              children: [
                                _buildOsPermissionBlockedRow(context),
                              ],
                            )
                          else ...[
                            _buildSettingsGroup(
                              context: context,
                              title: AppStrings.notifications.tr(),
                              children: [
                                _buildSettingTile(
                                  context: context,
                                  icon: TablerIcons.bell,
                                  title: AppStrings.pushNotifications.tr(),
                                  subtitle:
                                      AppStrings.pushNotificationsDesc.tr(),
                                  value: state.pushNotificationsEnabled,
                                  onChanged: (val) => context
                                      .read<NotificationSettingsCubit>()
                                      .togglePreference('push', val),
                                ),
                              ],
                            ),
                            AnimatedOpacity(
                              duration: const Duration(milliseconds: 400),
                              opacity:
                                  state.pushNotificationsEnabled ? 1.0 : 0.0,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 400),
                                height:
                                    state.pushNotificationsEnabled ? null : 0,
                                curve: Curves.easeInOut,
                                child: SingleChildScrollView(
                                  physics: const NeverScrollableScrollPhysics(),
                                  child: Column(
                                    children: [
                                      24.verticalSpace,
                                      _buildSettingsGroup(
                                        context: context,
                                        title: AppStrings.categories.tr(),
                                        children: [
                                          _buildSettingTile(
                                            context: context,
                                            icon: TablerIcons.calendar_check,
                                            title: AppStrings.bookingUpdates
                                                .tr(),
                                            subtitle: AppStrings
                                                .bookingUpdatesDesc
                                                .tr(),
                                            value: state.bookingUpdates,
                                            onChanged: (val) => context
                                                .read<
                                                  NotificationSettingsCubit
                                                >()
                                                .togglePreference(
                                                  'booking',
                                                  val,
                                                ),
                                            isEnabled:
                                                state.pushNotificationsEnabled,
                                          ),
                                          _buildSettingTile(
                                            context: context,
                                            icon: TablerIcons.discount_2,
                                            title: AppStrings.offersPromotions
                                                .tr(),
                                            subtitle: AppStrings
                                                .offersPromotionsDesc
                                                .tr(),
                                            value: state.offersPromotions,
                                            onChanged: (val) => context
                                                .read<
                                                  NotificationSettingsCubit
                                                >()
                                                .togglePreference(
                                                  'offers',
                                                  val,
                                                ),
                                            showBorder: true,
                                            isEnabled:
                                                state.pushNotificationsEnabled,
                                          ),
                                          _buildSettingTile(
                                            context: context,
                                            icon: TablerIcons.trophy,
                                            title: AppStrings
                                                .tournamentsAndEvents
                                                .tr(),
                                            subtitle: AppStrings
                                                .tournamentsAndEventsDesc
                                                .tr(),
                                            value: state.tournamentsAndEvents,
                                            onChanged: (val) => context
                                                .read<
                                                  NotificationSettingsCubit
                                                >()
                                                .togglePreference(
                                                  'tournaments',
                                                  val,
                                                ),
                                            showBorder: true,
                                            isEnabled:
                                                state.pushNotificationsEnabled,
                                          ),
                                          _buildSettingTile(
                                            context: context,
                                            icon: TablerIcons.info_circle,
                                            title: AppStrings
                                                .systemNotifications
                                                .tr(),
                                            subtitle: AppStrings
                                                .systemNotificationsDesc
                                                .tr(),
                                            value: state.systemStatus,
                                            onChanged: (val) => context
                                                .read<
                                                  NotificationSettingsCubit
                                                >()
                                                .togglePreference(
                                                  'system',
                                                  val,
                                                ),
                                            showBorder: true,
                                            isEnabled:
                                                state.pushNotificationsEnabled,
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(12.w, 8.h, 16.w, 8.h),
      child: Row(
        children: [
          const BackButtonWidget(),
          12.horizontalSpace,
          AppText(
            text: AppStrings.settings.tr(),
            fontSize: 18.sp,
            fontWeight: FontWeight.bold,
            color: colors.ink,
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsGroup({
    required BuildContext context,
    required String title,
    required List<Widget> children,
  }) {
    final colors = PlaySpotColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: 8.horizontalPadding + 10.verticalPadding,
          child: AppText(
            text: title.toUpperCase(),
            fontSize: 12.sp,
            fontWeight: FontWeight.w700,
            color: colors.inkSecondary,
            letterSpacing: 1.0,
          ),
        ),
        PlaySpotSurfaceCard(
          borderRadius: 18,
          padding: EdgeInsets.zero,
          child: Column(children: children),
        ),
      ],
    );
  }

  Widget _buildActionTile({
    required BuildContext context,
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
    bool showBorder = false,
  }) {
    final colors = PlaySpotColors.of(context);
    final isRtl = context.locale.languageCode == 'ar';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          decoration: BoxDecoration(
            border: showBorder
                ? Border(top: BorderSide(color: colors.border))
                : null,
          ),
          padding: EdgeInsets.symmetric(horizontal: 15.w, vertical: 13.h),
          child: Row(
            children: [
              Container(
                width: 34.w,
                height: 34.w,
                decoration: BoxDecoration(
                  color: colors.accentSoft,
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Icon(icon, color: colors.accent, size: 18.sp),
              ),
              12.horizontalSpace,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      text: title,
                      fontSize: 14.5.sp,
                      fontWeight: FontWeight.w600,
                      color: colors.ink,
                    ),
                    if (subtitle != null) ...[
                      2.verticalSpace,
                      AppText(
                        text: subtitle,
                        fontSize: 12.sp,
                        color: colors.inkSecondary,
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                isRtl ? TablerIcons.chevron_left : TablerIcons.chevron_right,
                color: colors.inkMuted,
                size: 18.sp,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOsPermissionBlockedRow(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 15.w, vertical: 16.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36.w,
                height: 36.w,
                decoration: BoxDecoration(
                  color: colors.danger.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Icon(
                  TablerIcons.bell_off,
                  color: colors.danger,
                  size: 20.sp,
                ),
              ),
              12.horizontalSpace,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      text: AppStrings.notificationsBlockedTitle.tr(),
                      fontSize: 14.5.sp,
                      fontWeight: FontWeight.w700,
                      color: colors.ink,
                    ),
                    4.verticalSpace,
                    AppText(
                      text: AppStrings.notificationsBlockedDesc.tr(),
                      fontSize: 12.sp,
                      color: colors.inkSecondary,
                    ),
                  ],
                ),
              ),
            ],
          ),
          14.verticalSpace,
          AppButton(
            key: const Key('open_notification_settings_button'),
            buttonConfig: ButtonConfig(
              backgroundColor: colors.accent,
              height: 48,
              borderRadius: 12.r,
            ),
            behavior: TapBehavior(
              isEnabled: true,
              onTap: () => context
                  .read<NotificationSettingsCubit>()
                  .openSystemNotificationSettings(),
            ),
            content: ButtonContent(
              label: AppStrings.openSystemSettings.tr(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingTile({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    bool showBorder = false,
    bool isEnabled = true,
  }) {
    final colors = PlaySpotColors.of(context);
    return IgnorePointer(
      ignoring: !isEnabled,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 300),
        opacity: isEnabled ? 1.0 : 0.4,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          decoration: BoxDecoration(
            border: showBorder
                ? Border(top: BorderSide(color: colors.border))
                : null,
          ),
          padding: EdgeInsets.symmetric(horizontal: 15.w, vertical: 12.h),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      text: title,
                      fontSize: 14.5.sp,
                      fontWeight: FontWeight.w600,
                      color: colors.ink,
                    ),
                    2.verticalSpace,
                    AppText(
                      text: subtitle,
                      fontSize: 12.sp,
                      color: colors.inkSecondary,
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8.w),
              Switch.adaptive(
                value: isEnabled ? value : false,
                onChanged: isEnabled ? onChanged : null,
                activeThumbColor: Colors.white,
                activeTrackColor: colors.accent,
                inactiveThumbColor: colors.inkMuted,
                inactiveTrackColor: colors.surfaceSubtle,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showLanguagePicker(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
      ),
      builder: (bottomSheetContext) => Container(
        padding: EdgeInsets.all(24.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppText(
              text: AppStrings.language.tr(),
              fontSize: 20.sp,
              fontWeight: FontWeight.bold,
              color: colors.ink,
            ),
            SizedBox(height: 24.h),
            _buildLanguageOption(
              context,
              title: AppStrings.languageEnglish.tr(),
              isSelected: context.locale.languageCode == 'en',
              onTap: () {
                context.read<LocaleCubit>().setLocale(context, 'en');
                Navigator.pop(bottomSheetContext);
              },
            ),
            SizedBox(height: 12.h),
            _buildLanguageOption(
              context,
              title: AppStrings.languageArabic.tr(),
              isSelected: context.locale.languageCode == 'ar',
              onTap: () {
                context.read<LocaleCubit>().setLocale(context, 'ar');
                Navigator.pop(bottomSheetContext);
              },
            ),
            SizedBox(height: 32.h),
          ],
        ),
      ),
    );
  }

  Widget _buildLanguageOption(
    BuildContext context, {
    required String title,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final colors = PlaySpotColors.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
        decoration: BoxDecoration(
          color: isSelected ? colors.accentSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(
            color: isSelected ? colors.accent : colors.border,
          ),
        ),
        child: Row(
          children: [
            AppText(
              text: title,
              fontSize: 16.sp,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: isSelected ? colors.accent : colors.ink,
            ),
            const Spacer(),
            if (isSelected)
              Icon(Icons.check_circle, color: colors.accent, size: 20.sp),
          ],
        ),
      ),
    );
  }

  void _showComingSoon(BuildContext context) {
    GameHudToast.show(
      context,
      AppStrings.comingSoon.tr(),
      type: ToastType.info,
    );
  }
}
