import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/utils/app_logger.dart';
import 'package:playspot/art_core/widgets/layout/dashed_divider.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';

class OrderItemData {
  final String name;
  final int quantity;
  final double price;
  final double? totalPrice;
  final IconData? icon;
  final String? status;

  const OrderItemData({
    required this.name,
    required this.quantity,
    required this.price,
    this.totalPrice,
    this.icon,
    this.status,
  });

  double get effectiveTotal => totalPrice ?? (price * quantity);
}

class DiscountData {
  final String label;
  final double amount;

  const DiscountData({required this.label, required this.amount});
}

class OrderSummaryCard extends StatefulWidget {
  final String title;
  final String? subtitle;
  final String? statusText;
  final Color? statusColor;

  // Session / Base cost breakdown
  final String baseCostLabel;
  final double baseCostAmount;
  final List<Map<String, dynamic>> sessionDetailsRows;

  // Canteen / Add-ons items
  final List<OrderItemData> canteenItems;

  // Discounts & Vouchers
  final List<DiscountData> discounts;

  final double grandTotal;
  final String? currencySymbol;

  const OrderSummaryCard({
    super.key,
    required this.title,
    this.subtitle,
    this.statusText,
    this.statusColor,
    required this.baseCostLabel,
    required this.baseCostAmount,
    this.sessionDetailsRows = const [],
    this.canteenItems = const [],
    this.discounts = const [],
    required this.grandTotal,
    this.currencySymbol,
  });

  @override
  State<OrderSummaryCard> createState() => _OrderSummaryCardState();
}

class _OrderSummaryCardState extends State<OrderSummaryCard> {
  bool _isCanteenExpanded = false;

