import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/presentation/locale_cubit.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/art_core/widgets/buttons/back_button_widget.dart';
import 'package:playspot/art_core/widgets/layout/safe_bottom_spacer.dart';
import 'package:playspot/art_core/widgets/layout/app_refresh_indicator.dart';
import 'package:playspot/art_core/widgets/layout/app_loader.dart';
import 'package:playspot/art_core/widgets/notifications/game_hud_toast.dart';
import 'package:playspot/features/my_bookings/presentation/widgets/booking_card.dart';
import 'package:playspot/features/my_bookings/presentation/widgets/cancel_booking_reason_dialog.dart';
import '../../../../art_core/app_strings.dart';
import '../../../../art_core/theme/app_sizes.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/text/app_text.dart';
import '../../../../art_core/widgets/text/font_manager.dart';
import '../../../../art_core/widgets/layout/app_state_view.dart';
import 'my_bookings_cubit.dart';
import 'my_bookings_state.dart';

class MyBookingsScreen extends StatefulWidget {
  final bool isTab;
  final String? highlightedBookingId;
  final int? initialTabIndex;

  const MyBookingsScreen({
    super.key,
    this.isTab = false,
    this.highlightedBookingId,
    this.initialTabIndex,
  });

  @override
  State<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final Map<String, GlobalKey> _cardKeys = {};
  bool _hasHighlighted = false;
  bool _hasNotifiedMissingTarget = false;
  String? _previousCancellingId;

