import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/art_core/theme/app_colors.dart';
import 'package:playspot/art_core/theme/app_sizes.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/art_core/widgets/time/app_clock.dart';
import 'package:playspot/core/utils/localized_duration_formatter.dart';
import 'package:playspot/features/active_session/presentation/active_session_cubit.dart';
import 'package:playspot/features/active_session/presentation/active_session_state.dart';

class ActiveSessionBanner extends StatefulWidget {
  const ActiveSessionBanner({super.key});

  @override
  State<ActiveSessionBanner> createState() => _ActiveSessionBannerState();
}

class _ActiveSessionBannerState extends State<ActiveSessionBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ActiveSessionCubit, ActiveSessionState>(
      buildWhen: (previous, current) =>
          previous.status != current.status ||
          previous.session?.bookingId != current.session?.bookingId ||
          previous.session?.startTime != current.session?.startTime ||
          previous.session?.endTime != current.session?.endTime ||
          previous.session?.isOpenTime != current.session?.isOpenTime ||
          previous.session?.loungeName != current.session?.loungeName ||
          previous.session?.deviceName != current.session?.deviceName,
      builder: (context, state) {
        if (state.status != ActiveSessionStatus.loaded ||
            state.session == null) {
          return const SizedBox.shrink();
        }

        final session = state.session!;
        final colors = PlaySpotColors.of(context);

        return Padding(
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
          child: GestureDetector(
            onTap: () => context.pushNamed(RouterKeys.activeSession),
            child: Container(
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                gradient: colors.isDark
                    ? LinearGradient(
                        colors: [
                          AppColors.neonBlue.withValues(alpha: 0.15),
                          AppColors.cardBackground,
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : colors.primaryGradient,
                borderRadius: BorderRadius.circular(AppSizes.r16),
                border: Border.all(
                  color: colors.isDark
                      ? AppColors.neonBlue.withValues(alpha: 0.4)
                      : colors.accent.withValues(alpha: 0.25),
                  width: 1.5,
                ),
                boxShadow: colors.isDark
                    ? [
                        BoxShadow(
                          color: AppColors.neonBlue.withValues(alpha: 0.1),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : colors.accentButtonShadow,
              ),
              child: AppClock(
                child: Row(
                  children: [
                    // Isolated Ticking Progress Arc
                    _SessionCircularProgress(
                      startTime: session.startTime,
                      endTime: session.endTime,
                      isOpenTime: session.isOpenTime,
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              AnimatedBuilder(
                                animation: _pulseController,
                                builder: (context, child) {
                                  final scale =
                                      1.0 + (_pulseController.value * 0.4);
                                  final opacity =
                                      1.0 - (_pulseController.value * 0.6);
                                  return Container(
                                    width: 8.w,
                                    height: 8.h,
                                    decoration: BoxDecoration(
                                      color: Colors.greenAccent.withValues(
                                        alpha: opacity,
                                      ),
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.greenAccent.withValues(
                                            alpha: opacity * 0.8,
                                          ),
                                          blurRadius: 6 * scale,
                                          spreadRadius: 2 * scale,
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                              SizedBox(width: 6.w),
                              AppText(
                                text: AppStrings.liveNow.tr(),
                                fontSize: 10.sp,
                                fontWeight: FontWeight.bold,
                                color: Colors.greenAccent,
                              ),
                            ],
                          ),
                          SizedBox(height: 4.h),
                          AppText(
                            text:
                                '${session.loungeName} - ${session.deviceName}',
                            fontSize: 13.sp,
                            fontWeight: FontWeight.bold,
                            color: AppColors.white,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          SizedBox(height: 2.h),
                          // Isolated Ticking Text Subtree
                          _SessionCountdownText(
                            startTime: session.startTime,
                            endTime: session.endTime,
                            isOpenTime: session.isOpenTime,
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 12.w,
                        vertical: 8.h,
                      ),
                      decoration: BoxDecoration(
                        color: colors.isDark
                            ? AppColors.neonBlue
                            : Colors.white,
                        borderRadius: BorderRadius.circular(AppSizes.r8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AppText(
                            text: AppStrings.joinNow.tr(),
                            fontSize: 12.sp,
                            fontWeight: FontWeight.bold,
                            color: colors.isDark
                                ? AppColors.black
                                : colors.accent,
                          ),
                          SizedBox(width: 4.w),
                          Icon(
                            context.locale.languageCode == 'ar'
                                ? TablerIcons.arrow_left
                                : TablerIcons.arrow_right,
                            color: colors.isDark
                                ? AppColors.black
                                : colors.accent,
                            size: 14.sp,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SessionCountdownText extends StatelessWidget {
  final DateTime startTime;
  final DateTime endTime;
  final bool isOpenTime;

  const _SessionCountdownText({
    required this.startTime,
    required this.endTime,
    required this.isOpenTime,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final subtleTextColor = colors.isDark
        ? AppColors.textSecondary
        : Colors.white.withValues(alpha: 0.85);
    return AppClockBuilder(
      builder: (context, now, child) {
        if (isOpenTime) {
          final elapsed = now.difference(startTime);
          return AppText(
            text:
                '${AppStrings.openTimeElapsed.tr()} · ${LocalizedDurationFormatter.formatPlayDuration(elapsed.isNegative ? 0 : elapsed.inMinutes, isArabic: context.locale.languageCode == 'ar')}',
            fontSize: 11.sp,
            color: subtleTextColor,
          );
        }
        final remaining = endTime.difference(now);
        if (remaining.inSeconds <= 0) {
          return AppText(
            text: AppStrings.overtime.tr(),
            fontSize: 11.sp,
            color: subtleTextColor,
          );
        }

        final isArabic = context.locale.languageCode == 'ar';
        final timeText = LocalizedDurationFormatter.formatRemainingTime(
          remaining,
          isArabic: isArabic,
        );

        return AppText(
          text: timeText,
          fontSize: 11.sp,
          color: subtleTextColor,
        );
      },
    );
  }
}

class _SessionCircularProgress extends StatelessWidget {
  final DateTime startTime;
  final DateTime endTime;
  final bool isOpenTime;

  const _SessionCircularProgress({
    required this.startTime,
    required this.endTime,
    required this.isOpenTime,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final ringColor = colors.isDark ? AppColors.neonBlue : Colors.white;
    final icon = Center(
      child: Icon(
        TablerIcons.device_gamepad_2,
        color: ringColor,
        size: 22.sp,
      ),
    );
    if (isOpenTime) return SizedBox(width: 48.w, height: 48.h, child: icon);
    return AppClockBuilder(
      builder: (context, now, child) {
        final totalDuration = endTime.difference(startTime).inSeconds;
        final remainingSeconds = endTime.difference(now).inSeconds;
        final progress = totalDuration > 0
            ? (remainingSeconds / totalDuration).clamp(0.0, 1.0)
            : 0.0;

        return SizedBox(
          width: 48.w,
          height: 48.h,
          child: CustomPaint(
            painter: _CircularProgressPainter(
              progress: progress,
              progressColor: ringColor,
              backgroundColor: ringColor.withValues(alpha: 0.22),
              strokeWidth: 3.0,
            ),
            child: child,
          ),
        );
      },
      child: icon,
    );
  }
}

class _CircularProgressPainter extends CustomPainter {
  final double progress;
  final Color progressColor;
  final Color backgroundColor;
  final double strokeWidth;

  _CircularProgressPainter({
    required this.progress,
    required this.progressColor,
    required this.backgroundColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    final backgroundPaint = Paint()
      ..color = backgroundColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final progressPaint = Paint()
      ..color = progressColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    // Draw background track
    canvas.drawCircle(center, radius, backgroundPaint);

    // Draw progress arc (-90 degrees start angle)
    const startAngle = -3.141592653589793 / 2;
    final sweepAngle = 2 * 3.141592653589793 * progress;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepAngle,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _CircularProgressPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.progressColor != progressColor ||
        oldDelegate.backgroundColor != backgroundColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
