import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../../art_core/app_strings.dart';
import '../../../../../art_core/theme/play_spot_icons.dart';
import '../../../../../art_core/theme/play_spot_theme.dart';
import '../../../../../art_core/widgets/cards/play_spot_surface_card.dart';
import '../../../../../art_core/widgets/svg_icon/play_spot_svg_icon.dart';
import '../../../../../art_core/widgets/text/app_text.dart';
import '../../../domain/entities/tournament_entity.dart';

class TournamentRulesCard extends StatelessWidget {
  final TournamentEntity tournament;

  const TournamentRulesCard({super.key, required this.tournament});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final rawRules = tournament.rules;
    final rulesText = rawRules != null && rawRules.isNotEmpty
        ? rawRules
        : (tournament.description ?? AppStrings.noRulesProvided.tr());

    final lines = rulesText
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    return PlaySpotSurfaceCard(
      padding: EdgeInsets.all(16.w),
      borderRadius: 16,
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
                child: PlaySpotSvgIcon(
                  PlaySpotIcons.shieldVerified,
                  size: 22.sp,
                ),
              ),
              SizedBox(width: 12.w),
              AppText(
                text: AppStrings.tournamentRules.tr(),
                color: colors.ink,
                fontSize: 16.sp,
                fontWeight: FontWeight.bold,
              ),
            ],
          ),
          SizedBox(height: 16.h),
          if (lines.length > 1)
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: lines.length,
              separatorBuilder: (context, index) => SizedBox(height: 10.h),
              itemBuilder: (context, index) {
                final lineText = lines[index].replaceFirst(
                  RegExp(r'^\d+[.\-)]\s*'),
                  '',
                );
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 24.w,
                      height: 24.w,
                      decoration: BoxDecoration(
                        color: colors.accentSoft,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: colors.accent.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Center(
                        child: AppText(
                          text: '${index + 1}',
                          color: colors.accent,
                          fontSize: 11.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(top: 2.h),
                        child: AppText(
                          text: lineText,
                          color: colors.inkSecondary,
                          fontSize: 13.sp,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                );
              },
            )
          else
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: colors.surfaceSunken,
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(color: colors.border),
              ),
              child: AppText(
                text: rulesText,
                color: colors.inkSecondary,
                fontSize: 14.sp,
                height: 1.5,
              ),
            ),
        ],
      ),
    );
  }
}
