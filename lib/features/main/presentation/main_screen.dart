import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'dart:async';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/utils/app_logger.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/notifications/game_hud_toast.dart';
import 'package:playspot/features/home/presentation/home_cubit.dart';
import 'package:playspot/features/home/presentation/home_screen.dart';
import 'package:playspot/features/profile/presentation/profile/profile_cubit.dart';
import 'package:playspot/features/profile/presentation/profile/profile_state.dart';
import 'package:playspot/features/profile/presentation/profile/profile_screen.dart';
import 'package:playspot/features/my_bookings/presentation/my_bookings_screen.dart';

import '../../../art_core/presentation/locale_cubit.dart';
import '../../../art_core/router/router_keys.dart';
import '../../../art_core/widgets/layout/app_bottom_sheet.dart';
import '../../../core/notifications/notification_router.dart';
import '../../../core/notifications/push_notification_service.dart';
import '../../active_session/presentation/active_session_cubit.dart';
import '../../active_session/presentation/active_session_state.dart';
import '../../active_session/presentation/widgets/lounge_review_bottom_sheet.dart';
import '../../notifications/presentation/notifications_cubit.dart';
import '../../notifications/presentation/notifications_state.dart';
import '../../my_bookings/presentation/my_bookings_cubit.dart';
import '../../app_status/domain/entities/app_status_type.dart';
import '../../app_status/presentation/cubit/app_status_cubit.dart';
import '../../app_status/presentation/cubit/app_status_state.dart';
import '../../app_status/presentation/widgets/maintenance_banner.dart';

