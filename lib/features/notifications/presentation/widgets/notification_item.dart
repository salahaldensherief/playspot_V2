import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import '../../data/models/notification_model.dart';

class NotificationItem extends StatelessWidget {
  final NotificationModel notification;
  final VoidCallback onTap;

  /// Shown as a trailing control on followed-lounge notifications only. Null
  /// everywhere else, so a booking or a payout row is unchanged.
  final VoidCallback? onMute;

  const NotificationItem({
    super.key,
    required this.notification,
    required this.onTap,
    this.onMute,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final lang = context.locale.languageCode;
    final displayTitle = notification.getTitle(lang);
    final displayBody = notification.getBody(lang);
    final isUnread = !notification.isRead;
    final (IconData iconData, Color iconColor) = _resolveIconAndColor(colors);
    final relativeTime = _formatRelativeTime(notification.createdAt, lang);

    return Padding(
      padding: EdgeInsets.only(bottom: 10.h),
      child: Material(
        color: isUnread
            ? colors.accentSoft.withValues(alpha: colors.isDark ? 0.35 : 0.45)
            : colors.surface,
        borderRadius: BorderRadius.circular(18.r),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.all(14.w),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18.r),
              border: Border.all(
                color: isUnread
                    ? colors.accent.withValues(
                        alpha: colors.isDark ? 0.45 : 0.3,
                      )
                    : colors.border,
              ),
              boxShadow: colors.cardShadow,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40.w,
                  height: 40.w,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isUnread
                        ? colors.accent
                        : iconColor.withValues(
                            alpha: colors.isDark ? 0.16 : 0.11,
                          ),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Icon(
                    iconData,
                    color: isUnread ? colors.onAccent : iconColor,
                    size: 19.sp,
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: AppText(
                              text: displayTitle,
                              fontSize: 13.5.sp,
                              fontWeight: isUnread
                                  ? FontWeight.w800
                                  : FontWeight.w700,
                              color: colors.ink,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          SizedBox(width: 8.w),
                          AppText(
                            text: relativeTime,
                            fontSize: 10.5.sp,
                            fontWeight: FontWeight.w600,
                            color: colors.inkMuted,
                          ),
                        ],
                      ),
                      SizedBox(height: 4.h),
                      AppText(
                        text: displayBody,
                        fontSize: 12.sp,
                        color: colors.inkSecondary,
                        height: 1.4,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (onMute != null) ...[
                  SizedBox(width: 4.w),
                  SizedBox(
                    width: 40,
                    height: 40,
                    child: Semantics(
                      button: true,
                      label: AppStrings.notificationMuteAction.tr(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: onMute,
                        child: Center(
                          child: Icon(
                            TablerIcons.bell_off,
                            size: 16.sp,
                            color: colors.inkMuted,
                          ),
                        ),
                      ),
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

  String _formatRelativeTime(DateTime createdAt, String lang) {
    final diff = DateTime.now().difference(createdAt);
    if (diff.inMinutes < 1) return lang == 'ar' ? 'الآن' : 'now';
    if (diff.inMinutes < 60) {
      return lang == 'ar' ? 'منذ ${diff.inMinutes}د' : '${diff.inMinutes}m';
    }
    if (diff.inHours < 24) {
      return lang == 'ar' ? 'منذ ${diff.inHours}س' : '${diff.inHours}h';
    }
    if (diff.inDays < 7) {
      return lang == 'ar' ? 'منذ ${diff.inDays}ي' : '${diff.inDays}d';
    }
    return DateFormat('dd MMM', lang).format(createdAt);
  }

  (IconData, Color) _resolveIconAndColor(PlaySpotColors colors) {
    final activeAccent = colors.isDark ? colors.secondaryAccent : colors.accent;
    switch (notification.type) {
      case NotificationType.booking:
        if (notification.status == 'pending') {
          return (TablerIcons.calendar_time, colors.warning);
        } else if (notification.status == 'upcoming') {
          return (Icons.event_available_rounded, colors.success);
        } else if (notification.status == 'cancelled') {
          return (TablerIcons.calendar_x, colors.danger);
        }
        return (Icons.calendar_today_rounded, activeAccent);
      case NotificationType.offer:
        return (Icons.local_offer_rounded, activeAccent);
      case NotificationType.loyalty:
        return (Icons.stars_rounded, colors.gold);
      case NotificationType.tournament:
        return (Icons.emoji_events_rounded, colors.gold);
      case NotificationType.canteen:
        return (Icons.local_cafe_rounded, activeAccent);
      case NotificationType.staff:
        return (TablerIcons.user_check, colors.success);
      case NotificationType.system:
        return (TablerIcons.info_circle, colors.inkSecondary);
      case NotificationType.kyc:
        return (Icons.verified_user_rounded, activeAccent);
      case NotificationType.wishlist:
        return (TablerIcons.heart, colors.coral);
    }
  }
}