  @override
  Widget build(BuildContext context) {
    bool isArabic = false;
    try {
      isArabic = context.locale.languageCode == 'ar';
    } on Object catch (_) {
      try {
        isArabic = Localizations.localeOf(context).languageCode == 'ar';
      } on Object catch (e) {
        AppLogger.debug('OrderSummaryCard locale lookup skipped: $e');
      }
    }

    String currency = widget.currencySymbol ?? 'EGP';
    try {
      currency = widget.currencySymbol ?? AppStrings.egp.tr();
    } on Object catch (e) {
      AppLogger.debug('OrderSummaryCard currency fallback to EGP: $e');
    }

    final colors = PlaySpotColors.of(context);
    const maxVisibleCanteenItems = 3;
    final subtitle = widget.subtitle;
    final statusText = widget.statusText;
    final statusColor = widget.statusColor ?? colors.success;
    final hasMoreCanteen = widget.canteenItems.length > maxVisibleCanteenItems;
    final displayedCanteenItems = (_isCanteenExpanded || !hasMoreCanteen)
        ? widget.canteenItems
        : widget.canteenItems.take(maxVisibleCanteenItems).toList();

    final canteenSubtotal = widget.canteenItems
        .where((item) => item.status?.toLowerCase() != 'cancelled')
        .fold<double>(0.0, (sum, item) => sum + item.effectiveTotal);

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: colors.border, width: 1.0),
        boxShadow: colors.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Header Section with Title & Status Badge
          Padding(
            padding: EdgeInsets.fromLTRB(18.w, 18.h, 18.w, 12.h),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(
                        text: widget.title,
                        fontSize: 17.sp,
                        fontWeight: FontWeight.bold,
                        color: colors.ink,
                      ),
                      if (subtitle != null) ...[
                        SizedBox(height: 3.h),
                        AppText(
                          text: subtitle,
                          fontSize: 12.sp,
                          color: colors.inkSecondary,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                if (statusText != null) ...[
                  SizedBox(width: 8.w),
                  Flexible(
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10.w,
                        vertical: 5.h,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8.r),
                        border: Border.all(
                          color: statusColor.withValues(alpha: 0.4),
                        ),
                      ),
                      child: AppText(
                        text: statusText,
                        fontSize: 11.5.sp,
                        fontWeight: FontWeight.bold,
                        color: statusColor,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          Padding(
            padding: EdgeInsets.symmetric(horizontal: 18.w),
            child: const DashedDivider(),
          ),

          // 2. Session / Room Section (Tile breakdown)
          Padding(
            padding: EdgeInsets.all(18.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.videogame_asset_rounded,
                      size: 16.sp,
                      color: colors.accent,
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: AppText(
                        text: AppStrings.sessionDetails.tr(),
                        fontSize: 13.5.sp,
                        fontWeight: FontWeight.bold,
                        color: colors.accent,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 12.h),
                // Base Cost Row
                SizedBox(
                  height: 34.h,
                  child: Row(
                    children: [
                      Expanded(
                        child: AppText(
                          text: widget.baseCostLabel,
                          fontSize: 13.5.sp,
                          color: colors.ink,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      SizedBox(width: 8.w),
                      AppText(
                        text:
                            "${widget.baseCostAmount.toStringAsFixed(2)} $currency",
                        fontSize: 13.5.sp,
                        fontWeight: FontWeight.w600,
                        color: colors.ink,
                      ),
                    ],
                  ),
                ),
                // Additional session info rows (responsive wrapping for long room/activity names)
                for (var row in widget.sessionDetailsRows)
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 6.h),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 2,
                          child: AppText(
                            text: row['label']?.toString() ?? '',
                            fontSize: 13.sp,
                            color: colors.inkSecondary,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          flex: 3,
                          child: AppText(
                            text: row['value']?.toString() ?? '',
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w600,
                            color: row['color'] ?? colors.ink,
                            textAlign: TextAlign.end,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          // 3. Canteen / Add-ons Section (if any)
          if (widget.canteenItems.isNotEmpty) ...[
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 18.w),
              child: const DashedDivider(),
            ),
            Padding(
              padding: EdgeInsets.all(18.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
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
                                text: isArabic
                                    ? "الكانتين والأصناف الإضافية"
                                    : "Canteen & Items",
                                fontSize: 13.5.sp,
                                fontWeight: FontWeight.bold,
                                color: colors.ink,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      AppText(
                        text: "${canteenSubtotal.toStringAsFixed(2)} $currency",
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w600,
                        color: colors.inkSecondary,
                      ),
                    ],
                  ),
                  SizedBox(height: 10.h),
                  // Canteen item rows (approx 36px height each, with quantity chip before item name)
                  for (var item in displayedCanteenItems)
                    SizedBox(
                      height: 36.h,
                      child: Row(
                        children: [
                          // Quantity Chip before item name (solves Arabic RTL text direction & rapid scanning)
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 7.w,
                              vertical: 2.5.h,
                            ),
                            decoration: BoxDecoration(
                              color: colors.accentSoft,
                              borderRadius: BorderRadius.circular(6.r),
                            ),
                            child: AppText(
                              text: "${item.quantity}×",
                              fontSize: 11.sp,
                              fontWeight: FontWeight.bold,
                              color: colors.accent,
                            ),
                          ),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: AppText(
                              text: item.name,
                              fontSize: 12.5.sp,
                              maxLines: 1,
                              color: item.status?.toLowerCase() == 'cancelled'
                                  ? colors.inkSecondary
                                  : colors.ink,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (item.status case final itemStatus?
                              when itemStatus.isNotEmpty) ...[
                            SizedBox(width: 4.w),
                            _buildOrderStatusBadge(itemStatus, colors),
                          ],
                          SizedBox(width: 6.w),
                          AppText(
                            text:
                                "${item.effectiveTotal.toStringAsFixed(2)} $currency",
                            fontSize: 12.5.sp,
                            fontWeight: FontWeight.w600,
                            color: item.status?.toLowerCase() == 'cancelled'
                                ? colors.inkSecondary
                                : colors.ink,
                          ),
                        ],
                      ),
                    ),
                  if (hasMoreCanteen) ...[
                    SizedBox(height: 6.h),
                    GestureDetector(
                      onTap: () => setState(
                        () => _isCanteenExpanded = !_isCanteenExpanded,
                      ),
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 4.h),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AppText(
                              text: _isCanteenExpanded
                                  ? AppStrings.showLess.tr()
                                  : AppStrings.moreCanteenItems.tr(
                                      namedArgs: {
                                        'count':
                                            (widget.canteenItems.length -
                                                    maxVisibleCanteenItems)
                                                .toString(),
                                      },
                                    ),
                              fontSize: 12.sp,
                              fontWeight: FontWeight.bold,
                              color: colors.accent,
                            ),
                            SizedBox(width: 4.w),
                            Icon(
                              _isCanteenExpanded
                                  ? Icons.keyboard_arrow_up
                                  : Icons.keyboard_arrow_down,
                              size: 16.sp,
                              color: colors.accent,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],

          // 4. Discounts & Vouchers (if any)
          if (widget.discounts.isNotEmpty) ...[
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 18.w),
              child: const DashedDivider(),
            ),
            Padding(
              padding: EdgeInsets.all(18.w),
              child: Column(
                children: [
                  for (var discount in widget.discounts)
                    SizedBox(
                      height: 32.h,
                      child: Row(
                        children: [
                          Expanded(
                            child: AppText(
                              text: discount.label,
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w600,
                              color: colors.success,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          SizedBox(width: 8.w),
                          AppText(
                            text:
                                "-${discount.amount.toStringAsFixed(2)} $currency",
                            fontSize: 13.sp,
                            fontWeight: FontWeight.bold,
                            color: colors.success,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],

          // 5. Grand Total: Full-width colored banner at the bottom of the card
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 14.h),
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
                    text: AppStrings.total.tr(),
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                    color: colors.ink,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                SizedBox(width: 8.w),
                Flexible(
                  child: AppText(
                    text: "${widget.grandTotal.toStringAsFixed(2)} $currency",
                    fontSize: 20.sp,
                    fontWeight: FontWeight.w900,
                    color: colors.accent,
                  ),
                ),
              ],
            ),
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
      case 'cancelled':
        label = AppStrings.orderStatusCancelled.tr();
        color = colors.danger;
        break;
      case 'pending':
      default:
        label = AppStrings.orderStatusPending.tr();
        color = colors.warning;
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