class MainScreen extends StatefulWidget {
  final int initialIndex;
  const MainScreen({super.key, this.initialIndex = 0});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> with WidgetsBindingObserver {
  late int _selectedIndex;
  int? _previousPointsBalance;

  final Map<int, DateTime> _lastRefreshTime = {};
  final Map<int, bool> _hasPendingRefresh = {};
  final Map<int, Timer?> _pendingRefreshTimers = {};

  static const Duration _refreshThreshold = Duration(seconds: 10);
  static const Duration _floorWindow = Duration(milliseconds: 1500);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _selectedIndex = widget.initialIndex;
    _previousPointsBalance = context.read<ProfileCubit>().state.pointsBalance;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final lang = context.locale.languageCode;
      // N-04: Sync profiles.language once after auth if it differs from current locale
      unawaited(context.read<LocaleCubit>().syncProfileLanguageIfNeeded());
      // N-07: Load server unread count and start realtime subscription at shell start
      unawaited(
        context.read<NotificationsCubit>().initializeUnreadAndRealtime(lang),
      );
      // N-16: Replay any notification tap that was deferred while signing in
      NotificationRouter.handlePending();
      if (_selectedIndex == 0) {
        context.read<ActiveSessionCubit>().loadActiveSession();
      } else {
        _refreshModuleData(_selectedIndex);
      }
      _lastRefreshTime[_selectedIndex] = DateTime.now();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // N-20: Re-attempt FCM token sync on foreground resume if APNs was slow at launch
      unawaited(PushNotificationService.instance.retryTokenSyncIfNeeded());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final timer in _pendingRefreshTimers.values) {
      timer?.cancel();
    }
    AppLogger.debug(
      "CLEAN_UP: MainScreen and Home branch disposed successfully.",
    );
    super.dispose();
  }

  void _onItemTapped(int index, {bool force = false}) {
    final now = DateTime.now();
    final lastRefresh = _lastRefreshTime[index];

    // 1.5s Floor Window: If triggered within 1.5s floor, queue a single pending refresh
    if (lastRefresh != null) {
      final elapsed = now.difference(lastRefresh);
      if (elapsed < _floorWindow) {
        if (!(_hasPendingRefresh[index] ?? false)) {
          _hasPendingRefresh[index] = true;
          final remainingFloor = _floorWindow - elapsed;

          _pendingRefreshTimers[index]?.cancel();
          _pendingRefreshTimers[index] = Timer(remainingFloor, () {
            if (mounted) {
              _hasPendingRefresh[index] = false;
              _onItemTapped(index, force: true);
            }
          });
        }

        if (_selectedIndex != index) {
          setState(() => _selectedIndex = index);
        }
        return;
      }
    }

    final bool isStale =
        lastRefresh == null || now.difference(lastRefresh) > _refreshThreshold;

    if (force || isStale) {
      _lastRefreshTime[index] = now;
      _refreshModuleData(index, force: force);
    }

    if (_selectedIndex != index) {
      setState(() => _selectedIndex = index);
    }
  }

  void _refreshModuleData(int index, {bool force = false}) {
    AppLogger.debug(
      "AUTO_REFRESH: Refreshing data for module index $index (force=$force)",
    );
    try {
      switch (index) {
        case 0:
          context.read<HomeCubit>().refreshHome();
          break;
        case 1:
          context.read<MyBookingsCubit>().refreshBookingsIfStale(force: force);
          break;
        case 2:
          context.read<ProfileCubit>().getUserData();
          break;
      }
      // Always refresh active session check
      context.read<ActiveSessionCubit>().loadActiveSession();
    } catch (e) {
      AppLogger.debug("AUTO_REFRESH_ERROR: $e");
    }
  }

  @override
  void didUpdateWidget(covariant MainScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialIndex != oldWidget.initialIndex) {
      // 🚀 تحديث إجباري لو جاي من نافيجيشن خارجي (زي بعد الحجز)
      _onItemTapped(widget.initialIndex, force: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    context.watch<LocaleCubit>();
    final screens = [
      HomeScreen(isActive: _selectedIndex == 0),
      const MyBookingsScreen(isTab: true),
      const ProfileScreen(),
    ];

    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final double navBarBottom = !kIsWeb && Platform.isAndroid
        ? (bottomPadding > 0 ? bottomPadding + 10.h : 20.h)
        : 30.h;

    return MultiBlocListener(
      listeners: [
        BlocListener<LocaleCubit, Locale>(
          listenWhen: (previous, current) => previous != current,
          listener: (context, locale) {
            _refreshModuleData(_selectedIndex, force: true);
          },
        ),
        BlocListener<ActiveSessionCubit, ActiveSessionState>(
          listenWhen: (prev, curr) =>
              prev.status != ActiveSessionStatus.loaded &&
              curr.status == ActiveSessionStatus.loaded &&
              curr.session != null,
          listener: (context, state) {
            try {
              context.pushNamed(RouterKeys.activeSession);
            } catch (e) {
              AppLogger.debug('Active session navigation skipped: $e');
            }
          },
        ),
        BlocListener<ActiveSessionCubit, ActiveSessionState>(
          listenWhen: (prev, curr) =>
              prev.pendingReviewSession != curr.pendingReviewSession &&
              curr.pendingReviewSession != null,
          listener: (context, state) {
            final session = state.pendingReviewSession;
            if (session == null) return;
            final cubit = context.read<ActiveSessionCubit>();
            AppBottomSheet.show(
              context: context,
              enableDrag: false,
              isDismissible: false,
              child: LoungeReviewBottomSheet(
                loungeName: session.loungeName.isNotEmpty
                    ? session.loungeName
                    : session.roomName,
                onSubmit: (rating, comment) => cubit.submitReview(
                  rating: rating,
                  comment: comment,
                  reviewSession: session,
                ),
              ),
            ).whenComplete(() => cubit.releaseReviewPrompt(session.bookingId));
          },
        ),
        BlocListener<NotificationsCubit, NotificationsState>(
          listenWhen: (prev, curr) =>
              prev.pendingActiveSessionKey != curr.pendingActiveSessionKey &&
              curr.pendingActiveSessionKey != null,
          listener: (context, state) {
            context
                .read<NotificationsCubit>()
                .clearPendingActiveSessionNavigation();
            context.pushNamed(RouterKeys.activeSession);
          },
        ),
        BlocListener<ProfileCubit, ProfileState>(
          listenWhen: (prev, curr) => curr.pointsBalance != prev.pointsBalance,
          listener: (context, state) {
            final prev = _previousPointsBalance ?? state.pointsBalance;
            if (prev > 0 && state.pointsBalance > prev) {
              final gainedPoints = state.pointsBalance - prev;
              GameHudToast.show(
                context,
                AppStrings.pointsEarnedToast.tr(
                  args: [
                    gainedPoints.toString(),
                    state.pointsBalance.toString(),
                  ],
                ),
                type: ToastType.success,
              );
            }
            _previousPointsBalance = state.pointsBalance;
          },
        ),
      ],
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Column(
          children: [
            BlocBuilder<AppStatusCubit, AppStatusState>(
              buildWhen: (previous, current) =>
                  previous.statusType != current.statusType ||
                  previous.statusEntity != current.statusEntity,
              builder: (context, appStatusState) {
                if (appStatusState.statusType !=
                    AppStatusType.maintenanceRestricted) {
                  return const SizedBox.shrink();
                }

                return MaintenanceBanner(
                  customMessage:
                      appStatusState.statusEntity?.maintenanceMessage,
                );
              },
            ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: IndexedStack(
                      index: _selectedIndex,
                      children: screens,
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: IgnorePointer(
                      child: Container(
                        height: 84.h,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              PlaySpotColors.of(
                                context,
                              ).canvas.withValues(alpha: 0.0),
                              PlaySpotColors.of(
                                context,
                              ).canvas.withValues(alpha: 0.92),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: navBarBottom,
                    child: RepaintBoundary(child: _buildGlassNavBar()),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGlassNavBar() {
    final colors = PlaySpotColors.of(context);
    final isDark = colors.isDark;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 336),
        child: Container(
          margin: EdgeInsets.symmetric(horizontal: 24.w),
          height:
              58.h +
              12.h * (MediaQuery.textScalerOf(context).scale(1) - 1).clamp(0, 2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            boxShadow: isDark
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.48),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ]
                : [
                    BoxShadow(
                      color: const Color(0xFF0F172A).withValues(alpha: 0.09),
                      blurRadius: 22,
                      offset: const Offset(0, 8),
                    ),
                    BoxShadow(
                      color: const Color(0xFF0F172A).withValues(alpha: 0.03),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                padding: EdgeInsets.all(5.w),
                decoration: BoxDecoration(
                  color: colors.surface.withValues(alpha: isDark ? 0.92 : 0.96),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: colors.borderStrong.withValues(
                      alpha: isDark ? 0.7 : 0.85,
                    ),
                    width: 1.0,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildNavItem(0, TablerIcons.home, AppStrings.home.tr()),
                    _buildNavItem(
                      1,
                      TablerIcons.calendar,
                      AppStrings.bookings.tr(),
                    ),
                    _buildNavItem(
                      2,
                      TablerIcons.user,
                      AppStrings.profile.tr(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    final colors = PlaySpotColors.of(context);
    final isDark = colors.isDark;
    final bool isSelected = _selectedIndex == index;
    final activeBg = isDark
        ? colors.accent.withValues(alpha: 0.22)
        : colors.accentSoft;
    final activeFg = isDark ? colors.secondaryAccent : colors.accent;

    return Expanded(
      flex: isSelected ? 4 : 3,
      child: Semantics(
        button: true,
        selected: isSelected,
        label: label,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          hoverColor: Colors.transparent,
          focusColor: Colors.transparent,
          highlightColor: Colors.transparent,
          splashColor: colors.accent.withValues(alpha: 0.08),
          onTap: () => _onItemTapped(index),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            height: double.infinity,
            padding: EdgeInsets.symmetric(horizontal: 10.w),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              color: isSelected ? activeBg : Colors.transparent,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  color: isSelected ? activeFg : colors.inkMuted,
                  size: 19.sp,
                ),
                if (isSelected) ...[
                  SizedBox(width: 6.w),
                  Flexible(
                    child: AppText(
                      text: label,
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w700,
                      color: activeFg,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
