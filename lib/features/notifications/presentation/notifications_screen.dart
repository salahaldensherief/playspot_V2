import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/art_core/theme/app_colors.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/back_button_widget.dart';
import 'package:playspot/art_core/utils/extensions/spacing_extensions.dart';
import 'package:playspot/art_core/widgets/layout/safe_bottom_spacer.dart';
import 'package:playspot/art_core/widgets/layout/app_refresh_indicator.dart';
import 'package:playspot/art_core/widgets/layout/app_loader.dart';
import 'package:playspot/art_core/widgets/notifications/game_hud_toast.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import '../data/models/notification_model.dart';
import 'notifications_cubit.dart';
import 'notifications_state.dart';
import 'widgets/notification_item.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final lang = context.locale.languageCode;
        context.read<NotificationsCubit>().loadNotifications(lang);
      }
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.hasClients) {
      final maxScroll = _scrollController.position.maxScrollExtent;
      final currentScroll = _scrollController.position.pixels;
      if (maxScroll - currentScroll <= 200) {
        final lang = context.locale.languageCode;
        context.read<NotificationsCubit>().loadMoreNotifications(lang);
      }
    }
  }

  void _handleNotificationTap(NotificationModel notification) {
    context.read<NotificationsCubit>().markAsRead(notification.id);

    final data = notification.data ?? {};
    final type = notification.type;

    if (type == NotificationType.booking) {
      if (data['event'] == 'waitlist_available') {
        final loungeId = data['lounge_id']?.toString();
        if (loungeId != null && loungeId.isNotEmpty) {
          context.pushNamed(
            RouterKeys.loungeDetails,
            extra: {'loungeId': loungeId},
          );
        }
        return;
      }
      final bookingId = _extractBookingId(
        data,
        "${notification.body} ${notification.title}",
      );

      final textToCheck =
          "${notification.title} ${notification.body} ${data['type']} ${data['status']} ${data['action']}"
              .toLowerCase();
      final isCancelled =
          textToCheck.contains('cancel') ||
          textToCheck.contains('reject') ||
          textToCheck.contains('declin') ||
          textToCheck.contains('إلغاء') ||
          textToCheck.contains('ملغ') ||
          textToCheck.contains('رفض');

      final initialTab = isCancelled ? 2 : null;

      if (bookingId.isNotEmpty) {
        context.pushNamed(
          RouterKeys.bookingDetails,
          pathParameters: {'id': bookingId},
          extra: {'initialTab': initialTab},
        );
      } else {
        context.goNamed(
          RouterKeys.myBookings,
          extra: {'initialTab': initialTab},
        );
      }
    } else if (type == NotificationType.offer) {
      final promoCode = _extractPromoCode(data, notification.body);
      if (promoCode.isNotEmpty) {
        Clipboard.setData(ClipboardData(text: promoCode));
        GameHudToast.show(
          context,
          AppStrings.promoCodeCopied.tr(args: [promoCode]),
          type: ToastType.success,
        );
      }
      context.pushNamed(RouterKeys.myVouchers);
    } else if (type == NotificationType.loyalty) {
      context.goNamed(RouterKeys.redeemPoints);
    } else {
      context.goNamed(RouterKeys.myBookings);
    }
  }

  String _extractBookingId(Map<String, dynamic> data, String textFallback) {
    final possibleKeys = [
      'booking_id',
      'bookingId',
      'id',
      'target_id',
      'reference_id',
      'entity_id',
    ];
    for (final key in possibleKeys) {
      final val = data[key]?.toString().trim();
      if (val != null && val.isNotEmpty && val != 'null') {
        return val;
      }
    }
    final uuidMatch = RegExp(
      r'[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}',
    ).firstMatch(textFallback);
    if (uuidMatch != null) {
      return uuidMatch.group(0) ?? '';
    }
    return '';
  }

  String _extractPromoCode(Map<String, dynamic> data, String textFallback) {
    final possibleKeys = ['promo_code', 'code', 'promoCode', 'coupon'];
    for (final key in possibleKeys) {
      final val = data[key]?.toString().trim();
      if (val != null && val.isNotEmpty && val != 'null') {
        return val;
      }
    }
    final codeMatch = RegExp(r'[A-Z0-9]{5,10}').firstMatch(textFallback);
    if (codeMatch != null) {
      return codeMatch.group(0) ?? '';
    }
    return '';
  }

  Future<void> _onRefresh() async {
    final lang = context.locale.languageCode;
    await context.read<NotificationsCubit>().refreshNotifications(lang);
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Scaffold(
      backgroundColor: colors.canvas,
      body: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0.8, -0.8),
            radius: 1.5,
            colors: [
              colors.accent.withValues(alpha: 0.05),
              colors.canvas,
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _buildAppBar(context),
              Expanded(
                child: BlocListener<NotificationsCubit, NotificationsState>(
                  listenWhen: (previous, current) =>
                      previous.status != current.status &&
                      current.status == NotificationsStatus.error,
                  listener: (context, state) {
                    if (state.errorMessage != null &&
                        state.errorMessage!.isNotEmpty) {
                      GameHudToast.show(
                        context,
                        state.errorMessage!,
                        type: ToastType.error,
                      );
                    }
                  },
                  child: BlocBuilder<NotificationsCubit, NotificationsState>(
                    buildWhen: (previous, current) =>
                        previous.status != current.status ||
                        previous.notifications != current.notifications ||
                        previous.isLoadingMore != current.isLoadingMore ||
                        previous.hasMore != current.hasMore,
                    builder: (context, state) {
                      if (state.status == NotificationsStatus.loading &&
                          state.notifications.isEmpty) {
                        return const Center(
                          child: AppLoader(size: 32, color: AppColors.neonBlue),
                        );
                      }

                      return AppRefreshIndicator(
                        onRefresh: _onRefresh,
                        child: state.notifications.isEmpty
                            ? SingleChildScrollView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                child: SizedBox(
                                  height:
                                      MediaQuery.of(context).size.height * 0.7,
                                  child: _buildEmptyState(),
                                ),
                              )
                            : ListView.builder(
                                controller: _scrollController,
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: 16.allPadding,
                                itemCount:
                                    state.notifications.length +
                                    (state.isLoadingMore ? 1 : 0) +
                                    1,
                                itemBuilder: (context, index) {
                                  if (index < state.notifications.length) {
                                    final notification =
                                        state.notifications[index];
                                    return NotificationItem(
                                      notification: notification,
                                      onTap: () =>
                                          _handleNotificationTap(notification),
                                    );
                                  }

                                  if (index == state.notifications.length &&
                                      state.isLoadingMore) {
                                    return Padding(
                                      padding: EdgeInsets.symmetric(
                                        vertical: 16.h,
                                      ),
                                      child: const Center(
                                        child: AppLoader(
                                          size: 24,
                                          strokeWidth: 2.5,
                                          color: AppColors.neonBlue,
                                        ),
                                      ),
                                    );
                                  }

                                  return const SafeBottomSpacer();
                                },
                              ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 20.h),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const BackButtonWidget(),
          Expanded(
            child: AppText(
              text: AppStrings.notifications.tr(),
              fontSize: 20.sp,
              fontWeight: FontWeight.bold,
              color: colors.ink,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Row(
            children: [
              IconButton(
                onPressed: _onRefresh,
                tooltip: AppStrings.refreshNotifications.tr(),
                icon: Icon(
                  TablerIcons.refresh,
                  color: colors.accent,
                ),
                style: IconButton.styleFrom(
                  backgroundColor: colors.accentSoft,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                ),
              ),
              SizedBox(width: 8.w),
              BlocSelector<NotificationsCubit, NotificationsState, bool>(
                selector: (state) => state.unreadCount > 0,
                builder: (context, hasUnread) => IconButton(
                  onPressed: hasUnread
                      ? () => context.read<NotificationsCubit>().markAllAsRead()
                      : null,
                  tooltip: AppStrings.markAllAsRead.tr(),
                  icon: const Icon(TablerIcons.checks),
                  style: IconButton.styleFrom(
                    foregroundColor: colors.accent,
                    backgroundColor: colors.accentSoft,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    final colors = PlaySpotColors.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 120.w,
                height: 120.h,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      colors.accent.withValues(alpha: 0.12),
                      AppColors.transparent,
                    ],
                  ),
                ),
              ),
              Icon(
                TablerIcons.bell_off,
                size: 60.sp,
                color: colors.inkMuted.withValues(alpha: 0.4),
              ),
            ],
          ),
          20.verticalSpace,
          AppText(
            text: AppStrings.noNotificationsYet.tr(),
            fontSize: 18.sp,
            fontWeight: FontWeight.bold,
            color: colors.ink,
          ),
          12.verticalSpace,
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 40.w),
            child: AppText(
              text: AppStrings.noNotificationsDesc.tr(),
              fontSize: 13.sp,
              color: colors.inkSecondary,
              textAlign: TextAlign.center,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
