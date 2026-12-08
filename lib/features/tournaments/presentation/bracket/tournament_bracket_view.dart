import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';

import '../../domain/entities/tournament_entity.dart';
import 'bracket_match_node.dart';
import 'bracket_round_header.dart';

/// Clean horizontal Knockout Bracket Tree matching the PlaySpot Design Board.
///
/// Renders round columns (`Quarter-Finals` -> `Semi-Finals` -> `Grand Final`)
/// with readable 2-row match cards, winner highlights, live indicators,
/// connector lines, and optional Third-Place match card below.
class TournamentBracketView extends StatelessWidget {
  final List<TournamentMatchEntity> matches;
  final Function(TournamentMatchEntity match)? onMatchTap;

  const TournamentBracketView({
    super.key,
    required this.matches,
    this.onMatchTap,
  });

  @override
  Widget build(BuildContext context) {
    if (matches.isEmpty) return const BracketEmptyState();

    final colors = PlaySpotColors.of(context);
    final roundsMap = <int, List<TournamentMatchEntity>>{};
    TournamentMatchEntity? bronze;
    for (final match in matches) {
      if (match.isThirdPlace) {
        bronze = match;
        continue;
      }
      roundsMap.putIfAbsent(match.roundNumber, () => []).add(match);
    }

    final sortedRoundNumbers = roundsMap.keys.toList()..sort();
    final rounds = sortedRoundNumbers
        .map((rn) {
          final list = List<TournamentMatchEntity>.from(
            roundsMap[rn] ?? const [],
          );
          list.sort((a, b) => a.matchOrder.compareTo(b.matchOrder));
          return list;
        })
        .where((r) => r.isNotEmpty)
        .toList();

    if (rounds.isEmpty) return const BracketEmptyState();

    final hasLiveMatch = matches.any((m) => m.status == MatchStatus.inProgress);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Bracket Section Header matching Design Board Screen 02
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 16.w),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              AppText(
                text: AppStrings.knockoutBracket.tr(),
                fontSize: 15.sp,
                fontWeight: FontWeight.w800,
                color: colors.ink,
              ),
              if (hasLiveMatch)
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 10.w,
                    vertical: 4.h,
                  ),
                  decoration: BoxDecoration(
                    color: colors.accentSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6.w,
                        height: 6.w,
                        decoration: BoxDecoration(
                          color: colors.isDark
                              ? colors.secondaryAccent
                              : colors.accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      SizedBox(width: 5.w),
                      AppText(
                        text: AppStrings.liveNow.tr(),
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w700,
                        color: colors.isDark
                            ? colors.secondaryAccent
                            : colors.accent,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        SizedBox(height: 12.h),

        // Horizontal Scrollable Knockout Bracket Columns
        LayoutBuilder(
          builder: (context, constraints) {
            final columnWidth = rounds.length == 1
                ? (constraints.maxWidth - 32.w).clamp(200.w, 380.w)
                : 196.w;
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 8.h),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var rIdx = 0; rIdx < rounds.length; rIdx++) ...[
                      if (rIdx > 0)
                        SizedBox(
                          width: 22.w,
                          child: Center(
                            child: Container(
                              height: 1.5,
                              color: colors.borderStrong,
                            ),
                          ),
                        ),
                      _buildRoundColumn(
                        context: context,
                        colors: colors,
                        width: columnWidth,
                        roundMatches: rounds[rIdx],
                        isFinalRound:
                            rIdx == rounds.length - 1 &&
                            rounds[rIdx].length == 1,
                        roundTitle: _roundLabel(
                          roundIndex: rIdx,
                          totalRounds: rounds.length,
                          matchCount: rounds[rIdx].length,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),

        if (bronze != null) ...[
          SizedBox(height: 16.h),
          AppText(
            text: AppStrings.thirdPlace.tr(),
            fontSize: 12.sp,
            fontWeight: FontWeight.w700,
            color: colors.warning,
          ),
          SizedBox(height: 8.h),
          Builder(
            builder: (_) {
              final bronzeMatch = bronze;
              if (bronzeMatch == null) return const SizedBox.shrink();
              return SizedBox(
                width: 196.w,
                child: BracketMatchNode(
                  match: bronzeMatch,
                  onTap: () => onMatchTap?.call(bronzeMatch),
                ),
              );
            },
          ),
        ],
      ],
    );
  }

  Widget _buildRoundColumn({
    required BuildContext context,
    required PlaySpotColors colors,
    required double width,
    required List<TournamentMatchEntity> roundMatches,
    required bool isFinalRound,
    required String roundTitle,
  }) {
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: EdgeInsets.symmetric(vertical: 6.h, horizontal: 8.w),
            margin: EdgeInsets.only(bottom: 10.h),
            decoration: BoxDecoration(
              color: isFinalRound ? colors.goldSoft : colors.surfaceSunken,
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isFinalRound) ...[
                  Icon(
                    Icons.emoji_events_rounded,
                    size: 13.sp,
                    color: colors.gold,
                  ),
                  SizedBox(width: 4.w),
                ],
                Flexible(
                  child: AppText(
                    text: roundTitle,
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w800,
                    color: isFinalRound ? colors.gold : colors.inkSecondary,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                for (var i = 0; i < roundMatches.length; i++) ...[
                  if (i > 0) SizedBox(height: 12.h),
                  BracketMatchNode(
                    match: roundMatches[i],
                    isGrandFinal: isFinalRound,
                    onTap: () => onMatchTap?.call(roundMatches[i]),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _roundLabel({
    required int roundIndex,
    required int totalRounds,
    required int matchCount,
  }) {
    if (roundIndex == totalRounds - 1 && matchCount == 1) {
      return AppStrings.grandFinal.tr();
    }
    if (matchCount == 2) {
      return AppStrings.tournamentSemiFinal.tr();
    }
    if (matchCount == 4) {
      return AppStrings.tournamentQuarterFinal.tr();
    }
    return '${AppStrings.round.tr()} ${roundIndex + 1}';
  }
}
