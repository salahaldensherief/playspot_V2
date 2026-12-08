import 'package:playspot/art_core/widgets/images/app_images.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/presentation/locale_cubit.dart';
import 'package:playspot/art_core/theme/play_spot_icons.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/utils/extensions/spacing_extensions.dart';
import 'package:playspot/art_core/widgets/layout/app_loader.dart';
import 'package:playspot/art_core/widgets/svg_icon/play_spot_svg_icon.dart';

import '../../../../art_core/widgets/text/app_text.dart';
import '../../../../art_core/widgets/time/app_clock.dart';
import '../../../tournaments/domain/entities/tournament_entity.dart';

class TournamentPromoCard extends StatelessWidget {
  final TournamentEntity tournament;
  final bool isRegistered;
  final TournamentParticipantEntity? participant;
  final VoidCallback? onTap;

  const TournamentPromoCard({
    super.key,
    required this.tournament,
    this.isRegistered = false,
    this.participant,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    context.watch<LocaleCubit>();
    final colors = PlaySpotColors.of(context);
    final isArabic = context.locale.languageCode == 'ar';
    final title =
        (isArabic
                ? (tournament.titleAr ?? tournament.title)
                : (tournament.titleEn ?? tournament.title))
            .isNotEmpty
        ? (isArabic
              ? (tournament.titleAr ?? tournament.title)
              : (tournament.titleEn ?? tournament.title))
        : tournament.title;

    final targetDate =
        tournament.registrationClosesAt ??
        tournament.startDate ??
        DateTime.now().add(const Duration(days: 1));
    final imageUrl = tournament.imageUrl;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: 2.horizontalPadding,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20.r),
          gradient: const LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [Color(0xFF111827), Color(0xFF1E293B), Color(0xFF0F172A)],
          ),
          border: Border.all(color: const Color(0xFF242F45)),
          boxShadow: colors.cardShadow,
        ),
        child: Stack(
          children: [
            // Background Tournament Image or Metallic Gradient
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(19.r),
                child: imageUrl != null && imageUrl.isNotEmpty
                    ? AppImage(
                        borderRadius: 0,
                        urlImg: imageUrl,
                        fit: BoxFit.cover,
                        placeholderWidget: Container(
                          color: const Color(0xFF111827),
                          child: const Center(
                            child: AppLoader(size: 28, strokeWidth: 2),
                          ),
                        ),
                        errorWidget: const SizedBox.shrink(),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
            if (imageUrl != null && imageUrl.isNotEmpty)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(19.r),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.35),
                        Colors.black.withValues(alpha: 0.80),
                      ],
                    ),
                  ),
                ),
              ),
            PositionedDirectional(
              end: -10.w,
              bottom: -10.h,
              child: PlaySpotSvgIcon(
                PlaySpotIcons.trophy,
                size: 120.sp,
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 10.w,
                          vertical: 4.h,
                        ),
                        decoration: BoxDecoration(
                          color: colors.accent.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PlaySpotSvgIcon(
                              PlaySpotIcons.trophy,
                              size: 12.sp,
                              color: const Color(0xFFFBBF24),
                            ),
                            4.horizontalSpace,
                            AppText(
                              text: AppStrings.tournaments.tr(),
                              fontSize: 10.5.sp,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFFFBBF24),
                            ),
                          ],
                        ),
                      ),
                      if (participant case final p? when isRegistered)
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 10.w,
                            vertical: 4.h,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF10B981,
                            ).withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: AppText(
                            text: p.status.toLocalizedName(),
                            fontSize: 10.5.sp,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF34D399),
                          ),
                        ),
                    ],
                  ),
                  8.verticalSpace,
                  AppText(
                    text: title,
                    fontSize: 17.sp,
                    fontWeight: FontWeight.w800,
                    color: colors.onDarkSurface,
                    height: 1.2,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  6.verticalSpace,
                  Row(
                    children: [
                      if (isRegistered) ...[
                        Icon(
                          TablerIcons.clock,
                          size: 14.sp,
                          color: const Color(0xFF818CF8),
                        ),
                        4.horizontalSpace,
                        _TournamentCountdownTimer(targetDate: targetDate),
                        8.horizontalSpace,
                      ],
                      Expanded(
                        child: Row(
                          children: [
                            Icon(
                              TablerIcons.device_gamepad_2,
                              size: 14.sp,
                              color: colors.onDarkMuted,
                            ),
                            4.horizontalSpace,
                            Expanded(
                              child: AppText(
                                text: tournament.game,
                                fontSize: 11.5.sp,
                                fontWeight: FontWeight.w600,
                                color: colors.onDarkMuted,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TournamentCountdownTimer extends StatelessWidget {
  final DateTime targetDate;

  const _TournamentCountdownTimer({required this.targetDate});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return AppClockBuilder(
      builder: (context, now, child) {
        final difference = targetDate.difference(now);
        final timeLeft = difference.isNegative ? Duration.zero : difference;
        final hours = timeLeft.inHours;
        final minutes = timeLeft.inMinutes.remainder(60);
        final seconds = timeLeft.inSeconds.remainder(60);

        return Container(
          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(999),
          ),
          child: AppText(
            text:
                '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}',
            fontSize: 11.sp,
            fontWeight: FontWeight.w700,
            color: colors.onDarkSurface,
          ),
        );
      },
    );
  }
}
