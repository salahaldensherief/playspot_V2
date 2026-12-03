import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/router/app_router.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';

enum ToastType { success, error, warning, info }

class GameHudToast extends StatefulWidget {
  final String message;
  final ToastType type;
  final Duration duration;
  final VoidCallback onDismiss;

  const GameHudToast({
    super.key,
    required this.message,
    this.type = ToastType.info,
    this.duration = const Duration(seconds: 3),
    required this.onDismiss,
  });

  static void show(
    BuildContext? context,
    String message, {
    ToastType type = ToastType.info,
    Duration duration = const Duration(seconds: 3),
  }) {
    if (message.trim().isEmpty) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      OverlayState? overlayState = AppRouter.navigatorKey.currentState?.overlay;
      if (overlayState == null && context != null && context.mounted) {
        try {
          overlayState = Overlay.maybeOf(context);
        } catch (_) {
          overlayState = null;
        }
      }

      if (overlayState == null || !overlayState.mounted) return;

      late OverlayEntry overlayEntry;

      overlayEntry = OverlayEntry(
        builder: (ctx) => Positioned(
          top: MediaQuery.of(ctx).padding.top + 10.h,
          left: 20.w,
          right: 20.w,
          child: GameHudToast(
            message: message,
            type: type,
            duration: duration,
            onDismiss: () {
              if (overlayEntry.mounted) {
                overlayEntry.remove();
              }
            },
          ),
        ),
      );

      overlayState.insert(overlayEntry);
    });
  }

  @override
  State<GameHudToast> createState() => _GameHudToastState();
}

class _GameHudToastState extends State<GameHudToast>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<double> _slideAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );

    _fadeAnimation = CurvedAnimation(parent: _controller, curve: Curves.easeIn);
    _slideAnimation = Tween<double>(
      begin: -50,
      end: 0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));
    _scaleAnimation = Tween<double>(
      begin: 0.9,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));

    _controller.forward();

    Future.delayed(widget.duration, () {
      if (mounted) {
        _controller.reverse().then((value) => widget.onDismiss());
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Color _resolveStatusColor(PlaySpotColors colors) {
    switch (widget.type) {
      case ToastType.success:
        return colors.success;
      case ToastType.error:
        return colors.danger;
      case ToastType.warning:
        return colors.warning;
      case ToastType.info:
        return colors.isDark ? colors.secondaryAccent : colors.accent;
    }
  }

  IconData get _icon {
    switch (widget.type) {
      case ToastType.success:
        return Icons.sports_esports;
      case ToastType.error:
        return Icons.error_outline;
      case ToastType.warning:
        return Icons.warning_amber_rounded;
      case ToastType.info:
        return Icons.info_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final statusColor = _resolveStatusColor(colors);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, _slideAnimation.value),
          child: Transform.scale(
            scale: _scaleAnimation.value,
            child: Opacity(
              opacity: _fadeAnimation.value,
              child: Material(
                color: Colors.transparent,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16.r),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 16.w,
                        vertical: 12.h,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surface.withValues(
                          alpha: colors.isDark ? 0.92 : 0.96,
                        ),
                        borderRadius: BorderRadius.circular(16.r),
                        border: Border.all(
                          color: statusColor.withValues(alpha: 0.45),
                          width: 1.5,
                        ),
                        boxShadow: colors.cardShadow,
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: EdgeInsets.all(6.w),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.14),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              _icon,
                              color: statusColor,
                              size: 20.sp,
                            ),
                          ),
                          SizedBox(width: 12.w),
                          Expanded(
                            child: AppText(
                              text: widget.message,
                              color: colors.ink,
                              fontSize: 14.sp,
                              fontWeight: FontWeight.w600,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
