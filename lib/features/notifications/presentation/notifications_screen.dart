import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/back_button_widget.dart';
import 'package:playspot/art_core/utils/extensions/spacing_extensions.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/layout/app_bottom_sheet.dart';
import 'package:playspot/art_core/widgets/layout/safe_bottom_spacer.dart';
import 'package:playspot/art_core/widgets/layout/app_refresh_indicator.dart';
import 'package:playspot/art_core/widgets/layout/app_loader.dart';
import 'package:playspot/art_core/widgets/notifications/game_hud_toast.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import '../data/models/notification_model.dart';
import '../../favorites/presentation/favorites_cubit.dart';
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
    } else if (type == NotificationType.wishlist) {
      // A followed-lounge notification always points at the lounge, because the
      // thing worth doing next is looking at availability, not at the message.
      final loungeId = data['lounge_id']?.toString().trim() ?? '';
      if (loungeId.isNotEmpty) {
        context.pushNamed(
          RouterKeys.loungeDetails,
          extra: {'loungeId': loungeId},
        );
      }
    } else if (type == NotificationType.tournament) {
      final tournamentId = _extractTournamentId(data, notification.body);
      if (tournamentId.isNotEmpty) {
        context.pushNamed(
          RouterKeys.tournamentDetails,
          pathParameters: {'id': tournamentId},
        );
      } else {
        context.goNamed(RouterKeys.tournaments);
      }
    } else {
      context.goNamed(RouterKeys.myBookings);
    }
  }

  /// One tap from the notification to switching a lounge off.
  ///
  /// Deliberately a confirmation rather than an instant mute: the control sits on
  /// a row people tap to open, and an accidental mute looks like a bug to the user
  /// even though it is reversible.
  Future<void> _confirmMuteLounge(NotificationModel notification) async {
    final loungeId = notification.data?['lounge_id']?.toString().trim() ?? '';
    if (loungeId.isEmpty) return;

    final colors = PlaySpotColors.of(context);
    final confirmed = await AppBottomSheet.show<bool>(
      context: context,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20.w, 4.h, 20.w, 20.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText(
              text: AppStrings.notificationMuteTitle.tr(),
              fontSize: 16.sp,
              fontWeight: FontWeight.w800,
              color: colors.ink,
            ),
            SizedBox(height: 8.h),
            AppText(
              text: AppStrings.notificationMuteBody.tr(),
              fontSize: 13.sp,
              color: colors.inkSecondary,
              height: 1.5,
            ),
            SizedBox(height: 18.h),
            AppButton(
              content: ButtonContent(
                label: AppStrings.notificationMuteAction.tr(),
              ),
              behavior: ButtonBehavior.tap(
                onTap: () => Navigator.of(context).pop(true),
              ),
              buttonConfig: ButtonConfig(
                height: 48.h,
                width: double.infinity,
                backgroundColor: colors.danger,
                borderRadius: 12.r,
              ),
            ),
            SizedBox(height: 10.h),
            Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: AppText(
                  text: AppStrings.cancel.tr(),
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w600,
                  color: colors.inkSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;

    final ok = await context.read<FavoritesCubit>().muteLounge(loungeId);
    if (!mounted) return;

    GameHudToast.show(
      context,
      (ok
              ? AppStrings.notificationMutedToast
              : AppStrings.notificationMuteFailed)
          .tr(),
      type: ok ? ToastType.success : ToastType.error,
    );
  }

  String _extractTournamentId(Map<String, dynamic> data, String textFallback) {
    const keys = [
      'tournament_id',
      'tournamentId',
      'entity_id',
      'target_id',
      'id',
    ];
    for (final key in keys) {
      final val = data[key]?.toString().trim();
      if (val != null && val.isNotEmpty && val != 'null') {
        return val;
      }
    }
    final uuidMatch = RegExp(
      r'[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}',
    ).firstMatch(textFallback);
    return uuidMatch?.group(0) ?? '';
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
      body: SafeArea(
        child: Column(
          children: [
            _buildAppBar(context),
            Expanded(
              child: BlocListener<NotificationsCubit, NotificationsState>(
                listenWhen: (previous, current) =>
                    previous.status != current.status &&
                    current.status == NotificationsStatus.error,
                listener: (context, state) {
                  final err = state.errorMessage;
                  if (err != null && err.isNotEmpty) {
                    GameHudToast.show(context, err, type: ToastType.error);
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
                      return Center(
                        child: AppLoader(size: 32, color: colors.accent),
                      );
                    }

                    final now = DateTime.now();
                    final todayItems = <NotificationModel>[];
                    final earlierItems = <NotificationModel>[];
                    for (final item in state.notifications) {
                      final d = item.createdAt.toLocal();
                      if (d.year == now.year &&
                          d.month == now.month &&
                          d.day == now.day) {
                        todayItems.add(item);
                      } else {
                        earlierItems.add(item);
                      }
                    }
                    final groupedRows = <Object>[
                      if (todayItems.isNotEmpty) ...[
                        AppStrings.today.tr().toUpperCase(),
                        ...todayItems,
                      ],
                      if (earlierItems.isNotEmpty) ...[
                        AppStrings.earlier.tr().toUpperCase(),
                        ...earlierItems,
                      ],
                    ];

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
                                  groupedRows.length +
                                  (state.isLoadingMore ? 1 : 0) +
                                  1,
                              itemBuilder: (context, index) {
                                if (index < groupedRows.length) {
                                  final row = groupedRows[index];
                                  if (row is String) {
                                    return Padding(
                                      padding: EdgeInsets.only(
                                        top: index == 0 ? 0 : 8.h,
                                        bottom: 8.h,
                                      ),
                                      child: AppText(
                                        text: row,
                                        fontSize: 10.5.sp,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.9,
                                        color: colors.inkMuted,
                                      ),
                                    );
                                  }
                                  final notification = row as NotificationModel;
                                  return NotificationItem(
                                    notification: notification,
                                    onTap: () =>
                                        _handleNotificationTap(notification),
                                    onMute:
                                        notification.type ==
                                                NotificationType.wishlist &&
                                            (notification.data?['lounge_id']
                                                    ?.toString()
                                                    .trim()
                                                    .isNotEmpty ??
                                                false)
                                        ? () => _confirmMuteLounge(notification)
                                        : null,
                                  );
                                }

                                if (index == groupedRows.length &&
                                    state.isLoadingMore) {
                                  return Padding(
                                    padding: EdgeInsets.symmetric(
                                      vertical: 16.h,
                                    ),
                                    child: Center(
                                      child: AppLoader(
                                        size: 24,
                                        strokeWidth: 2.5,
                                        color: colors.accent,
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
    );
  }

  Widget _buildAppBar(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final activeAccent = colors.isDark ? colors.secondaryAccent : colors.accent;
    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 8.h),
      child: Row(
        children: [
          const BackButtonWidget(),
          SizedBox(width: 12.w),
          Expanded(
            child: AppText(
              text: AppStrings.notifications.tr(),
              fontSize: 20.sp,
              fontWeight: FontWeight.w800,
              color: colors.ink,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          SizedBox(width: 8.w),
          BlocSelector<NotificationsCubit, NotificationsState, bool>(
            selector: (state) => state.unreadCount > 0,
            builder: (context, hasUnread) => InkWell(
              onTap: hasUnread
                  ? () => context.read<NotificationsCubit>().markAllAsRead()
                  : null,
              borderRadius: BorderRadius.circular(999),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Center(
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 12.w,
                      vertical: 7.h,
                    ),
                    decoration: BoxDecoration(
                      color: hasUnread
                          ? colors.accentSoft
                          : colors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: hasUnread
                            ? activeAccent.withValues(alpha: 0.25)
                            : colors.border,
                      ),
                    ),
                    child: AppText(
                      text: AppStrings.markAllAsRead.tr(),
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w700,
                      color: hasUnread ? activeAccent : colors.inkMuted,
                    ),
                  ),
                ),
              ),
            ),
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
                      Colors.transparent,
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