  @override
  void initState() {
    super.initState();
    final requestedTab = widget.initialTabIndex;
    final initIdx =
        (requestedTab != null && requestedTab >= 0 && requestedTab <= 2)
        ? requestedTab
        : 0;
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: initIdx,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<MyBookingsCubit>().refreshBookingsIfStale();
        final state = context.read<MyBookingsCubit>().state;
        _checkAndHighlightBooking(state);
      }
    });
  }

  @override
  void didUpdateWidget(covariant MyBookingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.highlightedBookingId != oldWidget.highlightedBookingId ||
        widget.initialTabIndex != oldWidget.initialTabIndex) {
      _hasHighlighted = false;
      _hasNotifiedMissingTarget = false;
      final requestedTab = widget.initialTabIndex;
      if (requestedTab != null &&
          requestedTab >= 0 &&
          requestedTab <= 2 &&
          _tabController.index != requestedTab) {
        _tabController.animateTo(requestedTab);
      }
      final state = context.read<MyBookingsCubit>().state;
      _checkAndHighlightBooking(state);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _checkAndHighlightBooking(MyBookingsState state) {
    final targetId = widget.highlightedBookingId;

    int targetTabIndex = -1;
    if (targetId != null && targetId.isNotEmpty) {
      if (state.cancelledBookings.any((b) => b.id == targetId)) {
        targetTabIndex = 2;
      } else if (state.pastBookings.any((b) => b.id == targetId)) {
        targetTabIndex = 1;
      } else if (state.upcomingBookings.any((b) => b.id == targetId)) {
        targetTabIndex = 0;
      } else if (state.status == MyBookingsStatus.success &&
          !_hasNotifiedMissingTarget) {
        _hasNotifiedMissingTarget = true;
        GameHudToast.show(
          context,
          AppStrings.notificationTargetUnavailable.tr(),
          type: ToastType.info,
        );
      }
    }

    final requestedTab = widget.initialTabIndex;
    if (targetTabIndex == -1 &&
        requestedTab != null &&
        requestedTab >= 0 &&
        requestedTab <= 2) {
      targetTabIndex = requestedTab;
    }

    if (targetTabIndex != -1 && !_hasHighlighted) {
      _hasHighlighted = true;
      if (_tabController.index != targetTabIndex) {
        _tabController.animateTo(targetTabIndex);
      }

      if (targetId != null && targetId.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final key =
              _cardKeys['${_tabController.index}_$targetId'] ??
              _cardKeys[targetId];
          final cardContext = key?.currentContext;
          if (cardContext != null) {
            Scrollable.ensureVisible(
              cardContext,
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeInOut,
              alignment: 0.3,
            );
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    context.watch<LocaleCubit>();
    return BlocConsumer<MyBookingsCubit, MyBookingsState>(
      listenWhen: (previous, current) =>
          previous.status != current.status ||
          previous.cancellingBookingId != current.cancellingBookingId ||
          previous.upcomingBookings != current.upcomingBookings ||
          previous.pastBookings != current.pastBookings ||
          previous.cancelledBookings != current.cancelledBookings,
      listener: (context, state) {
        _checkAndHighlightBooking(state);

        // Toast feedback on cancellation success / failure
        if (_previousCancellingId != null &&
            state.cancellingBookingId == null) {
          if (state.status == MyBookingsStatus.success) {
            GameHudToast.show(
              context,
              AppStrings.bookingCancelledSuccess.tr(),
              type: ToastType.success,
            );
          } else if (state.status == MyBookingsStatus.failure) {
            GameHudToast.show(
              context,
              state.errorMessage ?? AppStrings.somethingWentWrong.tr(),
              type: ToastType.error,
            );
          }
        }
        _previousCancellingId = state.cancellingBookingId;
      },
      buildWhen: (previous, current) =>
          previous.status != current.status ||
          previous.cancellingBookingId != current.cancellingBookingId ||
          previous.upcomingBookings != current.upcomingBookings ||
          previous.pastBookings != current.pastBookings ||
          previous.cancelledBookings != current.cancelledBookings,
      builder: (context, state) {
        final colors = PlaySpotColors.of(context);
        return Scaffold(
          backgroundColor: colors.canvas,
          appBar: AppBar(
            backgroundColor: colors.canvas,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            automaticallyImplyLeading: false,
            leading:
                (!widget.isTab || context.canPop() || Navigator.canPop(context))
                ? BackButtonWidget(
                    onPressed: () {
                      if (context.canPop() || Navigator.canPop(context)) {
                        context.pop();
                      } else {
                        context.goNamed(RouterKeys.home);
                      }
                    },
                  )
                : null,
            title: AppText(
              text: AppStrings.myBookings.tr(),
              fontSize: 19.sp,
              fontWeight: FontWeight.w800,
              color: colors.ink,
            ),
            bottom: PreferredSize(
              preferredSize: Size.fromHeight(54.h),
              child: Container(
                margin: EdgeInsets.fromLTRB(16.w, 4.h, 16.w, 8.h),
                padding: EdgeInsets.all(4.w),
                decoration: BoxDecoration(
                  color: colors.surfaceSunken,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: colors.border),
                ),
                child: TabBar(
                  controller: _tabController,
                  splashBorderRadius: BorderRadius.circular(999),
                  onTap: (index) {
                    HapticFeedback.selectionClick();
                  },
                  indicator: BoxDecoration(
                    color: colors.isDark ? colors.accent : colors.surface,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: colors.isDark ? const [] : colors.cardShadow,
                  ),
                  indicatorSize: TabBarIndicatorSize.tab,
                  dividerColor: Colors.transparent,
                  labelColor: colors.isDark ? colors.onAccent : colors.ink,
                  unselectedLabelColor: colors.inkSecondary,
                  labelStyle: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w700,
                    fontFamily: FontsManager.getFontFamily(context),
                  ),
                  unselectedLabelStyle: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w600,
                    fontFamily: FontsManager.getFontFamily(context),
                  ),
                  tabs: [
                    Tab(height: 36.h, text: AppStrings.upcoming.tr()),
                    Tab(height: 36.h, text: AppStrings.past.tr()),
                    Tab(height: 36.h, text: AppStrings.cancelled.tr()),
                  ],
                ),
              ),
            ),
          ),
          body: Builder(
            builder: (context) {
              if (state.status == MyBookingsStatus.loading &&
                  state.upcomingBookings.isEmpty &&
                  state.pastBookings.isEmpty &&
                  state.cancelledBookings.isEmpty) {
                return const AppLoader(size: 40);
              }

              if (state.status == MyBookingsStatus.failure &&
                  state.upcomingBookings.isEmpty &&
                  state.pastBookings.isEmpty &&
                  state.cancelledBookings.isEmpty) {
                return AppStateView.error(
                  title:
                      state.errorMessage ??
                      AppStrings.errorLoadingBookings.tr(),
                  onRetry: () => context
                      .read<MyBookingsCubit>()
                      .refreshBookingsIfStale(force: true),
                );
              }

              return TabBarView(
                controller: _tabController,
                children: [
                  _buildBookingsList(
                    context,
                    state.upcomingBookings,
                    AppStrings.noUpcomingBookings,
                    Icons.calendar_today_outlined,
                    isUpcomingTab: true,
                    cancellingBookingId: state.cancellingBookingId,
                  ),
                  _buildBookingsList(
                    context,
                    state.pastBookings,
                    AppStrings.noPastBookings,
                    Icons.history_rounded,
                    isUpcomingTab: false,
                    cancellingBookingId: state.cancellingBookingId,
                  ),
                  _buildBookingsList(
                    context,
                    state.cancelledBookings,
                    AppStrings.noCancelledBookings,
                    Icons.cancel_presentation_outlined,
                    isUpcomingTab: false,
                    cancellingBookingId: state.cancellingBookingId,
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildBookingsList(
    BuildContext context,
    List bookings,
    String emptyMessage,
    IconData emptyIcon, {
    required bool isUpcomingTab,
    String? cancellingBookingId,
  }) {
    return AppRefreshIndicator(
      onRefresh: () =>
          context.read<MyBookingsCubit>().refreshBookingsIfStale(force: true),
      child: bookings.isEmpty
          ? SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: SizedBox(
                height: 0.7.sh,
                child: AppStateView.empty(
                  title: emptyMessage,
                  icon: emptyIcon,
                  actionLabel: isUpcomingTab
                      ? AppStrings.exploreLoungesAndBook.tr()
                      : null,
                  onAction: isUpcomingTab
                      ? () => context.goNamed(RouterKeys.home)
                      : null,
                ),
              ),
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.all(AppSizes.screenPadding),
              itemCount: bookings.length + 1,
              separatorBuilder: (context, index) =>
                  SizedBox(height: AppSizes.s16),
              itemBuilder: (context, index) {
                if (index == bookings.length) {
                  return const SafeBottomSpacer(
                    extraPadding: 150,
                    androidOnly: false,
                  );
                }
                final booking = bookings[index];
                final isHighlighted = booking.id == widget.highlightedBookingId;
                final isCancelling = booking.id == cancellingBookingId;
                final cardKey = _cardKeys.putIfAbsent(
                  '${_tabController.index}_${booking.id}',
                  () => GlobalKey(),
                );

                return KeyedSubtree(
                  key: cardKey,
                  child: BookingCard(
                    booking: booking,
                    isHighlighted: isHighlighted,
                    isCancelling: isCancelling,
                    onCancel: () =>
                        _showCancelConfirmation(context, booking.id),
                  ),
                );
              },
            ),
    );
  }

  Future<void> _showCancelConfirmation(
    BuildContext context,
    String bookingId,
  ) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const CancelBookingReasonDialog(),
    );
    if (!context.mounted || reason == null) return;
    await context.read<MyBookingsCubit>().cancelBooking(bookingId, reason);
  }
}
