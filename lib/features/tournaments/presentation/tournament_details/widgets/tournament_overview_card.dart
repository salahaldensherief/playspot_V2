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

class TournamentOverviewCard extends StatelessWidget {
  final TournamentEntity tournament;

  const TournamentOverviewCard({super.key, required this.tournament});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final entryFeeText = tournament.entryFee > 0
        ? '${tournament.entryFee.toStringAsFixed(0)} ${AppStrings.egp.tr()}'
        : AppStrings.freeEntry.tr();

    final isPaid = tournament.entryFee > 0;
    final feeColor = isPaid ? colors.warning : colors.success;
    final feeSoft = isPaid ? colors.warningSoft : colors.successSoft;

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
                  TablerIcons.info_circle,
                  color: colors.accent,
                  size: 20.sp,
                ),
              ),
              SizedBox(width: 12.w),
              AppText(
                text: AppStrings.tournamentDetails.tr(),
                color: colors.ink,
                fontSize: 15.sp,
                fontWeight: FontWeight.bold,
              ),
            ],
          ),
          SizedBox(height: 16.h),
          TournamentInfoTile(
            icon: TablerIcons.device_gamepad,
            label: AppStrings.filterByGame.tr(),
            value: tournament.game,
          ),
          if (tournament.loungeName case final loungeName?) ...[
            SizedBox(height: 10.h),
            TournamentInfoTile(
              icon: TablerIcons.building,
              label: AppStrings.loungeVenue.tr(),
              value: loungeName,
            ),
          ],
          if (tournament.cityName case final cityName?) ...[
            SizedBox(height: 10.h),
            TournamentInfoTile(
              icon: TablerIcons.map_pin,
              label: AppStrings.city.tr(),
              value: cityName,
            ),
          ],
          if (tournament.startDate case final startDate?) ...[
            SizedBox(height: 10.h),
            TournamentInfoTile(
              icon: TablerIcons.calendar_event,
              label: AppStrings.tournamentDate.tr(),
              value: DateFormat('yyyy-MM-dd HH:mm').format(startDate),
            ),
          ],
          SizedBox(height: 10.h),
          TournamentInfoTile(
            icon: TablerIcons.ticket,
            label: AppStrings.entryFee.tr(),
            value: entryFeeText,
            iconColor: feeColor,
            customValueWidget: PlaySpotStatusPill(
              label: entryFeeText,
              foregroundColor: feeColor,
              backgroundColor: feeSoft,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
