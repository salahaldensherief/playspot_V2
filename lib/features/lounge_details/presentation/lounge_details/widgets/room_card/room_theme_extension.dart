import 'package:flutter/material.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/features/lounge_details/data/models/room_model.dart';
import 'room_archetype.dart';

extension RoomThemeX on RoomModel {
  /// Classifies the room/table into a distinct visual archetype so VIP suites,
  /// Billiards tables, Ping Pong courts, PC stations, and Standard rooms look
  /// unmistakable at a glance.
  RoomArchetype get archetype {
    final haystack = [
      getDisplayTitle(false),
      nameAr,
      spaceType ?? '',
      ...activityNames,
    ].join(' ').toLowerCase();

    if (haystack.contains('billiard') ||
        haystack.contains('pool') ||
        haystack.contains('snooker') ||
        haystack.contains('بلياردو') ||
        haystack.contains('سنوكر')) {
      return RoomArchetype.billiards;
    }
    if (haystack.contains('ping pong') ||
        haystack.contains('ping-pong') ||
        haystack.contains('pingpong') ||
        haystack.contains('table tennis') ||
        haystack.contains('بينج') ||
        haystack.contains('تنس طاولة')) {
      return RoomArchetype.pingPong;
    }
    if (haystack.contains('pc ') ||
        haystack.contains(' pc') ||
        haystack.startsWith('pc') ||
        haystack.contains('esports') ||
        haystack.contains('rtx') ||
        haystack.contains('240hz') ||
        haystack.contains('كمبيوتر')) {
      return RoomArchetype.pc;
    }
    if (isVIP) return RoomArchetype.vip;
    return RoomArchetype.standard;
  }

  /// Theme-aware semantic accent for each room archetype (zero neon cyan).
  Color archetypeAccent(PlaySpotColors colors) {
    return switch (archetype) {
      RoomArchetype.vip =>
        colors.isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
      RoomArchetype.billiards =>
        colors.isDark ? const Color(0xFF34D399) : const Color(0xFF047857),
      RoomArchetype.pingPong =>
        colors.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
      RoomArchetype.pc =>
        colors.isDark ? const Color(0xFF60A5FA) : const Color(0xFF1E293B),
      RoomArchetype.standard => colors.accent,
    };
  }

  /// Soft surface tint for each room archetype's icon tile and badges.
  Color archetypeSoftBg(PlaySpotColors colors) {
    return switch (archetype) {
      RoomArchetype.vip =>
        colors.isDark ? const Color(0xFF451A03) : const Color(0xFFFEF3C7),
      RoomArchetype.billiards =>
        colors.isDark ? const Color(0xFF064E3B) : const Color(0xFFECFDF5),
      RoomArchetype.pingPong =>
        colors.isDark ? const Color(0xFF0C4A6E) : const Color(0xFFE0F2FE),
      RoomArchetype.pc => colors.surfaceSunken,
      RoomArchetype.standard => colors.accentSoft,
    };
  }

  Color get themeColor => archetypeAccent(PlaySpotColors.light);

  IconData get icon {
    return switch (archetype) {
      RoomArchetype.billiards => Icons.sports_bar_rounded,
      RoomArchetype.pingPong => Icons.sports_tennis_rounded,
      RoomArchetype.pc => Icons.monitor_rounded,
      RoomArchetype.vip => Icons.workspace_premium_rounded,
      RoomArchetype.standard =>
        isSimulator
            ? Icons.speed
            : isVR
            ? Icons.view_in_ar
            : isOpenArea
            ? Icons.monitor_rounded
            : Icons.meeting_room_rounded,
    };
  }
}
