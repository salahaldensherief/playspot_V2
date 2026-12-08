import 'package:cached_network_image/cached_network_image.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/utils/app_logger.dart';
import 'package:playspot/art_core/utils/extensions/date_time_extensions.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/images/app_images.dart';
import 'package:playspot/art_core/widgets/layout/app_loader.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/core/di.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/models/booking_model.dart';
import '../../domain/usecases/get_booking_timeline_usecase.dart';
import '../booking_timeline_cubit.dart';
import 'booking_activity_summary.dart';
import 'booking_receipt_upload.dart';
import 'booking_timeline_widget.dart';

class BookingReceiptDialog extends StatefulWidget {
  final BookingModel booking;

  const BookingReceiptDialog({super.key, required this.booking});

  static Future<void> show(BuildContext context, BookingModel booking) {
    return showDialog(
      context: context,
      builder: (_) => BlocProvider<BookingTimelineCubit>(
        create: (context) =>
            BookingTimelineCubit(sl<GetBookingTimelineUseCase>()),
        child: BookingReceiptDialog(booking: booking),
      ),
    );
  }

  @override
  State<BookingReceiptDialog> createState() => _BookingReceiptDialogState();
}

class _BookingReceiptDialogState extends State<BookingReceiptDialog> {
  String? _resolvedReceiptUrl;
  bool _isLoadingUrl = true;

  @override
  void initState() {
    super.initState();
    _loadReceiptUrl();
  }

  Future<void> _loadReceiptUrl() async {
    String? raw = widget.booking.proofImageUrl;
    if (raw == null ||
        raw.trim().isEmpty ||
        raw == 'null' ||
        raw == 'undefined') {
      try {
        final res = await Supabase.instance.client
            .from('bookings')
            .select('receipt_url')
            .eq('id', widget.booking.id)
            .maybeSingle();
        if (res != null) {
          raw = res['receipt_url']?.toString().trim();
        }
      } on Object catch (e) {
        AppLogger.debug(
          'BookingReceiptDialog fallback receipt fetch failed: $e',
        );
      }
    }

    if (raw == null ||
        raw.trim().isEmpty ||
        raw == 'null' ||
        raw == 'undefined') {
      if (mounted) setState(() => _isLoadingUrl = false);
      return;
    }

    final trimmed = raw.trim();

    final isSupabaseStorageUrl = trimmed.contains('/storage/v1/object/');
    if ((trimmed.startsWith('http://') || trimmed.startsWith('https://')) &&
        !isSupabaseStorageUrl) {
      if (mounted) {
        setState(() {
          _resolvedReceiptUrl = trimmed;
          _isLoadingUrl = false;
        });
      }
      return;
    }

    String path = trimmed;
    String? detectedBucket;
    if (isSupabaseStorageUrl) {
      final match = RegExp(
        r'/storage/v1/object/(?:public|sign|authenticated)/([^/]+)/(.+)',
      ).firstMatch(trimmed);
      if (match != null) {
        detectedBucket = match.group(1);
        path = match.group(2) ?? trimmed;
        if (path.contains('?')) {
          path = path.substring(0, path.indexOf('?'));
        }
      }
    }

    while (path.startsWith('/')) {
      path = path.substring(1);
    }

    final bucketsToTry = [
      'payment-proofs',
      if (detectedBucket != null && detectedBucket != 'receipts')
        detectedBucket,
      'receipts',
      'booking_receipts',
      'payment_receipts',
      'wallets',
      'attachments',
    ];

    String cleanPath = path;
    for (final b in bucketsToTry) {
      if (cleanPath.startsWith('$b/')) {
        cleanPath = cleanPath.substring(b.length + 1);
        break;
      }
    }

    for (final bucket in bucketsToTry) {
      for (final p in [cleanPath, path]) {
        try {
          final url = await Supabase.instance.client.storage
              .from(bucket)
              .createSignedUrl(p, 3600);
          if (url.isNotEmpty && !url.contains('error')) {
            if (mounted) {
              setState(() {
                _resolvedReceiptUrl = url;
                _isLoadingUrl = false;
              });
            }
            return;
          }
        } on Object catch (e) {
          AppLogger.debug(
            'BookingReceiptDialog fallback receipt fetch failed: $e',
          );
        }
      }
    }

    if (mounted) {
      setState(() {
        _resolvedReceiptUrl = Supabase.instance.client.storage
            .from('payment-proofs')
            .getPublicUrl(cleanPath);
        _isLoadingUrl = false;
      });
    }
  }

