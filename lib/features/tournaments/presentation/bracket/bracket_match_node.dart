import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';

import '../../domain/entities/tournament_entity.dart';

/// Design-Board-matched 2-row Knockout Match Card showing both player names,
/// scores, winner highlight, live status badge, and Grand Final gold border.
class BracketMatchNode extends StatelessWidget {
  final TournamentMatchEntity match;
  final VoidCallback onTap;
  final bool isGrandFinal;

  const BracketMatchNode({
    super.key,
    required this.match,
    required this.onTap,
    this.isGrandFinal = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final winnerId = match.winnerId;
    final hasWinner = winnerId != null && winnerId.isNotEmpty;
    final p1IsWinner = hasWinner && winnerId == match.player1Id;
    final p2IsWinner = hasWinner && winnerId == match.player2Id;
    final isLive = match.status == MatchStatus.inProgress;

    final borderColor = isGrandFinal
        ? colors.gold
        : isLive
        ? colors.accent
        : colors.borderStrong;

    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(14.r),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14.r),
            border: Border.all(
              color: borderColor,
              width: (isLive || isGrandFinal) ? 1.5 : 1.0,
            ),
            boxShadow: isLive
                ? [
                    BoxShadow(
                      color: colors.accent.withValues(alpha: 0.16),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : colors.cardShadow,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isLive || isGrandFinal)
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(
                    horizontal: 10.w,
                    vertical: 4.h,
                  ),
                  color: isGrandFinal ? colors.goldSoft : colors.accentSoft,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isGrandFinal
                                ? Icons.emoji_events_rounded
                                : Icons.fiber_manual_record_rounded,
                            size: 11.sp,
                            color: isGrandFinal
                                ? colors.gold
                                : (colors.isDark
                                      ? colors.secondaryAccent
                                      : colors.accent),
                          ),
                          SizedBox(width: 4.w),
                          AppText(
                            text: isGrandFinal
                                ? AppStrings.grandFinal.tr()
                                : AppStrings.liveNow.tr(),
                            fontSize: 10.sp,
                            fontWeight: FontWeight.w800,
                            color: isGrandFinal
                                ? colors.gold
                                : (colors.isDark
                                      ? colors.secondaryAccent
                                      : colors.accent),
                          ),
                        ],
                      ),
                      if (isLive && isGrandFinal)
                        AppText(
                          text: AppStrings.liveNow.tr(),
                          fontSize: 9.5.sp,
                          fontWeight: FontWeight.w800,
                          color: colors.coral,
                        ),
                    ],
                  ),
                ),
              _buildPlayerRow(
                colors: colors,
                name: match.player1Name,
                score: match.player1Score,
                isWinner: p1IsWinner,
                isGrandFinal: isGrandFinal,
              ),
              Divider(height: 1, thickness: 1, color: colors.border),
              _buildPlayerRow(
                colors: colors,
                name: match.player2Name,
                score: match.player2Score,
                isWinner: p2IsWinner,
                isGrandFinal: isGrandFinal,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPlayerRow({
    required PlaySpotColors colors,
    required String? name,
    required int? score,
    required bool isWinner,
    required bool isGrandFinal,
  }) {
    final trimmed = name?.trim();
    final displayName = (trimmed != null && trimmed.isNotEmpty)
        ? trimmed
        : (match.isBye ? AppStrings.bye.tr() : AppStrings.player.tr());

    final rowBg = isWinner
        ? (isGrandFinal ? colors.goldSoft : colors.successSoft)
        : Colors.transparent;
    final scoreColor = isWinner
        ? (isGrandFinal ? colors.gold : colors.success)
        : colors.inkSecondary;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 9.h),
      color: rowBg,
      child: Row(
        children: [
          if (isWinner) ...[
            Icon(
              isGrandFinal
                  ? Icons.emoji_events_rounded
                  : Icons.check_circle_rounded,
              size: 13.sp,
              color: scoreColor,
            ),
            SizedBox(width: 5.w),
          ],
          Expanded(
            child: AppText(
              text: displayName,
              fontSize: 12.sp,
              fontWeight: isWinner ? FontWeight.w800 : FontWeight.w600,
              color: isWinner ? colors.ink : colors.inkSecondary,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          SizedBox(width: 8.w),
          AppText(
            text: score != null ? score.toString() : '—',
            fontSize: 12.5.sp,
            fontWeight: FontWeight.w800,
            color: scoreColor,
          ),
        ],
      ),
    );
  }
}
