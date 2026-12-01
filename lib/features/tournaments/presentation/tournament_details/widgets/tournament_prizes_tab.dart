import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../../../art_core/app_strings.dart';
import '../../../../../art_core/theme/play_spot_icons.dart';
import '../../../../../art_core/theme/play_spot_theme.dart';
import '../../../../../art_core/widgets/cards/play_spot_surface_card.dart';
import '../../../../../art_core/widgets/layout/app_state_view.dart';
import '../../../../../art_core/widgets/svg_icon/play_spot_svg_icon.dart';
import '../../../../../art_core/widgets/text/app_text.dart';
import '../../../domain/entities/tournament_entity.dart';

class TournamentPrizesTab extends StatelessWidget {
  final List<TournamentPrizeEntity> prizes;

  const TournamentPrizesTab({super.key, required this.prizes});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    if (prizes.isEmpty) {
      return AppStateView.empty(
        title: AppStrings.noResults,
        icon: TablerIcons.trophy_off,
      );
    }

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.all(16.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildPrizePoolHeader(colors, prizes),
          SizedBox(height: 20.h),
          AppText(
            text: AppStrings.tournamentPrizes.tr(),
            color: colors.ink,
            fontSize: 16.sp,
            fontWeight: FontWeight.bold,
          ),
          SizedBox(height: 12.h),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: prizes.length,
            separatorBuilder: (context, index) => SizedBox(height: 12.h),
            itemBuilder: (context, index) {
              return _buildPrizeCard(colors, prizes[index]);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPrizePoolHeader(
    PlaySpotColors colors,
    List<TournamentPrizeEntity> prizes,
  ) {
    final totalAmount = prizes.fold(0.0, (sum, p) => sum + p.amount);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        gradient: colors.metallicHeaderGradient,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: colors.gold.withValues(alpha: 0.45)),
        boxShadow: colors.cardShadow,
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(10.w),
            decoration: BoxDecoration(
              color: colors.gold.withValues(alpha: 0.14),
              shape: BoxShape.circle,
              border: Border.all(color: colors.gold.withValues(alpha: 0.5)),
            ),
            child: PlaySpotSvgIcon(
              PlaySpotIcons.trophy,
              size: 34.sp,
            ),
          ),
          SizedBox(width: 16.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  text: AppStrings.tournamentPrizes.tr(),
                  color: colors.onDarkMuted,
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w600,
                ),
                SizedBox(height: 4.h),
                AppText(
                  text:
                      '${totalAmount.toStringAsFixed(0)} ${AppStrings.egp.tr()}',
                  color: colors.onDarkSurface,
                  fontSize: 22.sp,
                  fontWeight: FontWeight.bold,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrizeCard(PlaySpotColors colors, TournamentPrizeEntity prize) {
    final bool isFirst = prize.placement == 1;
    final bool isSecond = prize.placement == 2;
    final bool isThird = prize.placement == 3;

    final Color cardAccentColor = isFirst
        ? colors.gold
        : isSecond
        ? colors.inkSecondary
        : isThird
        ? const Color(0xFFB45309)
        : colors.accent;

    final String rankSvg = isFirst
        ? PlaySpotIcons.vipCrown
        : isSecond || isThird
        ? PlaySpotIcons.medalCrown
        : PlaySpotIcons.trophy;

    final String rankLabel = isFirst
        ? AppStrings.firstPlace.tr()
        : isSecond
        ? AppStrings.secondPlace.tr()
        : isThird
        ? AppStrings.thirdPlace.tr()
        : '#${prize.placement}';

    final description = prize.description;

    return PlaySpotSurfaceCard(
      padding: EdgeInsets.all(16.w),
      borderRadius: 16,
      borderColor: isFirst
          ? colors.gold.withValues(alpha: 0.55)
          : colors.border,
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(8.w),
            decoration: BoxDecoration(
              color: cardAccentColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(
                color: cardAccentColor.withValues(alpha: 0.3),
              ),
            ),
            child: PlaySpotSvgIcon(rankSvg, size: 28.sp),
          ),
          SizedBox(width: 16.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  text: rankLabel,
                  color: cardAccentColor,
                  fontSize: 14.sp,
                  fontWeight: FontWeight.bold,
                ),
                if (description != null && description.isNotEmpty) ...[
                  SizedBox(height: 2.h),
                  AppText(
                    text: description,
                    color: colors.inkSecondary,
                    fontSize: 12.sp,
                  ),
                ],
              ],
            ),
          ),
          AppText(
            text: '${prize.amount.toStringAsFixed(0)} ${AppStrings.egp.tr()}',
            color: colors.ink,
            fontSize: 16.sp,
            fontWeight: FontWeight.bold,
          ),
        ],
      ),
    );
  }
}
