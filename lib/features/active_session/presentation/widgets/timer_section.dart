import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../art_core/app_strings.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/time/app_clock.dart';
import '../active_session_cubit.dart';
import '../active_session_state.dart';
import 'timer_widget.dart';

class TimerSection extends StatelessWidget {
  const TimerSection({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return BlocBuilder<ActiveSessionCubit, ActiveSessionState>(
      buildWhen: (prev, curr) =>
          prev.session?.bookingId != curr.session?.bookingId ||
          prev.session?.endTime != curr.session?.endTime ||
          prev.session?.startTime != curr.session?.startTime ||
          prev.session?.isOpenTime != curr.session?.isOpenTime ||
          prev.session?.serverClockOffset != curr.session?.serverClockOffset,
      builder: (context, state) {
        final session = state.session;
        if (session == null) return const SizedBox.shrink();

        return RepaintBoundary(
          child: AppClockBuilder(
            builder: (context, deviceNow, child) {
              // S-04: Drive countdown from server_now_utc + elapsed local time.
              final now = session.serverNowAt(deviceNow);
              final currentStart = session.startTime;
              if (session.isOpenTime) {
                final elapsed = now.difference(currentStart);
                return TimerWidget(
                  remaining: elapsed.isNegative ? Duration.zero : elapsed,
                  progress: 1,
                  statusColor: colors.accent,
                  labelOverride: AppStrings.openTimeElapsed.tr().toUpperCase(),
                );
              }
              final currentEnd = session.endTime;
              final remaining = now.isBefore(currentStart)
                  ? currentStart.difference(now)
                  : currentEnd.difference(now);
              final hasStarted = !now.isBefore(currentStart);

              if (!hasStarted) {
                return TimerWidget(
                  remaining: remaining,
                  progress: 1.0,
                  statusColor: colors.accent,
                  labelOverride: AppStrings.startsIn.tr().toUpperCase(),
                );
              }

              final totalDuration = currentEnd.difference(currentStart);
              final progress = totalDuration.inSeconds > 0
                  ? remaining.inSeconds / totalDuration.inSeconds
                  : 0.0;

              Color statusColor = colors.success;
              if (now.isAfter(currentEnd)) {
                statusColor = colors.danger;
              } else if (currentEnd.difference(now).inMinutes <= 15) {
                statusColor = colors.warning;
              }

              return TimerWidget(
                remaining: remaining,
                progress: progress.clamp(0.0, 1.0),
                statusColor: statusColor,
              );
            },
          ),
        );
      },
    );
  }
}
