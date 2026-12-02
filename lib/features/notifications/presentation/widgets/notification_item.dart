import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import '../../data/models/notification_model.dart';

class NotificationItem extends StatelessWidget {
  final NotificationModel notification;
  final VoidCallback onTap;

  const NotificationItem({
    super.key,
    required this.notification,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final lang = context.locale.languageCode;
    final displayTitle = notification.getTitle(lang);
    final displayBody = notification.getBody(lang);
    final isUnread = !notification.isRead;
    final (IconData iconData, Color iconColor) = _resolveIconAndColor(colors);
    final formattedTime = DateFormat(
      'dd MMM · hh:mm a',
      lang,
    ).format(notification.createdAt);

    return Padding(
      padding: EdgeInsets.only(bottom: 10.h),
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18.r),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18.r),
              border: Border.all(
                color: isUnread
                    ? colors.accent.withValues(alpha: colors.isDark ? 0.4 : 0.3)
                    : colors.border,
              ),
              boxShadow: colors.cardShadow,
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (isUnread)
                    Container(
                      width: 3.5.w,
                      color: colors.isDark
                          ? colors.secondaryAccent
                          : colors.accent,
                    ),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.all(14.w),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 42.w,
                            height: 42.w,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: iconColor.withValues(
                                alpha: colors.isDark ? 0.16 : 0.11,
                              ),
                              borderRadius: BorderRadius.circular(13.r),
                            ),
                            child: Icon(
                              iconData,
                              color: iconColor,
                              size: 20.sp,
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
                                        fontSize: 14.sp,
                                        fontWeight: isUnread
                                            ? FontWeight.w800
                                            : FontWeight.w700,
                                        color: colors.ink,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (isUnread) ...[
                                      SizedBox(width: 8.w),
                                      Container(
                                        margin: EdgeInsets.only(top: 5.h),
                                        width: 8.w,
                                        height: 8.w,
                                        decoration: BoxDecoration(
                                          color: colors.isDark
                                              ? colors.secondaryAccent
                                              : colors.accent,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                SizedBox(height: 4.h),
                                AppText(
                                  text: displayBody,
                                  fontSize: 12.5.sp,
                                  color: colors.inkSecondary,
                                  height: 1.4,
                                  maxLines: 4,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                SizedBox(height: 8.h),
                                Row(
                                  children: [
                                    Icon(
                                      Icons.schedule_rounded,
                                      size: 12.sp,
                                      color: colors.inkMuted,
                                    ),
                                    SizedBox(width: 4.w),
                                    AppText(
                                      text: formattedTime,
                                      fontSize: 11.sp,
                                      fontWeight: FontWeight.w600,
                                      color: colors.inkMuted,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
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
    }
  }
}
