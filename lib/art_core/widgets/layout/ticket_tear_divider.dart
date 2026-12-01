import 'package:flutter/material.dart';

import '../../theme/play_spot_theme.dart';

/// Perforated ticket-stub tear divider with left/right semicircular notches.
/// Matches Screen 10 (My Vouchers & Rewards) on the PlaySpot Design Board.
class TicketTearDivider extends StatelessWidget {
  final double horizontalBleed;

  const TicketTearDivider({super.key, this.horizontalBleed = 16});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return SizedBox(
      height: 18,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final dashCount = (constraints.maxWidth / 10).floor().clamp(8, 60);
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(
                  dashCount,
                  (_) => Container(
                    width: 5,
                    height: 1.4,
                    color: colors.borderStrong,
                  ),
                ),
              );
            },
          ),
          PositionedDirectional(
            start: -horizontalBleed - 8,
            child: Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: colors.canvas,
                shape: BoxShape.circle,
                border: Border.all(color: colors.border),
              ),
            ),
          ),
          PositionedDirectional(
            end: -horizontalBleed - 8,
            child: Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: colors.canvas,
                shape: BoxShape.circle,
                border: Border.all(color: colors.border),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
