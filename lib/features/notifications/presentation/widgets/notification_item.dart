import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/art_core/widgets/layout/glass_container.dart';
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

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: EdgeInsets.only(bottom: 12.h),
        child: GlassContainer(
          borderRadius: 20,
          borderOpacity: notification.isRead ? 0.05 : 0.2,
          borderColor: !colors.isDark && !notification.isRead
              ? colors.accent.withValues(alpha: 0.35)
              : null,
          child: Padding(
            padding: EdgeInsets.all(16.w),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildIconContainer(colors),
                SizedBox(width: 16.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: AppText(
                              text: displayTitle,
                              fontSize: 15.sp,
                              fontWeight: notification.isRead
                                  ? FontWeight.w600
                                  : FontWeight.bold,
                              color: colors.ink,
                              overflow: TextOverflow.visible,
                            ),
                          ),
                          if (!notification.isRead)
                            Padding(
                              padding: EdgeInsetsDirectional.only(
                                top: 4.h,
                                start: 8.w,
                              ),
                              child: Container(
                                width: 8.w,
                                height: 8.h,
                                decoration: BoxDecoration(
                                  color: colors.accent,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: colors.accent.withValues(
                                        alpha: 0.5,
                                      ),
                                      blurRadius: 6,
                                      spreadRadius: 1,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                      SizedBox(height: 6.h),
                      AppText(
                        text: displayBody,
                        fontSize: 13.sp,
                        color: colors.inkSecondary,
                        height: 1.4,
                        overflow: TextOverflow.visible,
                      ),
                      SizedBox(height: 10.h),
                      AppText(
                        text: DateFormat(
                          'dd MMM, hh:mm a',
                        ).format(notification.createdAt),
                        fontSize: 11.sp,
                        color: colors.inkMuted,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildIconContainer(PlaySpotColors colors) {
    IconData iconData;
    Color iconColor;

    switch (notification.type) {
      case NotificationType.booking:
        iconData = TablerIcons.calendar_check;
        if (notification.status == 'pending') {
          iconColor = colors.warning;
          iconData = TablerIcons.calendar_time;
        } else if (notification.status == 'upcoming') {
          iconColor = colors.success;
          iconData = TablerIcons.calendar_check;
        } else if (notification.status == 'cancelled') {
          iconColor = colors.danger;
          iconData = TablerIcons.calendar_x;
        } else {
          iconColor = colors.accent;
        }
        break;
      case NotificationType.offer:
        iconData = TablerIcons.discount_2;
        iconColor = colors.secondaryAccent;
        break;
      case NotificationType.loyalty:
        iconData = TablerIcons.stars;
        iconColor = colors.warning;
        break;
      case NotificationType.tournament:
        iconData = TablerIcons.trophy;
        iconColor = colors.secondaryAccent;
        break;
      case NotificationType.canteen:
        iconData = TablerIcons.cup;
        iconColor = colors.accent;
        break;
      case NotificationType.staff:
        iconData = TablerIcons.user_check;
        iconColor = colors.success;
        break;
      case NotificationType.system:
        iconData = TablerIcons.info_circle;
        iconColor = colors.ink;
        break;
      case NotificationType.kyc:
        iconData = TablerIcons.shield_check;
        iconColor = colors.accent;
        break;
    }

    return Container(
      padding: EdgeInsets.all(10.w),
      decoration: BoxDecoration(
        color: iconColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: iconColor.withValues(alpha: 0.2), width: 1),
      ),
      child: Icon(iconData, color: iconColor, size: 18.sp),
    );
  }
}
