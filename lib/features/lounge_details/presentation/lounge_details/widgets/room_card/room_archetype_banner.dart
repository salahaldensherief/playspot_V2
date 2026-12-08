import 'package:flutter/material.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'room_archetype.dart';

/// Distinct visual top header for Billiards tables (tournament felt-green),
/// Ping Pong tables (ITTF court-blue with net & paddle), and VIP suites
/// (warm champagne gold accent bar).
class RoomArchetypeBanner extends StatelessWidget {
  final RoomArchetype archetype;

  const RoomArchetypeBanner({super.key, required this.archetype});

  @override
  Widget build(BuildContext context) {
    final isDark = PlaySpotColors.of(context).isDark;
    return switch (archetype) {
      RoomArchetype.billiards => SizedBox(
        height: 54,
        width: double.infinity,
        child: CustomPaint(painter: _BilliardsTablePainter(isDark: isDark)),
      ),
      RoomArchetype.pingPong => SizedBox(
        height: 54,
        width: double.infinity,
        child: CustomPaint(painter: _PingPongCourtPainter(isDark: isDark)),
      ),
      RoomArchetype.vip => Container(
        height: 4,
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDark
                ? const [Color(0xFFF59E0B), Color(0xFFFBBF24)]
                : const [Color(0xFFB45309), Color(0xFFD97706)],
          ),
        ),
      ),
      RoomArchetype.pc || RoomArchetype.standard => const SizedBox.shrink(),
    };
  }
}

class _BilliardsTablePainter extends CustomPainter {
  final bool isDark;
  const _BilliardsTablePainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final railPaint = Paint()
      ..color = isDark ? const Color(0xFF064E3B) : const Color(0xFF065F46);
    final feltPaint = Paint()
      ..color = isDark ? const Color(0xFF065F46) : const Color(0xFF047857);
    final borderPaint = Paint()
      ..color = const Color(0xFF34D399).withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final pocketPaint = Paint()..color = const Color(0xFF022C22);

    canvas.drawRect(Offset.zero & size, railPaint);

    final feltRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(8, 8, size.width - 16, size.height - 16),
      const Radius.circular(6),
    );
    canvas.drawRRect(feltRect, feltPaint);
    canvas.drawRRect(feltRect, borderPaint);

    // 6 table pockets
    for (final pt in [
      const Offset(10, 10),
      Offset(size.width / 2, 8),
      Offset(size.width - 10, 10),
      Offset(10, size.height - 10),
      Offset(size.width / 2, size.height - 8),
      Offset(size.width - 10, size.height - 10),
    ]) {
      canvas.drawCircle(pt, 4.2, pocketPaint);
    }

    // Subtle baulk line
    final linePaint = Paint()
      ..color = const Color(0xFFA7F3D0).withValues(alpha: 0.22)
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(size.width * 0.24, 10),
      Offset(size.width * 0.24, size.height - 10),
      linePaint,
    );

    // Cue stick & billiard balls on trailing side
    final cy = size.height / 2;
    final rx = size.width - 56;
    final cuePaint = Paint()
      ..color = const Color(0xFFFDE68A)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(rx - 72, cy + 11),
      Offset(rx - 32, cy + 2),
      cuePaint,
    );

    // Cue ball (white)
    canvas.drawCircle(Offset(rx - 24, cy), 5.2, Paint()..color = Colors.white);
    // Colored object balls
    canvas.drawCircle(
      Offset(rx - 10, cy - 7),
      5.2,
      Paint()..color = const Color(0xFFF59E0B),
    );
    canvas.drawCircle(
      Offset(rx - 10, cy + 7),
      5.2,
      Paint()..color = const Color(0xFFEF4444),
    );
    // 8-ball
    canvas.drawCircle(
      Offset(rx + 6, cy),
      7.2,
      Paint()..color = const Color(0xFF111827),
    );
    canvas.drawCircle(
      Offset(rx + 6, cy),
      7.2,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    canvas.drawCircle(Offset(rx + 6, cy), 3.0, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _BilliardsTablePainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

class _PingPongCourtPainter extends CustomPainter {
  final bool isDark;
  const _PingPongCourtPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final outerPaint = Paint()
      ..color = isDark ? const Color(0xFF0C4A6E) : const Color(0xFF0369A1);
    final courtPaint = Paint()
      ..color = isDark ? const Color(0xFF0369A1) : const Color(0xFF0284C7);
    final whiteStroke = Paint()
      ..color = Colors.white.withValues(alpha: 0.78)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    canvas.drawRect(Offset.zero & size, outerPaint);

    final courtRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(8, 8, size.width - 16, size.height - 16),
      const Radius.circular(4),
    );
    canvas.drawRRect(courtRect, courtPaint);
    canvas.drawRRect(courtRect, whiteStroke);

    // Horizontal center service line
    final midLine = Paint()
      ..color = Colors.white.withValues(alpha: 0.42)
      ..strokeWidth = 1.1;
    canvas.drawLine(
      Offset(8, size.height / 2),
      Offset(size.width - 8, size.height / 2),
      midLine,
    );

    // Vertical dashed center net
    final netPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    final midX = size.width / 2;
    for (double y = 5; y < size.height - 5; y += 6) {
      canvas.drawLine(Offset(midX, y), Offset(midX, y + 3), netPaint);
    }

    // Red ping-pong paddle + orange ball on trailing side
    final cy = size.height / 2;
    final px = size.width - 52;
    // Handle
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(px - 2.5, cy + 7, 5, 11),
        const Radius.circular(2),
      ),
      Paint()..color = const Color(0xFFFDE68A),
    );
    // Rubber head
    canvas.drawCircle(
      Offset(px, cy - 1),
      9.5,
      Paint()..color = const Color(0xFFDC2626),
    );
    canvas.drawCircle(
      Offset(px, cy - 1),
      9.5,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    // Orange ping-pong ball
    canvas.drawCircle(
      Offset(px - 24, cy - 6),
      4.5,
      Paint()..color = const Color(0xFFFB923C),
    );
    canvas.drawCircle(
      Offset(px - 24, cy - 6),
      4.5,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );
  }

  @override
  bool shouldRepaint(covariant _PingPongCourtPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}
