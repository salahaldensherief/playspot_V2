import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:playspot/art_core/theme/play_spot_icons.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/cards/play_spot_surface_card.dart';
import 'package:playspot/art_core/widgets/svg_icon/play_spot_svg_icon.dart';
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

    return Padding(
      padding: EdgeInsets.only(bottom: 10.h),
      child: PlaySpotSurfaceCard(
        onTap: onTap,
        borderRadius: 18.r,
        padding: EdgeInsets.all(14.w),
        backgroundColor: isUnread ? colors.accentSoft : colors.surface,
        borderColor: isUnread
            ? colors.accent.withValues(alpha: 0.35)
            : colors.border,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildIconContainer(colors),
            SizedBox(width: 12.w),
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
                          fontSize: 14.sp,
                          fontWeight: isUnread
                              ? FontWeight.w800
                              : FontWeight.w700,
                          color: colors.ink,
                          overflow: TextOverflow.visible,
                        ),
                      ),
                      if (isUnread)
                        Padding(
                          padding: EdgeInsetsDirectional.only(
                            top: 4.h,
                            start: 8.w,
                          ),
                          child: Container(
                            width: 8.w,
                            height: 8.w,
                            decoration: BoxDecoration(
                              color: colors.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: 4.h),
                  AppText(
                    text: displayBody,
                    fontSize: 12.5.sp,
                    color: colors.inkSecondary,
                    height: 1.4,
                    overflow: TextOverflow.visible,
                  ),
                  SizedBox(height: 8.h),
                  AppText(
                    text: DateFormat(
                      'dd MMM, hh:mm a',
                    ).format(notification.createdAt),
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w600,
                    color: colors.inkMuted,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIconContainer(PlaySpotColors colors) {
    String? luxuryAsset;
    IconData iconData = TablerIcons.bell;
    Color iconColor = colors.accent;

    switch (notification.type) {
      case NotificationType.booking:
        if (notification.status == 'pending') {
          iconColor = colors.warning;
          iconData = TablerIcons.calendar_time;
        } else if (notification.status == 'upcoming') {
          iconColor = colors.success;
          luxuryAsset = PlaySpotIcons.bookingCal;
        } else if (notification.status == 'cancelled') {
          iconColor = colors.danger;
          iconData = TablerIcons.calendar_x;
        } else {
          iconColor = colors.accent;
          luxuryAsset = PlaySpotIcons.bookingCal;
        }
        break;
      case NotificationType.offer:
        iconColor = colors.secondaryAccent;
        luxuryAsset = PlaySpotIcons.voucherStub;
        break;
      case NotificationType.loyalty:
        iconColor = colors.gold;
        luxuryAsset = PlaySpotIcons.loyaltyPass;
        break;
      case NotificationType.tournament:
        iconColor = colors.gold;
        luxuryAsset = PlaySpotIcons.trophy;
        break;
      case NotificationType.canteen:
        iconColor = colors.accent;
        luxuryAsset = PlaySpotIcons.canteenCup;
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
        iconColor = colors.accent;
        luxuryAsset = PlaySpotIcons.shieldVerified;
        break;
    }

    return Container(
      width: 40.w,
      height: 40.w,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(
          color: iconColor.withValues(alpha: 0.22),
          width: 1,
        ),
      ),
      child: luxuryAsset != null
          ? PlaySpotSvgIcon(luxuryAsset, size: 22.w)
          : Icon(iconData, color: iconColor, size: 18.sp),
    );
  }
}