  void _showFullScreenImage(BuildContext context, String imageUrl) {
    final colors = PlaySpotColors.of(context);
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 4.0,
                child: CachedNetworkImage(
                  imageUrl: imageUrl,
                  fit: BoxFit.contain,
                  placeholder: (context, url) =>
                      const Center(child: AppLoader()),
                  errorWidget: (context, url, error) => Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.broken_image_rounded,
                        color: colors.danger,
                        size: 48.sp,
                      ),
                      SizedBox(height: 8.h),
                      AppText(
                        text: AppStrings.receiptImageLoadError.tr(),
                        color: Colors.white70,
                        fontSize: 14.sp,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              top: 40.h,
              end: 16.w,
              child: CircleAvatar(
                backgroundColor: Colors.black54,
                child: IconButton(
                  tooltip: AppStrings.close.tr(),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final booking = widget.booking;
    final resolvedUrl = _resolvedReceiptUrl;
    final hasReceiptImage =
        !_isLoadingUrl && resolvedUrl != null && resolvedUrl.trim().isNotEmpty;
    final isCash = booking.paymentMethod?.toLowerCase() == 'cash';
    final canUploadReceipt =
        !_isLoadingUrl &&
        !hasReceiptImage &&
        !isCash &&
        booking.isUpcoming &&
        const ['unpaid', 'pending'].contains(booking.paymentStatus);
    final senderAccount = booking.senderAccount?.trim();
    final txRef = booking.transactionReference?.trim();

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 24.h),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Container(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(24.r),
            border: Border.all(color: colors.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: colors.isDark ? 0.45 : 0.14,
                ),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.all(20.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header Bar
                Row(
                  children: [
                    Container(
                      width: 38.w,
                      height: 38.w,
                      decoration: BoxDecoration(
                        color: colors.accentSoft,
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child: Icon(
                        Icons.receipt_long_rounded,
                        color: colors.accent,
                        size: 20.sp,
                      ),
                    ),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: AppText(
                        text: AppStrings.bookingDetailsAndReceipt.tr(),
                        fontSize: 16.5.sp,
                        fontWeight: FontWeight.w800,
                        color: colors.ink,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    SizedBox(width: 6.w),
                    InkWell(
                      onTap: () => Navigator.pop(context),
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        width: 40.w,
                        height: 40.w,
                        decoration: BoxDecoration(
                          color: colors.surfaceSunken,
                          shape: BoxShape.circle,
                          border: Border.all(color: colors.border),
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          color: colors.inkSecondary,
                          size: 18.sp,
                        ),
                      ),
                    ),
                  ],
                ),

                BookingActivitySummary(booking: booking),
                SizedBox(height: 16.h),

                // Receipt Proof Card (Loaded / Image / Clean Dropzone)
                if (_isLoadingUrl) ...[
                  Container(
                    width: double.infinity,
                    height: 168.h,
                    decoration: BoxDecoration(
                      color: colors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(18.r),
                      border: Border.all(color: colors.border),
                    ),
                    child: const Center(child: AppLoader()),
                  ),
                ] else if (hasReceiptImage) ...[
                  GestureDetector(
                    onTap: () => _showFullScreenImage(context, resolvedUrl),
                    child: Container(
                      width: double.infinity,
                      height: 210.h,
                      decoration: BoxDecoration(
                        color: colors.surfaceSubtle,
                        borderRadius: BorderRadius.circular(18.r),
                        border: Border.all(color: colors.border),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(17.r),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            AppImage(
                              borderRadius: 0,
                              urlImg: resolvedUrl,
                              width: double.infinity,
                              height: double.infinity,
                              fit: BoxFit.cover,
                              placeholderWidget: const Center(
                                child: AppLoader(),
                              ),
                              errorWidget: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.broken_image_outlined,
                                    color: colors.inkSecondary,
                                    size: 34.sp,
                                  ),
                                  SizedBox(height: 6.h),
                                  AppText(
                                    text: AppStrings.receiptImageLoadError.tr(),
                                    fontSize: 12.sp,
                                    color: colors.inkSecondary,
                                  ),
                                ],
                              ),
                            ),
                            PositionedDirectional(
                              bottom: 10.h,
                              end: 10.w,
                              child: Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 10.w,
                                  vertical: 6.h,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFF0F172A,
                                  ).withValues(alpha: 0.78),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.zoom_in_rounded,
                                      color: Colors.white,
                                      size: 14.sp,
                                    ),
                                    SizedBox(width: 4.w),
                                    AppText(
                                      text: AppStrings.tapToZoomReceipt.tr(),
                                      fontSize: 10.5.sp,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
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
                ] else ...[
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(18.w),
                    decoration: BoxDecoration(
                      color: colors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(18.r),
                      border: Border.all(
                        color: canUploadReceipt
                            ? colors.accent.withValues(alpha: 0.25)
                            : colors.border,
                      ),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 48.w,
                          height: 48.w,
                          decoration: BoxDecoration(
                            color: colors.accentSoft,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            isCash
                                ? Icons.payments_outlined
                                : Icons.receipt_long_outlined,
                            color: colors.accent,
                            size: 24.sp,
                          ),
                        ),
                        SizedBox(height: 10.h),
                        AppText(
                          text: isCash
                              ? AppStrings.cashPaymentAtLounge.tr()
                              : AppStrings.noReceiptImageAttached.tr(),
                          fontSize: 13.5.sp,
                          fontWeight: FontWeight.w700,
                          color: colors.ink,
                          textAlign: TextAlign.center,
                        ),
                        if (canUploadReceipt) ...[
                          SizedBox(height: 14.h),
                          BookingReceiptUpload(
                            bookingId: booking.id,
                            onAttached: (_) {
                              setState(() => _isLoadingUrl = true);
                              _loadReceiptUrl();
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ],

                SizedBox(height: 16.h),

                // High-Contrast Booking Summary Card
                Container(
                  padding: EdgeInsets.all(15.w),
                  decoration: BoxDecoration(
                    color: colors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(18.r),
                    border: Border.all(color: colors.border),
                  ),
                  child: Column(
                    children: [
                      _buildDetailRow(
                        colors: colors,
                        icon: Icons.storefront_rounded,
                        label: AppStrings.loungeVenue.tr(),
                        value: booking.loungeName,
                      ),
                      Divider(color: colors.border, height: 18.h),
                      _buildDetailRow(
                        colors: colors,
                        icon: Icons.confirmation_number_outlined,
                        label: AppStrings.bookingId.tr(),
                        value:
                            '#${booking.id.substring(0, booking.id.length > 8 ? 8 : booking.id.length)}',
                      ),
                      if (senderAccount != null &&
                          senderAccount.isNotEmpty) ...[
                        Divider(color: colors.border, height: 18.h),
                        _buildDetailRow(
                          colors: colors,
                          icon: Icons.phone_android_rounded,
                          label: AppStrings.senderAccount.tr(),
                          value: senderAccount,
                        ),
                      ],
                      if (txRef != null && txRef.isNotEmpty) ...[
                        Divider(color: colors.border, height: 18.h),
                        _buildDetailRow(
                          colors: colors,
                          icon: Icons.pin_outlined,
                          label: AppStrings.transferReference.tr(),
                          value: txRef,
                        ),
                      ],
                      Divider(color: colors.border, height: 18.h),
                      _buildDetailRow(
                        colors: colors,
                        icon: Icons.payments_outlined,
                        label: AppStrings.receiptTotalAmount.tr(),
                        value:
                            '${booking.totalPrice.toStringAsFixed(0)} ${AppStrings.egp.tr()}',
                        valueColor: colors.accent,
                        isBold: true,
                        valueSize: 14.sp,
                      ),
                      Divider(color: colors.border, height: 18.h),
                      _buildDetailRow(
                        colors: colors,
                        icon: Icons.calendar_today_outlined,
                        label: AppStrings.date.tr(),
                        value: booking.date.toAppDateString(
                          locale: context.locale.languageCode,
                        ),
                      ),
                    ],
                  ),
                ),

                SizedBox(height: 18.h),

                // Booking Timeline Section
                BookingTimelineWidget(bookingId: booking.id),

                SizedBox(height: 18.h),

                // Clean Secondary Close Action
                AppButton(
                  content: ButtonContent(label: AppStrings.close.tr()),
                  buttonConfig: ButtonConfig(
                    height: 46.h,
                    backgroundColor: colors.surfaceSunken,
                    borderColor: colors.border,
                    borderRadius: 14.r,
                    textStyle: TextStyle(
                      color: colors.ink,
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  behavior: ButtonBehavior.tap(
                    onTap: () => Navigator.pop(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow({
    required PlaySpotColors colors,
    required IconData icon,
    required String label,
    required String value,
    Color? valueColor,
    bool isBold = false,
    double? valueSize,
  }) {
    return Row(
      children: [
        Icon(icon, color: colors.inkMuted, size: 16.sp),
        SizedBox(width: 8.w),
        AppText(text: label, fontSize: 12.5.sp, color: colors.inkSecondary),
        SizedBox(width: 10.w),
        Expanded(
          child: AppText(
            text: value,
            fontSize: valueSize ?? 12.5.sp,
            fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
            color: valueColor ?? colors.ink,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
