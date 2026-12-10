import 'package:flutter/material.dart';

/// Target motion tokens and OS reduce-motion helpers.
///
/// All UI transition durations are capped at [maxDuration] (200 ms) and collapse
/// to [Duration.zero] when the OS reduce-motion accessibility setting is active.
abstract final class AppMotionTokens {
  /// Hard ceiling for UI transition animations.
  static const Duration maxDuration = Duration(milliseconds: 200);

  /// Zero-duration token (switch `transition: none` on the board, and reduced-motion fallback).
  static const Duration instant = Duration.zero;

  /// Fast micro-interaction transition (100 ms).
  static const Duration fast = Duration(milliseconds: 100);

  /// Standard UI state transition (150 ms).
  static const Duration standard = Duration(milliseconds: 150);

  /// Emphasized UI transition at the 200 ms ceiling.
  static const Duration emphasized = Duration(milliseconds: 200);

  /// Board token: `transition: none` on the switch — Scope: MOBILE.
  static const Duration switchTransition = instant;

  /// Board token: `skeleton.shimmer` (`1.4s linear infinite`, background-position `200%`)
  /// — Scope: MOBILE. Continuous loading shimmer; disabled when reduced motion is enabled.
  static const Duration skeletonShimmerPeriod = Duration(milliseconds: 1400);
  static const double skeletonShimmerBackgroundWidthFactor = 2.0;

  // ─── Motion Curves ───────────────────────────────────────────────────────
  static const Curve standardCurve = Curves.easeOutCubic;
  static const Curve decelerateCurve = Curves.easeOut;
  static const Curve accelerateCurve = Curves.easeIn;
  static const Curve linearCurve = Curves.linear;

  /// Returns whether OS reduce-motion (`disableAnimations`) is active.
  static bool shouldReduceMotion(BuildContext context) {
    final mediaQuerySetting = MediaQuery.maybeDisableAnimationsOf(context);
    if (mediaQuerySetting != null) {
      return mediaQuerySetting;
    }
    return WidgetsBinding
        .instance
        .platformDispatcher
        .accessibilityFeatures
        .disableAnimations;
  }

  /// Resolves a UI animation [duration], returning [Duration.zero] under
  /// reduce-motion and clamping all non-zero UI durations to [maxDuration].
  static Duration resolveDuration(BuildContext context, Duration duration) {
    if (shouldReduceMotion(context) || duration <= Duration.zero) {
      return Duration.zero;
    }
    return duration > maxDuration ? maxDuration : duration;
  }

  /// Resolves an animation [curve], collapsing to [Curves.linear] under reduce-motion.
  static Curve resolveCurve(BuildContext context, Curve curve) {
    return shouldReduceMotion(context) ? Curves.linear : curve;
  }

  /// Whether continuous loading shimmers should animate for [context].
  static bool shouldAnimateShimmer(BuildContext context) =>
      !shouldReduceMotion(context);
}
