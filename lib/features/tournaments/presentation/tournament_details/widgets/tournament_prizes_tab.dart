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

    final sorted = [...prizes]
      ..sort((a, b) => a.placement.compareTo(b.placement));
    final topThree = sorted.take(3).toList();
    final rest = sorted.skip(3).toList();

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.all(16.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildPrizePoolHeader(colors, sorted),
          SizedBox(height: 16.h),

          // 3-Column Prize Podium Card — 1:1 with Design Board 51885
          PlaySpotSurfaceCard(
            padding: EdgeInsets.all(14.w),
            borderRadius: 18,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  text: AppStrings.tournamentPrizes.tr(),
                  color: colors.ink,
                  fontSize: 14.5.sp,
                  fontWeight: FontWeight.w800,
                ),
                SizedBox(height: 12.h),
                Row(
                  children: [
                    for (int i = 0; i < topThree.length; i++) ...[
                      if (i > 0) SizedBox(width: 8.w),
                      Expanded(
                        child: _buildPodiumTile(colors, topThree[i]),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          if (rest.isNotEmpty) ...[
            SizedBox(height: 14.h),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: rest.length,
              separatorBuilder: (context, index) => SizedBox(height: 10.h),
              itemBuilder: (context, index) =>
                  _buildExtraPrizeRow(colors, rest[index]),
            ),
          ],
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
      padding: EdgeInsets.all(18.w),
      decoration: BoxDecoration(
        gradient: colors.metallicHeaderGradient,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: colors.gold.withValues(alpha: 0.4)),
        boxShadow: colors.cardShadow,
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(10.w),
            decoration: BoxDecoration(
              color: colors.gold.withValues(alpha: 0.16),
              shape: BoxShape.circle,
              border: Border.all(color: colors.gold.withValues(alpha: 0.45)),
            ),
            child: PlaySpotSvgIcon(PlaySpotIcons.trophy, size: 32.sp),
          ),
          SizedBox(width: 14.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  text: AppStrings.tournamentPrizes.tr(),
                  color: colors.onDarkMuted,
                  fontSize: 11.5.sp,
                  fontWeight: FontWeight.w600,
                ),
                SizedBox(height: 3.h),
                AppText(
                  text:
                      '${totalAmount.toStringAsFixed(0)} ${AppStrings.egp.tr()}',
                  color: const Color(0xFFFBBF24),
                  fontSize: 22.sp,
                  fontWeight: FontWeight.w900,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPodiumTile(PlaySpotColors colors, TournamentPrizeEntity prize) {
    final isFirst = prize.placement == 1;
    final isSecond = prize.placement == 2;
    final isThird = prize.placement == 3;
    final rankLabel = isFirst
        ? AppStrings.firstPlace.tr()
        : isSecond
        ? AppStrings.secondPlace.tr()
        : isThird
        ? AppStrings.thirdPlace.tr()
        : '#${prize.placement}';

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: isFirst ? colors.goldSoft : colors.surfaceSunken,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(
          color: isFirst ? colors.gold.withValues(alpha: 0.45) : colors.border,
        ),
      ),
      child: Column(
        children: [
          PlaySpotSvgIcon(
            isFirst ? PlaySpotIcons.vipCrown : PlaySpotIcons.medalCrown,
            size: 26.sp,
          ),
          SizedBox(height: 6.h),
          AppText(
            text: rankLabel,
            color: isFirst ? colors.warning : colors.inkSecondary,
            fontSize: 11.sp,
            fontWeight: FontWeight.w700,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 3.h),
          AppText(
            text: '${prize.amount.toStringAsFixed(0)} ${AppStrings.egp.tr()}',
            color: colors.ink,
            fontSize: 13.sp,
            fontWeight: FontWeight.w800,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildExtraPrizeRow(
    PlaySpotColors colors,
    TournamentPrizeEntity prize,
  ) {
    final desc = prize.description;
    return PlaySpotSurfaceCard(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
      borderRadius: 14,
      child: Row(
        children: [
          PlaySpotSvgIcon(PlaySpotIcons.trophy, size: 22.sp),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  text: '#${prize.placement}',
                  color: colors.ink,
                  fontSize: 13.5.sp,
                  fontWeight: FontWeight.w700,
                ),
                if (desc != null && desc.isNotEmpty)
                  AppText(
                    text: desc,
                    color: colors.inkSecondary,
                    fontSize: 12.sp,
                  ),
              ],
            ),
          ),
          AppText(
            text: '${prize.amount.toStringAsFixed(0)} ${AppStrings.egp.tr()}',
            color: colors.accent,
            fontSize: 14.sp,
            fontWeight: FontWeight.w800,
          ),
        ],
      ),
    );
  }
}
