import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/back_button_widget.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/cards/play_spot_surface_card.dart';
import 'package:playspot/art_core/widgets/layout/app_state_view.dart';
import 'package:playspot/art_core/widgets/layout/safe_bottom_spacer.dart';
import 'package:playspot/art_core/widgets/layout/app_loader.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'profile_cubit.dart';
import 'profile_state.dart';
import 'profile_reward_labels.dart';

class PointsHistoryScreen extends StatefulWidget {
  const PointsHistoryScreen({super.key});

  @override
  State<PointsHistoryScreen> createState() => _PointsHistoryScreenState();
}

class _PointsHistoryScreenState extends State<PointsHistoryScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<ProfileCubit>().loadPointsHistory(refresh: true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    EasyLocalization.of(context);
    final colors = PlaySpotColors.of(context);
    return Scaffold(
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
          text: AppStrings.pointsHistory.tr(),
          fontSize: 18.sp,
          fontWeight: FontWeight.w800,
          color: colors.ink,
        ),
      ),
      body: Column(
        children: [
          _buildBalanceHeader(),
          Expanded(
            child: BlocBuilder<ProfileCubit, ProfileState>(
              buildWhen: (previous, current) =>
                  previous.pointsHistory != current.pointsHistory ||
                  previous.status != current.status ||
                  previous.isLoadingMorePointsHistory !=
                      current.isLoadingMorePointsHistory ||
                  previous.hasMorePointsHistory !=
                      current.hasMorePointsHistory ||
                  previous.pointsHistoryFailed != current.pointsHistoryFailed,
              builder: (context, state) {
                if ((state.status == ProfileStatus.loading ||
                        state.isLoadingMorePointsHistory) &&
                    state.pointsHistory.isEmpty) {
                  return const AppLoader(size: 40);
                }

                if (state.pointsHistory.isEmpty) {
                  if (state.pointsHistoryFailed) {
                    return AppStateView.error(
                      onRetry: () => context
                          .read<ProfileCubit>()
                          .loadPointsHistory(refresh: true),
                    );
                  }
                  return AppStateView.empty(
                    title: AppStrings.noPointsHistory.tr(),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () => context
                      .read<ProfileCubit>()
                      .loadPointsHistory(refresh: true),
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(16.w, 6.h, 16.w, 16.h),
                    itemCount: state.pointsHistory.length + 1,
                    separatorBuilder: (context, index) =>
                        SizedBox(height: 12.h),
                    itemBuilder: (context, index) {
                      if (index == state.pointsHistory.length) {
                        return Column(
                          children: [
                            if (state.isLoadingMorePointsHistory)
                              const AppLoader(size: 24)
                            else if (state.hasMorePointsHistory ||
                                state.pointsHistoryFailed)
                              AppButton(
                                content: ButtonContent(
                                  label: state.pointsHistoryFailed
                                      ? AppStrings.retry.tr()
                                      : AppStrings.pointsHistoryLoadMore.tr(),
                                ),
                                buttonConfig: ButtonConfig(
                                  height: 44.h,
                                  backgroundColor: PlaySpotColors.of(
                                    context,
                                  ).accentSoft,
                                  borderColor: PlaySpotColors.of(
                                    context,
                                  ).accent.withValues(alpha: 0.25),
                                  borderRadius: 999,
                                  textStyle: TextStyle(
                                    color: PlaySpotColors.of(context).accent,
                                    fontSize: 13.sp,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                behavior: ButtonBehavior.tap(
                                  onTap: () => context
                                      .read<ProfileCubit>()
                                      .loadPointsHistory(),
                                ),
                              ),
                            const SafeBottomSpacer(),
                          ],
                        );
                      }
                      final item = state.pointsHistory[index];
                      return _buildTransactionCard(context, item);
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBalanceHeader() {
    return BlocBuilder<ProfileCubit, ProfileState>(
      buildWhen: (previous, current) =>
          previous.pointsBalance != current.pointsBalance,
      builder: (context, state) {
        final colors = PlaySpotColors.of(context);
        return Container(
          width: double.infinity,
          margin: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 8.h),
          padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 20.h),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF111827), Color(0xFF1E293B), Color(0xFF0F172A)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20.r),
            border: Border.all(
              color: colors.isDark
                  ? colors.borderStrong
                  : const Color(0xFF1F2937),
            ),
          ),
          child: Column(
            children: [
              AppText(
                text: AppStrings.yourBalance.tr(),
                color: const Color(0xFF94A3B8),
                fontSize: 13.sp,
                fontWeight: FontWeight.w600,
              ),
              SizedBox(height: 6.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.stars_rounded,
                    color: const Color(0xFFF59E0B),
                    size: 28.sp,
                  ),
                  SizedBox(width: 8.w),
                  AppText(
                    text: state.pointsBalance.toString(),
                    fontSize: 32.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTransactionCard(
    BuildContext context,
    Map<String, dynamic> item,
  ) {
    final colors = PlaySpotColors.of(context);
    final points = (item['points'] as num?)?.toInt() ?? 0;
    final isPositive = points >= 0;
    final isArabic = context.locale.languageCode == 'ar';
    final statusColor = isPositive ? colors.success : colors.danger;

    final type = (item['type'] ?? item['transaction_type'] ?? '').toString();
    final localizedDescription =
        item[isArabic ? 'description_ar' : 'description_en']?.toString();
    final description =
        localizedDescription != null && localizedDescription.trim().isNotEmpty
        ? localizedDescription
        : ProfileRewardLabels.transaction(
            type,
            item['description']?.toString(),
          );
    final createdAtStr = item['created_at']?.toString();

    DateTime? createdAt;
    if (createdAtStr != null && createdAtStr.isNotEmpty) {
      createdAt = DateTime.tryParse(createdAtStr);
    }

    return PlaySpotSurfaceCard(
      borderRadius: 18,
      padding: EdgeInsets.all(15.w),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(10.w),
            decoration: BoxDecoration(
              color: isPositive ? colors.successSoft : colors.dangerSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(
              isPositive
                  ? Icons.add_circle_outline
                  : Icons.remove_circle_outline,
              color: statusColor,
              size: 22.sp,
            ),
          ),
          SizedBox(width: 14.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  text: description,
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w700,
                  color: colors.ink,
                ),
                if (createdAt != null) ...[
                  SizedBox(height: 4.h),
                  AppText(
                    text: DateFormat.yMMMd(
                      context.locale.toString(),
                    ).add_jm().format(createdAt.toLocal()),
                    fontSize: 11.sp,
                    color: colors.inkSecondary,
                  ),
                ],
              ],
            ),
          ),
          SizedBox(width: 8.w),
          AppText(
            text: "${isPositive ? '+' : ''}$points",
            fontSize: 16.sp,
            fontWeight: FontWeight.bold,
            color: statusColor,
          ),
        ],
      ),
    );
  }
}
