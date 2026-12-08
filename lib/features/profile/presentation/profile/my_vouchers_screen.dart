import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/art_core/theme/play_spot_icons.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/animations/play_spot_entrance.dart';
import 'package:playspot/art_core/widgets/badges/play_spot_status_pill.dart';
import 'package:playspot/art_core/widgets/buttons/back_button_widget.dart';
import 'package:playspot/art_core/widgets/cards/play_spot_surface_card.dart';
import 'package:playspot/art_core/widgets/layout/app_loader.dart';
import 'package:playspot/art_core/widgets/layout/app_state_view.dart';
import 'package:playspot/art_core/widgets/layout/safe_bottom_spacer.dart';
import 'package:playspot/art_core/widgets/layout/ticket_tear_divider.dart';
import 'package:playspot/art_core/widgets/notifications/game_hud_toast.dart';
import 'package:playspot/art_core/widgets/svg_icon/play_spot_svg_icon.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/art_core/widgets/text/font_manager.dart';

import 'profile_cubit.dart';
import 'profile_reward_labels.dart';
import 'profile_state.dart';

class MyVouchersScreen extends StatelessWidget {
  const MyVouchersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    EasyLocalization.of(context);
    final colors = PlaySpotColors.of(context);
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: colors.canvas,
        appBar: AppBar(
          backgroundColor: colors.canvas,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          leading: BackButtonWidget(
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.goNamed(RouterKeys.home);
              }
            },
          ),
          title: AppText(
            text: AppStrings.myRewardsSnake.tr(),
            fontSize: 19.sp,
            fontWeight: FontWeight.w800,
            color: colors.ink,
          ),
          bottom: PreferredSize(
            preferredSize: Size.fromHeight(62.h),
            child: BlocSelector<ProfileCubit, ProfileState, int>(
              selector: (state) =>
                  state.myVouchers.where((v) => v['status'] == 'active').length,
              builder: (context, activeCount) {
                final fontFamily = FontsManager.getFontFamily(context);
                return Container(
                  margin: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 8.h),
                  padding: EdgeInsets.all(4.w),
                  decoration: BoxDecoration(
                    color: colors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: TabBar(
                    splashBorderRadius: BorderRadius.circular(999),
                    indicator: BoxDecoration(
                      color: colors.isDark ? colors.accent : colors.surface,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: colors.isDark ? const [] : colors.cardShadow,
                    ),
                    indicatorSize: TabBarIndicatorSize.tab,
                    dividerColor: Colors.transparent,
                    labelPadding: EdgeInsets.symmetric(horizontal: 4.w),
                    labelColor: colors.isDark ? colors.onAccent : colors.ink,
                    unselectedLabelColor: colors.inkSecondary,
                    labelStyle: TextStyle(
                      fontSize: 12.5.sp,
                      fontWeight: FontWeight.w700,
                      fontFamily: fontFamily,
                    ),
                    unselectedLabelStyle: TextStyle(
                      fontSize: 12.5.sp,
                      fontWeight: FontWeight.w600,
                      fontFamily: fontFamily,
                    ),
                    tabs: [
                      Tab(
                        height: 34.h,
                        text: '${AppStrings.available.tr()} ($activeCount)',
                      ),
                      Tab(height: 34.h, text: AppStrings.used.tr()),
                      Tab(height: 34.h, text: AppStrings.expired.tr()),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        body: BlocBuilder<ProfileCubit, ProfileState>(
          buildWhen: (previous, current) =>
              previous.myVouchers != current.myVouchers ||
              previous.status != current.status,
          builder: (context, state) {
            if (state.status == ProfileStatus.loading) {
              return const Center(child: AppLoader(size: 40));
            }

            final vouchers = state.myVouchers;

            return TabBarView(
              children: [
                _buildVoucherList(
                  context,
                  colors,
                  vouchers.where((v) => v['status'] == 'active').toList(),
                ),
                _buildVoucherList(
                  context,
                  colors,
                  vouchers.where((v) => v['status'] == 'used').toList(),
                ),
                _buildVoucherList(
                  context,
                  colors,
                  vouchers.where((v) => v['status'] == 'expired').toList(),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildVoucherList(
    BuildContext context,
    PlaySpotColors colors,
    List<Map<String, dynamic>> vouchers,
  ) {
    if (vouchers.isEmpty) {
      return AppStateView.empty(title: AppStrings.noVouchers);
    }

    return ListView.separated(
      padding: EdgeInsets.all(16.w),
      itemCount: vouchers.length + 1,
      separatorBuilder: (context, index) => SizedBox(height: 14.h),
      itemBuilder: (context, index) {
        if (index == vouchers.length) return const SafeBottomSpacer();

        final voucher = vouchers[index];
        final isExpired = voucher['status'] == 'expired';
        final isUsed = voucher['status'] == 'used';
        final isInactive = isExpired || isUsed;
        final isFreeHour = voucher['reward_type'] == 'free_hour';
        final String code = voucher['code']?.toString() ?? '';

        final String statusLabel = isUsed
            ? AppStrings.used.tr()
            : isExpired
            ? AppStrings.expired.tr()
            : AppStrings.available.tr();

        return PlaySpotEntrance(
          index: index,
          child: Opacity(
            opacity: isInactive ? 0.55 : 1.0,
            child: PlaySpotSurfaceCard(
              borderRadius: 18,
              padding: EdgeInsets.all(15.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top Row: Badge + Expiry
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      PlaySpotStatusPill(
                        label: statusLabel,
                        foregroundColor: isInactive
                            ? colors.inkMuted
                            : isFreeHour
                            ? colors.success
                            : (colors.isDark
                                  ? colors.secondaryAccent
                                  : colors.accent),
                        backgroundColor: isInactive
                            ? colors.surfaceSubtle
                            : isFreeHour
                            ? colors.successSoft
                            : colors.accentSoft,
                        fontSize: 11,
                      ),
                      if (!isInactive)
                        Flexible(
                          child: _buildExpiryCountdown(
                            colors,
                            voucher['expires_at'],
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: 10.h),

                  // Reward Title + Date
                  Row(
                    children: [
                      PlaySpotSvgIcon(PlaySpotIcons.voucherStub, size: 26.sp),
                      SizedBox(width: 10.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AppText(
                              text: _getRewardText(voucher),
                              fontSize: 15.5.sp,
                              fontWeight: FontWeight.w800,
                              color: colors.ink,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            SizedBox(height: 2.h),
                            AppText(
                              text: ProfileRewardLabels.date(
                                voucher,
                                context.locale.toString(),
                              ),
                              fontSize: 11.5.sp,
                              color: colors.inkSecondary,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  SizedBox(height: 8.h),
                  TicketTearDivider(horizontalBleed: 16.w),
                  SizedBox(height: 8.h),

                  // Bottom Row: Code + Dark Copy Pill (1:1 with Screen 10 of 51885)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: AppText(
                          text: code,
                          fontSize: 15.sp,
                          fontWeight: FontWeight.w900,
                          color: isFreeHour
                              ? colors.success
                              : (colors.isDark
                                    ? colors.secondaryAccent
                                    : colors.accent),
                          letterSpacing: 1.2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      SizedBox(width: 10.w),
                      InkWell(
                        onTap: () => _copyCode(context, code),
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 14.w,
                            vertical: 7.h,
                          ),
                          decoration: BoxDecoration(
                            color: colors.isDark ? colors.accent : colors.ink,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: AppText(
                            text: AppStrings.copyCode.tr(),
                            fontSize: 11.5.sp,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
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
      },
    );
  }

  void _copyCode(BuildContext context, String code) {
    if (code.isEmpty) return;
    Clipboard.setData(ClipboardData(text: code));
    GameHudToast.show(
      context,
      AppStrings.codeCopied.tr(),
      type: ToastType.success,
    );
  }

  String _getRewardText(Map<String, dynamic> voucher) {
    if (voucher['reward_type'] == 'free_hour') {
      return AppStrings.freeHourReward.tr();
    }
    return AppStrings.egpDiscount.tr(
      args: [voucher['reward_value']?.toString() ?? '0'],
    );
  }

  Widget _buildExpiryCountdown(PlaySpotColors colors, Object? expiresAt) {
    final expiry = DateTime.tryParse(expiresAt?.toString() ?? '');
    if (expiry == null) return const SizedBox.shrink();
    final daysLeft = (expiry.difference(DateTime.now()).inSeconds / 86400)
        .ceil()
        .clamp(0, 999999);
    final isUrgent = daysLeft < 5;

    return AppText(
      text: 'profile_rewards.days_left'.tr(
        namedArgs: {'count': daysLeft.toString()},
      ),
      fontSize: 11.sp,
      fontWeight: FontWeight.w600,
      color: isUrgent ? colors.danger : colors.inkMuted,
    );
  }
}
