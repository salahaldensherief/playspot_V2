import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/presentation/locale_cubit.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import '../profile_cubit.dart';
import '../profile_reward_labels.dart';
import '../profile_state.dart';

class LoyaltyLevelCard extends StatelessWidget {
  const LoyaltyLevelCard({super.key});

  @override
  Widget build(BuildContext context) {
    context.watch<LocaleCubit>();
    final isRtl = context.locale.languageCode == 'ar';

    return BlocBuilder<ProfileCubit, ProfileState>(
      buildWhen: (previous, current) =>
          previous.pointsBalance != current.pointsBalance ||
          previous.loyaltyStatus != current.loyaltyStatus,
      builder: (context, state) {
        final status = state.loyaltyStatus;
        final points = state.pointsBalance;
        final currentLevel = status?.currentLevel ?? 'Bronze';
        final nextPoints = status?.nextLevelPoints ?? 100;
        final multiplier = status?.multiplier ?? 1.0;

        final colors = PlaySpotColors.of(context);
        final tierTint = _getTierMetallicColor(currentLevel);
        final levelIcon = _getLevelIcon(currentLevel);
        final progressRatio =
            status?.progressRatio ??
            (nextPoints > 0 ? (points / nextPoints).clamp(0.0, 1.0) : 1.0);
        final remainingPoints =
            status?.pointsRemaining ??
            (nextPoints > points ? (nextPoints - points) : 0);
        final formattedPoints = NumberFormat.decimalPattern().format(points);

        return Container(
          width: double.infinity,
          margin: EdgeInsets.symmetric(vertical: 10.h),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22.r),
            gradient: const LinearGradient(
              colors: [
                Color(0xFF11121F),
                Color(0xFF1C1E38),
                Color(0xFF0D0E14),
              ],
              stops: [0.0, 0.52, 1.0],
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.14),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0B1120).withValues(
                  alpha: colors.isDark ? 0.45 : 0.22,
                ),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(21.r),
            child: Stack(
              children: [
                // Subtle ambient cobalt/tier sheen orb at top-end
                PositionedDirectional(
                  top: -42.h,
                  end: -34.w,
                  child: IgnorePointer(
                    child: Container(
                      width: 150.w,
                      height: 150.w,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            tierTint.withValues(alpha: 0.22),
                            const Color(0xFF6366F1).withValues(alpha: 0.14),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Subtle architectural watermark emblem anchoring the end side
                PositionedDirectional(
                  end: -14.w,
                  bottom: 18.h,
                  child: IgnorePointer(
                    child: Icon(
                      levelIcon,
                      size: 106.sp,
                      color: Colors.white.withValues(alpha: 0.045),
                    ),
                  ),
                ),

                Padding(
                  padding: EdgeInsets.all(20.w),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Top Bar: Metallic Tier Pill + Functional Redeem Quick Chip
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 11.w,
                              vertical: 5.h,
                            ),
                            decoration: BoxDecoration(
                              color: tierTint.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: tierTint.withValues(alpha: 0.38),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  levelIcon,
                                  color: tierTint,
                                  size: 14.sp,
                                ),
                                SizedBox(width: 6.w),
                                AppText(
                                  text: ProfileRewardLabels.level(currentLevel),
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ],
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (multiplier > 1.0) ...[
                                Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 9.w,
                                    vertical: 5.h,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(
                                      0xFFF59E0B,
                                    ).withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: const Color(
                                        0xFFF59E0B,
                                      ).withValues(alpha: 0.38),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        TablerIcons.bolt,
                                        color: const Color(0xFFFBBF24),
                                        size: 12.sp,
                                      ),
                                      SizedBox(width: 3.w),
                                      AppText(
                                        text: '${multiplier}x',
                                        fontSize: 11.sp,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFFFBBF24),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(width: 6.w),
                              ],
                              Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: () => context.pushNamed(
                                    RouterKeys.redeemPoints,
                                  ),
                                  borderRadius: BorderRadius.circular(999),
                                  child: Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 10.w,
                                      vertical: 5.h,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.10,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.16,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        AppText(
                                          text: AppStrings.redeemPoints.tr(),
                                          fontSize: 11.sp,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white.withValues(
                                            alpha: 0.92,
                                          ),
                                        ),
                                        SizedBox(width: 2.w),
                                        Icon(
                                          isRtl
                                              ? Icons.chevron_left_rounded
                                              : Icons.chevron_right_rounded,
                                          color: Colors.white.withValues(
                                            alpha: 0.85,
                                          ),
                                          size: 15.sp,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),

                      SizedBox(height: 18.h),

                      // Hero Points Balance Row
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            width: 40.w,
                            height: 40.w,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [
                                  tierTint.withValues(alpha: 0.34),
                                  tierTint.withValues(alpha: 0.12),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              border: Border.all(
                                color: tierTint.withValues(alpha: 0.45),
                              ),
                            ),
                            child: Icon(
                              Icons.stars_rounded,
                              color: tierTint,
                              size: 22.sp,
                            ),
                          ),
                          SizedBox(width: 12.w),
                          Expanded(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Flexible(
                                  child: AppText(
                                    text: formattedPoints,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 32.sp,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                      letterSpacing: -0.6,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                                SizedBox(width: 7.w),
                                AppText(
                                  text: AppStrings.points.tr(),
                                  fontSize: 13.5.sp,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white.withValues(alpha: 0.65),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      SizedBox(height: 18.h),

                      // Refined Tier Progress Footer
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          AppText(
                            text: AppStrings.nextLevelPoints.tr(),
                            fontSize: 11.5.sp,
                            color: Colors.white.withValues(alpha: 0.68),
                          ),
                          AppText(
                            text: '${(progressRatio * 100).toInt()}%',
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ],
                      ),
                      SizedBox(height: 8.h),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final fillWidth =
                              (constraints.maxWidth * progressRatio)
                                  .clamp(0.0, constraints.maxWidth);
                          return Container(
                            width: double.infinity,
                            height: 6.h,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.13),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            alignment: AlignmentDirectional.centerStart,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 500),
                              curve: Curves.easeOutCubic,
                              width: fillWidth,
                              height: 6.h,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF6366F1),
                                    Color(0xFFA5B4FC),
                                  ],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(
                                      0xFF818CF8,
                                    ).withValues(alpha: 0.42),
                                    blurRadius: 8,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      if (remainingPoints > 0) ...[
                        SizedBox(height: 8.h),
                        AppText(
                          text: AppStrings.pointsRemaining.tr(
                            args: [remainingPoints.toString()],
                          ),
                          fontSize: 11.sp,
                          color: Colors.white.withValues(alpha: 0.62),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Color _getTierMetallicColor(String level) {
    final lower = level.toLowerCase();
    if (lower.contains('gold') || lower.contains('ذهبي')) {
      return const Color(0xFFFBBF24);
    } else if (lower.contains('silver') || lower.contains('فضي')) {
      return const Color(0xFFCBD5E1);
    } else if (lower.contains('platinum') || lower.contains('بلاتيني')) {
      return const Color(0xFFA5B4FC);
    } else if (lower.contains('diamond') || lower.contains('ماسي')) {
      return const Color(0xFF38BDF8);
    }
    return const Color(0xFFF5A65B); // Luminous Warm Metallic Bronze
  }

  IconData _getLevelIcon(String level) {
    final lower = level.toLowerCase();
    if (lower.contains('gold') || lower.contains('ذهبي')) {
      return TablerIcons.crown;
    } else if (lower.contains('diamond') || lower.contains('ماسي')) {
      return TablerIcons.diamond;
    }
    return TablerIcons.award;
  }
}
