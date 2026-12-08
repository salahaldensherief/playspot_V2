import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../../../art_core/app_strings.dart';
import '../../../../../art_core/theme/play_spot_theme.dart';
import '../../../../../art_core/widgets/badges/play_spot_status_pill.dart';
import '../../../../../art_core/widgets/cards/play_spot_surface_card.dart';
import '../../../../../art_core/widgets/text/app_text.dart';
import '../../../domain/entities/tournament_entity.dart';
import 'tournament_info_tile.dart';

class TournamentParticipantsCard extends StatelessWidget {
  final TournamentEntity tournament;

  const TournamentParticipantsCard({super.key, required this.tournament});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final remainingSeats =
        (tournament.maxParticipants - tournament.registeredParticipantsCount)
            .clamp(0, tournament.maxParticipants);
    final double fillPercentage = tournament.bracketSize > 0
        ? (tournament.registeredParticipantsCount / tournament.bracketSize)
              .clamp(0.0, 1.0)
        : 0.0;

    return PlaySpotSurfaceCard(
      padding: EdgeInsets.all(15.w),
      borderRadius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(8.w),
                decoration: BoxDecoration(
                  color: colors.accentSoft,
                  borderRadius: BorderRadius.circular(10.r),
                  border: Border.all(
                    color: colors.accent.withValues(alpha: 0.25),
                  ),
                ),
                child: Icon(
                  TablerIcons.users,
                  color: colors.accent,
                  size: 20.sp,
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: AppText(
                  text: AppStrings.maxParticipants.tr(),
                  color: colors.ink,
                  fontSize: 15.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              PlaySpotStatusPill(
                label: '$remainingSeats ${AppStrings.remainingSeats.tr()}',
                foregroundColor: remainingSeats > 0
                    ? colors.success
                    : colors.danger,
                backgroundColor: remainingSeats > 0
                    ? colors.successSoft
                    : colors.dangerSoft,
                fontSize: 11,
              ),
            ],
          ),
          SizedBox(height: 16.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              AppText(
                text: AppStrings.maxParticipants.tr(),
                color: colors.inkSecondary,
                fontSize: 12.sp,
              ),
              AppText(
                text:
                    '${tournament.registeredParticipantsCount} / ${tournament.bracketSize}',
                color: colors.ink,
                fontWeight: FontWeight.bold,
                fontSize: 13.sp,
              ),
            ],
          ),
          SizedBox(height: 8.h),
          ClipRRect(
            borderRadius: BorderRadius.circular(999.r),
            child: LinearProgressIndicator(
              value: fillPercentage,
              minHeight: 6.h,
              backgroundColor: colors.surfaceSubtle,
              valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
            ),
          ),
          if (tournament.registrationClosesAt != null ||
              tournament.checkInOpensAt != null) ...[
            SizedBox(height: 16.h),
            Divider(color: colors.border, height: 1),
            SizedBox(height: 12.h),
          ],
          if (tournament.registrationClosesAt case final closesAt?) ...[
            TournamentInfoTile(
              icon: TablerIcons.clock,
              label: AppStrings.registrationClosesAt.tr(),
              value: DateFormat('yyyy-MM-dd HH:mm').format(closesAt),
            ),
            SizedBox(height: 10.h),
          ],
          if (tournament.checkInOpensAt case final checkInOpens?) ...[
            TournamentInfoTile(
              icon: TablerIcons.clock_play,
              label: AppStrings.checkInWindow.tr(),
              value: () {
                final closes = tournament.checkInClosesAt;
                final startText = DateFormat('HH:mm').format(checkInOpens);
                return closes != null
                    ? '$startText - ${DateFormat('HH:mm').format(closes)}'
                    : startText;
              }(),
            ),
          ],
        ],
      ),
    );
  }
}
