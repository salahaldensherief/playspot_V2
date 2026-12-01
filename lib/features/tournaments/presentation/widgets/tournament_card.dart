import 'package:cached_network_image/cached_network_image.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../../art_core/app_strings.dart';
import '../../../../art_core/theme/play_spot_icons.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/badges/play_spot_status_pill.dart';
import '../../../../art_core/widgets/cards/play_spot_surface_card.dart';
import '../../../../art_core/widgets/layout/app_loader.dart';
import '../../../../art_core/widgets/svg_icon/play_spot_svg_icon.dart';
import '../../../../art_core/widgets/text/app_text.dart';
import '../../domain/entities/tournament_entity.dart';
import 'tournament_status_badge.dart';

class TournamentCard extends StatelessWidget {
  final TournamentEntity tournament;
  final VoidCallback onTap;

  const TournamentCard({
    super.key,
    required this.tournament,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final double capacityProgress = tournament.bracketSize > 0
        ? (tournament.registeredParticipantsCount / tournament.bracketSize)
            .clamp(0.0, 1.0)
        : 0.0;
    final isFull = capacityProgress >= 1.0;
    final isLive = tournament.status == TournamentStatus.inProgress;

    return Padding(
      padding: EdgeInsets.only(bottom: 16.h),
      child: PlaySpotSurfaceCard(
        borderRadius: 20,
        borderColor: isLive
            ? colors.coral.withValues(alpha: 0.45)
            : colors.border,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Cover Banner Image Header
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(19.r),
                  ),
                  child: tournament.imageUrl?.isNotEmpty == true
                      ? CachedNetworkImage(
                          imageUrl: tournament.imageUrl ?? '',
                          height: 148.h,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          memCacheWidth: 600,
                          memCacheHeight: 296,
                          placeholder: (context, url) => Container(
                            height: 148.h,
                            color: colors.surfaceSunken,
                            child: Center(
                              child: AppLoader(
                                size: 28,
                                strokeWidth: 2,
                                color: colors.accent,
                              ),
                            ),
                          ),
                          errorWidget: (context, url, error) =>
                              _buildPlaceholderBanner(colors),
                        )
                      : _buildPlaceholderBanner(colors),
                ),

                // Scrim Overlay for Media Contrast
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(19.r),
                      ),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          const Color(0xFF0F172A).withValues(alpha: 0.2),
                          const Color(0xFF0F172A).withValues(alpha: 0.82),
                        ],
                      ),
                    ),
                  ),
                ),

                // Status Badge (Top Start)
                PositionedDirectional(
                  top: 12.h,
                  start: 12.w,
                  child: TournamentStatusBadge(
                    status: tournament.status,
                    compact: true,
                    onDarkMedia: true,
                  ),
                ),

                // Entry Fee / Free Badge (Top End)
                PositionedDirectional(
                  top: 12.h,
                  end: 12.w,
                  child: PlaySpotStatusPill(
                    label: tournament.entryFee > 0
                        ? '${tournament.entryFee.toStringAsFixed(0)} ${AppStrings.egp.tr()}'
                        : AppStrings.freeEntry.tr(),
                    foregroundColor: const Color(0xFFFCD34D),
                    backgroundColor: const Color(0xCC0F172A),
                    borderColor: const Color(0xFFF59E0B).withValues(alpha: 0.55),
                    icon: TablerIcons.ticket,
                    fontSize: 11,
                  ),
                ),

                // Game Name Tag (Bottom Start)
                PositionedDirectional(
                  bottom: 12.h,
                  start: 12.w,
                  child: Container(
                    padding: EdgeInsetsDirectional.symmetric(
                      horizontal: 10.w,
                      vertical: 5.h,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xCC0F172A),
                      borderRadius: BorderRadius.circular(10.r),
                      border: Border.all(
                        color: colors.onDarkSurface.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PlaySpotSvgIcon(
                          PlaySpotIcons.gamepad,
                          size: 16.sp,
                        ),
                        SizedBox(width: 6.w),
                        ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: 180.w),
                          child: AppText(
                            text: tournament.game,
                            color: colors.onDarkSurface,
                            fontSize: 11.5.sp,
                            fontWeight: FontWeight.w700,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            // 2. Card Body Content
            Padding(
              padding: EdgeInsets.all(16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    text: tournament.title,
                    color: colors.ink,
                    fontSize: 16.5.sp,
                    fontWeight: FontWeight.bold,
                    height: 1.25,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  SizedBox(height: 8.h),

                  if (tournament.cityName != null ||
                      tournament.loungeName != null) ...[
                    Row(
                      children: [
                        PlaySpotSvgIcon(
                          PlaySpotIcons.loungePin,
                          size: 16.sp,
                        ),
                        SizedBox(width: 6.w),
                        Expanded(
                          child: AppText(
                            text:
                                '${tournament.cityName ?? ''}${tournament.cityName != null && tournament.loungeName != null ? ' • ' : ''}${tournament.loungeName ?? ''}',
                            color: colors.inkSecondary,
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w500,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8.h),
                  ],

                  if (tournament.startDate case final startDate?) ...[
                    Row(
                      children: [
                        Icon(
                          TablerIcons.calendar_event,
                          color: colors.inkMuted,
                          size: 14.sp,
                        ),
                        SizedBox(width: 6.w),
                        Expanded(
                          child: AppText(
                            text: DateFormat.yMMMd(
                              context.locale.toString(),
                            ).format(startDate),
                            color: colors.inkSecondary,
                            fontSize: 12.sp,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 12.h),
                  ],

                  // Capacity Progress Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            TablerIcons.users,
                            size: 14.sp,
                            color: colors.inkMuted,
                          ),
                          SizedBox(width: 4.w),
                          AppText(
                            text: AppStrings.participantsCapacity.tr(
                              args: [
                                '${tournament.registeredParticipantsCount}',
                                '${tournament.bracketSize}',
                              ],
                            ),
                            color: colors.inkSecondary,
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ],
                      ),
                      PlaySpotStatusPill(
                        label: '${(capacityProgress * 100).toInt()}%',
                        foregroundColor: isFull
                            ? colors.warning
                            : colors.accent,
                        backgroundColor: isFull
                            ? colors.warningSoft
                            : colors.accentSoft,
                        fontSize: 11,
                      ),
                    ],
                  ),
                  SizedBox(height: 8.h),

                  // Clean Progress Bar
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999.r),
                    child: Stack(
                      children: [
                        Container(
                          height: 6.h,
                          color: colors.surfaceSunken,
                        ),
                        FractionallySizedBox(
                          widthFactor: capacityProgress,
                          child: Container(
                            height: 6.h,
                            decoration: BoxDecoration(
                              gradient: isFull
                                  ? LinearGradient(
                                      colors: [colors.warning, colors.gold],
                                    )
                                  : colors.primaryGradient,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaceholderBanner(PlaySpotColors colors) {
    return Container(
      height: 148.h,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: colors.metallicHeaderGradient,
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            PlaySpotSvgIcon(
              PlaySpotIcons.trophy,
              size: 52.sp,
            ),
            SizedBox(height: 8.h),
            AppText(
              text: tournament.game.toUpperCase(),
              color: colors.onDarkSurface.withValues(alpha: 0.9),
              fontSize: 12.sp,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ],
        ),
      ),
    );
  }
}
