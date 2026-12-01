import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';

class ProfileMenuSection extends StatelessWidget {
  const ProfileMenuSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildMenuGroup(context, AppStrings.profileActivitySection.tr(), [
          _buildMenuItem(
            context: context,
            icon: TablerIcons.trophy,
            title: AppStrings.tournaments.tr(),
            onTap: () => context.pushNamed(RouterKeys.tournaments),
            showBorder: true,
          ),
          _buildMenuItem(
            context: context,
            icon: TablerIcons.history,
            title: AppStrings.myTournamentHistory.tr(),
            onTap: () => context.pushNamed(RouterKeys.tournamentHistory),
            showBorder: true,
          ),
          _buildMenuItem(
            context: context,
            icon: TablerIcons.heart,
            title: AppStrings.favorite.tr(),
            onTap: () => context.pushNamed(RouterKeys.favorites),
            showBorder: false,
          ),
        ]),
        SizedBox(height: 20.h),
        _buildMenuGroup(context, AppStrings.profileRewardsSection.tr(), [
          _buildMenuItem(
            context: context,
            icon: TablerIcons.stars,
            title: AppStrings.redeemPoints.tr(),
            onTap: () => context.pushNamed(RouterKeys.redeemPoints),
            showBorder: true,
          ),
          _buildMenuItem(
            context: context,
            icon: TablerIcons.history,
            title: AppStrings.pointsHistory.tr(),
            onTap: () => context.pushNamed(RouterKeys.pointsHistory),
            showBorder: true,
          ),
          _buildMenuItem(
            context: context,
            icon: TablerIcons.ticket,
            title: AppStrings.myRewards.tr(),
            onTap: () => context.pushNamed(RouterKeys.myVouchers),
            showBorder: false,
          ),
        ]),
        SizedBox(height: 20.h),
        _buildMenuGroup(context, AppStrings.profileSupportSection.tr(), [
          _buildMenuItem(
            context: context,
            icon: TablerIcons.settings,
            title: AppStrings.settings.tr(),
            onTap: () => context.pushNamed(RouterKeys.notificationSettings),
            showBorder: true,
          ),
          _buildMenuItem(
            context: context,
            icon: TablerIcons.help,
            title: AppStrings.helpSupport.tr(),
            onTap: () => context.pushNamed(RouterKeys.helpSupport),
            showBorder: true,
          ),
          _buildMenuItem(
            context: context,
            icon: TablerIcons.file_text,
            title: AppStrings.termsOfService.tr(),
            onTap: () => context.pushNamed(RouterKeys.termsAndConditions),
            showBorder: false,
          ),
        ]),
      ],
    );
  }

  Widget _buildMenuGroup(
    BuildContext context,
    String title,
    List<Widget> items,
  ) {
    final colors = PlaySpotColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsetsDirectional.only(start: 4.w, bottom: 8.h),
          child: AppText(
            text: title,
            fontSize: 14.sp,
            fontWeight: FontWeight.bold,
            color: colors.inkSecondary,
          ),
        ),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(24.r),
            border: Border.all(color: colors.border),
            boxShadow: colors.cardShadow,
          ),
          child: Column(children: items),
        ),
      ],
    );
  }

  Widget _buildMenuItem({
    required BuildContext context,
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
    required bool showBorder,
  }) {
    final isRtl = context.locale.languageCode == 'ar';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 18.h),
          decoration: BoxDecoration(
            border: showBorder
                ? Border(
                    bottom: BorderSide(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  )
                : null,
          ),
          child: Row(
            children: [
              Icon(
                icon,
                color: Theme.of(context).colorScheme.primary,
                size: 22.sp,
              ),
              16.horizontalSpace,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      text: title,
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    if (subtitle != null) ...[
                      2.verticalSpace,
                      AppText(
                        text: subtitle,
                        fontSize: 12.sp,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                isRtl ? TablerIcons.chevron_left : TablerIcons.chevron_right,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                size: 18.sp,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

