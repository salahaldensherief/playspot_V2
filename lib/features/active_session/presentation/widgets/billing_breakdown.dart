import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../domain/entities/active_session.dart';
import '../../domain/entities/order_item.dart';
import '../../../../art_core/app_strings.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/utils/app_logger.dart';
import '../../../../art_core/widgets/cards/order_summary_card.dart';
import '../../../../art_core/widgets/layout/dashed_divider.dart';
import '../../../../art_core/widgets/text/app_text.dart';

class BillingBreakdownWidget extends StatelessWidget {
  final ActiveSession session;

  const BillingBreakdownWidget({super.key, required this.session});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    if (session.isOpenTime &&
        (session.status == 'active' || session.status == 'in_progress')) {
      final policy = session.openTimePricingSnapshot;
      final rate = policy['effective_hourly_rate'];
      final minimum = policy['minimum_minutes'];
      final rounding = policy['rounding_minutes'];

      final activeOrders = session.orders
          .where((item) => item.isCommittedCharge)
          .toList();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(18.r),
              border: Border.all(color: colors.accent.withValues(alpha: 0.35)),
              boxShadow: colors.cardShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  text: AppStrings.openTimeElapsed.tr(),
                  fontWeight: FontWeight.bold,
                  color: colors.accent,
                ),
                SizedBox(height: 8.h),
                if (rate is num)
                  AppText(
                    text: AppStrings.openTimePolicy.tr(
                      namedArgs: {'rate': rate.toStringAsFixed(2)},
                    ),
                  ),
                if (minimum is num)
                  AppText(
                    text: AppStrings.openTimeMinimum.tr(
                      namedArgs: {'minutes': minimum.toString()},
                    ),
                  ),
                if (rounding is num)
                  AppText(
                    text: AppStrings.openTimeRounding.tr(
                      namedArgs: {'minutes': rounding.toString()},
                    ),
                  ),
                SizedBox(height: 8.h),
                AppText(
                  text: AppStrings.openTimeBillPending.tr(),
                  color: colors.inkSecondary,
                ),
                SizedBox(height: 4.h),
                AppText(
                  text: AppStrings.openTimeAmountDuePending.tr(),
                  color: colors.warning,
                ),
                SizedBox(height: 4.h),
                AppText(
                  text: AppStrings.openTimeCollectionUnconfirmed.tr(),
                  color: colors.inkSecondary,
                ),
                if (activeOrders.isNotEmpty) ...[
                  SizedBox(height: 8.h),
                  AppText(
                    text: AppStrings.openTimeCanteenCharges.tr(
                      namedArgs: {
                        'amount': session.ordersTotal.toStringAsFixed(2),
                      },
                    ),
                    fontWeight: FontWeight.w600,
                    color: colors.ink,
                  ),
                ],
              ],
            ),
          ),
          if (activeOrders.isNotEmpty) ...[
            SizedBox(height: 16.h),
            Container(
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(20.r),
                border: Border.all(color: colors.border, width: 1.2),
                boxShadow: colors.cardShadow,
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(18.w, 18.h, 18.w, 12.h),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Icon(
                                Icons.fastfood_outlined,
                                size: 16.sp,
                                color: colors.warning,
                              ),
                              SizedBox(width: 8.w),
                              Expanded(
                                child: AppText(
                                  text: AppStrings.canteenMenu.tr(),
                                  fontSize: 15.sp,
                                  fontWeight: FontWeight.bold,
                                  color: colors.ink,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 8.w,
                            vertical: 4.h,
                          ),
                          decoration: BoxDecoration(
                            color: colors.accentSoft,
                            borderRadius: BorderRadius.circular(8.r),
                            border: Border.all(
                              color: colors.accent.withValues(alpha: 0.35),
                            ),
                          ),
                          child: AppText(
                            text: AppStrings.inProgress.tr(),
                            fontSize: 11.sp,
                            fontWeight: FontWeight.bold,
                            color: colors.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 18.w),
                    child: const DashedDivider(),
                  ),
                  Padding(
                    padding: EdgeInsets.all(18.w),
                    child: Column(
                      children: [
                        for (final item in activeOrders)
                          _buildCanteenOrderRow(context, item, colors),
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 18.w),
                    child: const DashedDivider(),
                  ),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(
                      horizontal: 20.w,
                      vertical: 14.h,
                    ),
                    decoration: BoxDecoration(
                      color: colors.accentSoft,
                      border: Border(
                        top: BorderSide(
                          color: colors.accent.withValues(alpha: 0.25),
                          width: 1.2,
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: AppText(
                            text: AppStrings.openTimeCanteenCharges.tr(
                              namedArgs: {
                                'amount': session.ordersTotal.toStringAsFixed(
                                  2,
                                ),
                              },
                            ),
                            fontSize: 14.sp,
                            fontWeight: FontWeight.bold,
                            color: colors.accent,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      );
    }

    final List<Map<String, dynamic>> sessionRows = [];
    if (session.extensionsPrice > 0) {
      sessionRows.add({
        'label': AppStrings.extensions.tr(),
        'value':
            "${session.extensionsPrice.toStringAsFixed(2)} ${AppStrings.egp.tr()}",
        'color': colors.accent,
      });
    }

    bool isArabic = false;
    try {
      isArabic = context.locale.languageCode == 'ar';
    } on Object catch (_) {
      try {
        isArabic = Localizations.localeOf(context).languageCode == 'ar';
      } on Object catch (e) {
        AppLogger.debug('BillingBreakdownWidget locale lookup skipped: $e');
      }
    }

    final canteenItems = session.orders.map((order) {
      final displayName = isArabic
          ? (order.nameAr ?? order.name)
          : (order.nameEn ?? order.name);
      return OrderItemData(
        name: displayName,
        quantity: order.quantity,
        price: order.price,
        totalPrice: order.totalPriceOverride,
        status: order.status,
      );
    }).toList();

    return OrderSummaryCard(
      title: AppStrings.billingBreakdown.tr(),
      subtitle: session.status == 'active' || session.status == 'in_progress'
          ? null
          : "${session.loungeName} • ${session.roomName} (${session.deviceName})",
      statusText: session.status == 'active' || session.status == 'in_progress'
          ? null
          : AppStrings.completed.tr(),
      statusColor: colors.success,
      baseCostLabel: AppStrings.baseCost.tr(),
      baseCostAmount: session.basePrice,
      sessionDetailsRows: sessionRows,
      canteenItems: canteenItems,
      grandTotal: session.grandTotal,
    );
  }

  Widget _buildCanteenOrderRow(
    BuildContext context,
    OrderItem order,
    PlaySpotColors colors,
  ) {
    final isCancelled = order.isCancelled;
    bool isArabic = false;
    try {
      isArabic = context.locale.languageCode == 'ar';
    } on Object catch (_) {
      try {
        isArabic = Localizations.localeOf(context).languageCode == 'ar';
      } on Object catch (e) {
        AppLogger.debug('BillingBreakdownWidget locale lookup skipped: $e');
      }
    }
    final displayName = isArabic
        ? (order.nameAr ?? order.name)
        : (order.nameEn ?? order.name);

    String currency = 'EGP';
    try {
      currency = AppStrings.egp.tr();
    } on Object catch (e) {
      AppLogger.debug('BillingBreakdownWidget currency fallback to EGP: $e');
    }

    return SizedBox(
      height: 36.h,
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 2.5.h),
            decoration: BoxDecoration(
              color: colors.accentSoft,
              borderRadius: BorderRadius.circular(6.r),
            ),
            child: AppText(
              text: "${order.quantity}×",
              fontSize: 11.sp,
              fontWeight: FontWeight.bold,
              color: colors.accent,
            ),
          ),
          SizedBox(width: 8.w),
          Expanded(
            child: AppText(
              text: displayName,
              fontSize: 12.5.sp,
              maxLines: 1,
              color: isCancelled ? colors.inkSecondary : colors.ink,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (order.status case final status? when status.isNotEmpty) ...[
            SizedBox(width: 4.w),
            _buildOrderStatusBadge(status, colors),
          ],
          SizedBox(width: 6.w),
          AppText(
            text: "${order.total.toStringAsFixed(2)} $currency",
            fontSize: 12.5.sp,
            fontWeight: FontWeight.w600,
            color: isCancelled ? colors.inkSecondary : colors.ink,
          ),
        ],
      ),
    );
  }

  Widget _buildOrderStatusBadge(String status, PlaySpotColors colors) {
    String label;
    Color color;
    switch (status.toLowerCase()) {
      case 'preparing':
        label = AppStrings.orderStatusPreparing.tr();
        color = colors.accent;
        break;
      case 'delivered':
        label = AppStrings.orderStatusDelivered.tr();
        color = colors.success;
        break;
      case 'completed':
        label = AppStrings.orderStatusCompleted.tr();
        color = colors.success;
        break;
      case 'paid':
        label = AppStrings.paid.tr();
        color = colors.success;
        break;
      case 'unpaid':
        label = AppStrings.unpaid.tr();
        color = colors.warning;
        break;
      case 'queued':
        label = AppStrings.orderStatusQueued.tr();
        color = colors.accent;
        break;
      case 'cancelled':
        label = AppStrings.orderStatusCancelled.tr();
        color = colors.danger;
        break;
      case 'pending':
        label = AppStrings.orderStatusPending.tr();
        color = colors.warning;
        break;
      default:
        label = status.trim();
        color = colors.inkSecondary;
        break;
    }
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 2.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6.r),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: AppText(
        text: label,
        fontSize: 9.5.sp,
        fontWeight: FontWeight.bold,
        color: color,
      ),
    );
  }
}
