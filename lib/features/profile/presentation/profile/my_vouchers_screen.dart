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
import 'package:playspot/art_core/widgets/badges/play_spot_status_pill.dart';
import 'package:playspot/art_core/widgets/buttons/back_button_widget.dart';
import 'package:playspot/art_core/widgets/cards/play_spot_surface_card.dart';
import 'package:playspot/art_core/widgets/layout/app_loader.dart';
import 'package:playspot/art_core/widgets/layout/app_state_view.dart';
import 'package:playspot/art_core/widgets/layout/safe_bottom_spacer.dart';
import 'package:playspot/art_core/widgets/notifications/game_hud_toast.dart';
import 'package:playspot/art_core/widgets/svg_icon/play_spot_svg_icon.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';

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
          backgroundColor: Colors.transparent,
          elevation: 0,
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
            fontSize: 20.sp,
            fontWeight: FontWeight.bold,
            color: colors.ink,
          ),
          bottom: TabBar(
            indicatorColor: colors.accent,
            labelColor: colors.accent,
            unselectedLabelColor: colors.inkSecondary,
            labelStyle: const TextStyle(
              fontWeight: FontWeight.bold,
              fontFamily: 'Tajawal',
            ),
            unselectedLabelStyle: const TextStyle(
              fontWeight: FontWeight.w500,
              fontFamily: 'Tajawal',
            ),
            tabs: [
              Tab(text: AppStrings.available.tr()),
              Tab(text: AppStrings.used.tr()),
              Tab(text: AppStrings.expired.tr()),
            ],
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
      padding: EdgeInsets.all(20.w),
      itemCount: vouchers.length + 1,
      separatorBuilder: (context, index) => SizedBox(height: 16.h),
      itemBuilder: (context, index) {
        if (index == vouchers.length) return const SafeBottomSpacer();

        final voucher = vouchers[index];
        final isExpired = voucher['status'] == 'expired';
        final isUsed = voucher['status'] == 'used';
        final isInactive = isExpired || isUsed;
        final String code = voucher['code']?.toString() ?? '';

        return PlaySpotSurfaceCard(
          borderRadius: 20,
          padding: EdgeInsets.all(16.w),
          child: Opacity(
            opacity: isInactive ? 0.55 : 1.0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: AppText(
                        text: _getRewardText(voucher),
                        fontSize: 18.sp,
                        fontWeight: FontWeight.bold,
                        color: colors.ink,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (!isInactive) ...[
                      SizedBox(width: 8.w),
                      _buildExpiryCountdown(colors, voucher['expires_at']),
                    ],
                  ],
                ),
                SizedBox(height: 12.h),

                GestureDetector(
                  onTap: () => _copyCode(context, code),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 12.w,
                      vertical: 10.h,
                    ),
                    decoration: BoxDecoration(
                      color: colors.accentSoft,
                      borderRadius: BorderRadius.circular(12.r),
                      border: Border.all(
                        color: colors.accent.withValues(alpha: 0.35),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        PlaySpotSvgIcon(
                          PlaySpotIcons.voucherStub,
                          size: 22.sp,
                        ),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: AppText(
                            text: code,
                            fontSize: 15.sp,
                            fontWeight: FontWeight.bold,
                            color: colors.accent,
                            letterSpacing: 1.0,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        SizedBox(width: 8.w),
                        PlaySpotStatusPill(
                          label: AppStrings.copyCode.tr(),
                          foregroundColor: colors.accent,
                          backgroundColor: colors.surface,
                          icon: Icons.copy_rounded,
                          fontSize: 11,
                        ),
                      ],
                    ),
                  ),
                ),

                SizedBox(height: 10.h),

                Row(
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 12.sp,
                      color: colors.inkMuted,
                    ),
                    SizedBox(width: 4.w),
                    Expanded(
                      child: AppText(
                        text: ProfileRewardLabels.date(
                          voucher,
                          context.locale.toString(),
                        ),
                        fontSize: 12.sp,
                        color: colors.inkSecondary,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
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

    return PlaySpotStatusPill(
      label: 'profile_rewards.days_left'.tr(
        namedArgs: {'count': daysLeft.toString()},
      ),
      foregroundColor: isUrgent ? colors.danger : colors.inkSecondary,
      backgroundColor: isUrgent ? colors.dangerSoft : colors.surfaceSunken,
      icon: Icons.timer_outlined,
      fontSize: 11,
    );
  }
}
