import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../art_core/app_strings.dart';
import '../../../../art_core/theme/play_spot_icons.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/animations/play_spot_pressable.dart';
import '../../../../art_core/widgets/badges/play_spot_status_pill.dart';
import '../../../../art_core/widgets/cards/play_spot_surface_card.dart';
import '../../../../art_core/widgets/svg_icon/play_spot_svg_icon.dart';
import '../../../../art_core/widgets/text/app_text.dart';
import '../../domain/entities/tournament_entity.dart';
import 'tournament_status_badge.dart';

class TournamentCard extends StatelessWidget {
  final TournamentEntity tournament;
  final VoidCallback onTap;
  final bool isFeatured;

  const TournamentCard({
    super.key,
    required this.tournament,
    required this.onTap,
    this.isFeatured = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    if (isFeatured) {
      return _buildFeaturedMetallicCard(context, colors);
    }
    return _buildStandardEditorialCard(context, colors);
  }

  String _subtitle(BuildContext context) {
    final parts = <String>[];
    final lounge = tournament.loungeName?.trim();
    if (lounge != null && lounge.isNotEmpty) {
      parts.add(lounge);
    }
    final city = tournament.cityName?.trim();
    if (city != null && city.isNotEmpty) {
      parts.add(city);
    }
    if (tournament.startDate case final startDate?) {
      parts.add(DateFormat.MMMd(context.locale.toString()).format(startDate));
    }
    return parts.join(' · ');
  }

  String _ctaLabel() {
    switch (tournament.status) {
      case TournamentStatus.registrationOpen:
      case TournamentStatus.published:
        return AppStrings.registerNow.tr();
      case TournamentStatus.checkInOpen:
        return AppStrings.checkIn.tr();
      case TournamentStatus.inProgress:
      case TournamentStatus.drawCompleted:
        return AppStrings.tournamentBracket.tr();
      default:
        return AppStrings.tournamentDetails.tr();
    }
  }

  /// Screen 01 Featured Championship Metallic Card — 1:1 with Design Board 51885
  Widget _buildFeaturedMetallicCard(
    BuildContext context,
    PlaySpotColors colors,
  ) {
    final double capacityProgress = tournament.bracketSize > 0
        ? (tournament.registeredParticipantsCount / tournament.bracketSize)
              .clamp(0.0, 1.0)
        : 0.0;
    final spotsLeft =
        (tournament.bracketSize - tournament.registeredParticipantsCount).clamp(
          0,
          tournament.bracketSize,
        );
    final feeText = tournament.entryFee > 0
        ? '${tournament.entryFee.toStringAsFixed(0)} ${AppStrings.egp.tr()}'
        : AppStrings.freeEntry.tr();
    final sub = _subtitle(context);
    final pool = tournament.totalPrizePool;
    final hasPrizePool = pool != null && pool > 0;
    final prizeText = hasPrizePool
        ? '${pool.toStringAsFixed(0)} ${AppStrings.egp.tr()}'
        : tournament.game;

    return Padding(
      padding: EdgeInsets.only(bottom: 14.h),
      child: PlaySpotPressable(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20.r),
            child: Container(
              padding: EdgeInsets.all(18.w),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: AlignmentDirectional.topStart,
                  end: AlignmentDirectional.bottomEnd,
                  colors: [
                    Color(0xFF111827),
                    Color(0xFF1E293B),
                    Color(0xFF0F172A),
                  ],
                ),
                borderRadius: BorderRadius.circular(20.r),
                border: Border.all(color: const Color(0xFF242F45)),
                boxShadow: colors.cardShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top pills: Status + Game/Trophy
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TournamentStatusBadge(
                        status: tournament.status,
                        compact: true,
                        onDarkMedia: true,
                      ),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 10.w,
                          vertical: 4.h,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PlaySpotSvgIcon(
                              PlaySpotIcons.trophy,
                              size: 14.sp,
                              color: const Color(0xFFFBBF24),
                            ),
                            SizedBox(width: 5.w),
                            AppText(
                              text: prizeText,
                              color: const Color(0xFFFBBF24),
                              fontSize: 11.sp,
                              fontWeight: FontWeight.w800,
                              maxLines: 1,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 12.h),

                  // Title & Venue/Game/Date
                  AppText(
                    text: tournament.title,
                    color: colors.onDarkSurface,
                    fontSize: 17.sp,
                    fontWeight: FontWeight.w800,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (sub.isNotEmpty || hasPrizePool) ...[
                    SizedBox(height: 4.h),
                    AppText(
                      text: [
                        if (hasPrizePool) tournament.game,
                        if (sub.isNotEmpty) sub,
                      ].join(' · '),
                      color: colors.onDarkMuted,
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w500,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  SizedBox(height: 14.h),

                  // Capacity + Progress Track
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      AppText(
                        text: AppStrings.participantsCapacity.tr(
                          args: [
                            '${tournament.registeredParticipantsCount}',
                            '${tournament.bracketSize}',
                          ],
                        ),
                        color: colors.onDarkMuted,
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w600,
                      ),
                      AppText(
                        text: '$spotsLeft ${AppStrings.remainingSeats.tr()}',
                        color: colors.onDarkSurface,
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ],
                  ),
                  SizedBox(height: 6.h),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: Stack(
                      children: [
                        Container(
                          height: 6.h,
                          color: Colors.white.withValues(alpha: 0.14),
                        ),
                        FractionallySizedBox(
                          widthFactor: capacityProgress,
                          child: Container(
                            height: 6.h,
                            decoration: BoxDecoration(
                              color: colors.isDark
                                  ? colors.secondaryAccent
                                  : colors.accent,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 14.h),

                  // Bottom row: Entry Fee + Royal Cobalt Pill CTA
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppText(
                            text: AppStrings.entryFee.tr().toUpperCase(),
                            color: colors.onDarkMuted,
                            fontSize: 9.5.sp,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                          ),
                          SizedBox(height: 2.h),
                          AppText(
                            text: feeText,
                            color: colors.onDarkSurface,
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w800,
                          ),
                        ],
                      ),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 16.w,
                          vertical: 9.h,
                        ),
                        decoration: BoxDecoration(
                          color: colors.accent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AppText(
                              text: _ctaLabel(),
                              color: Colors.white,
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w700,
                            ),
                            SizedBox(width: 5.w),
                            Icon(
                              Icons.arrow_forward_rounded,
                              color: Colors.white,
                              size: 14.sp,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Screen 01 Clean Editorial Card — 1:1 with Design Board 51885
  Widget _buildStandardEditorialCard(
    BuildContext context,
    PlaySpotColors colors,
  ) {
    final feeText = tournament.entryFee > 0
        ? '${tournament.entryFee.toStringAsFixed(0)} ${AppStrings.egp.tr()}'
        : AppStrings.freeEntry.tr();
    final sub = _subtitle(context);
    final pool = tournament.totalPrizePool;
    final hasPrizePool = pool != null && pool > 0;
    final prizeText = hasPrizePool
        ? '${pool.toStringAsFixed(0)} ${AppStrings.egp.tr()}'
        : tournament.game;

    final topRightText = hasPrizePool ? prizeText : feeText;

    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: PlaySpotSurfaceCard(
        borderRadius: 18,
        padding: EdgeInsets.all(15.w),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Pills Row
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      TournamentStatusBadge(
                        status: tournament.status,
                        compact: true,
                      ),
                      SizedBox(width: 6.w),
                      Flexible(
                        child: PlaySpotStatusPill(
                          label: tournament.game,
                          foregroundColor: colors.inkSecondary,
                          backgroundColor: colors.surfaceSubtle,
                          borderColor: colors.border,
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 8.w),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: colors.warningSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PlaySpotSvgIcon(
                        PlaySpotIcons.trophy,
                        size: 12.sp,
                        color: colors.warning,
                      ),
                      SizedBox(width: 4.w),
                      AppText(
                        text: topRightText,
                        color: colors.warning,
                        fontSize: 10.5.sp,
                        fontWeight: FontWeight.w800,
                        maxLines: 1,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: 10.h),

            // Title & Venue Subtitle
            AppText(
              text: tournament.title,
              color: colors.ink,
              fontSize: 15.sp,
              fontWeight: FontWeight.w700,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (sub.isNotEmpty) ...[
              SizedBox(height: 4.h),
              AppText(
                text: sub,
                color: colors.inkSecondary,
                fontSize: 12.sp,
                fontWeight: FontWeight.w500,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            SizedBox(height: 12.h),

            // Bottom Entry Fee + Capacity + Action Pill
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: AppText(
                    text:
                        '${AppStrings.entryFee.tr()}: $feeText · ${AppStrings.participantsCapacity.tr(args: ['${tournament.registeredParticipantsCount}', '${tournament.bracketSize}'])}',
                    color: colors.inkMuted,
                    fontSize: 11.5.sp,
                    fontWeight: FontWeight.w600,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                SizedBox(width: 8.w),
                PlaySpotStatusPill(
                  label: _ctaLabel(),
                  trailingIcon: Icons.arrow_forward_rounded,
                  foregroundColor: colors.isDark
                      ? colors.secondaryAccent
                      : colors.accent,
                  backgroundColor: colors.accentSoft,
                  fontSize: 11,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
