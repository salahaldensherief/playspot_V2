import 'package:cached_network_image/cached_network_image.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/theme/play_spot_icons.dart';
import 'package:playspot/art_core/utils/lounge_helper.dart';
import 'package:playspot/art_core/widgets/layout/app_loader.dart';
import 'package:playspot/art_core/widgets/lounge/lounge_category_icon.dart';
import 'package:playspot/art_core/widgets/svg_icon/play_spot_svg_icon.dart';

import '../../../features/home/data/models/lounge_model.dart';
import '../../app_strings.dart';
import '../../theme/play_spot_theme.dart';
import '../badges/play_spot_status_pill.dart';
import '../lounge/lounge_favorite_button.dart';
import '../lounge/lounge_status_badge.dart';
import '../text/app_text.dart';

class LoungeCard extends StatefulWidget {
  final LoungeModel lounge;
  final VoidCallback? onTap;
  final String? heroTag;
  final bool compact;

  const LoungeCard({
    super.key,
    required this.lounge,
    this.onTap,
    this.heroTag,
    this.compact = false,
  });

  @override
  State<LoungeCard> createState() => _LoungeCardState();
}

class _LoungeCardState extends State<LoungeCard> {
  bool _isPressed = false;

  bool get _hasDiscount =>
      widget.lounge.isDiscountActive && widget.lounge.discountPercentage > 0;

  @override
  Widget build(BuildContext context) {
    final lounge = widget.lounge;
    final colors = PlaySpotColors.of(context);

    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _isPressed ? 0.985 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: Container(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(18.r),
            border: Border.all(color: colors.border, width: 1),
            boxShadow: colors.cardShadow,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(17.r),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Editorial Hero Cover (fixed 110.h in compact grid mode)
                if (widget.compact)
                  SizedBox(
                    height: 110.h,
                    child: _buildCoverStack(context, lounge, colors),
                  )
                else
                  Expanded(child: _buildCoverStack(context, lounge, colors)),

                // 2. Clean Editorial Content Body
                if (widget.compact)
                  _buildCompactBody(context, lounge, colors)
                else
                  _buildFullBody(context, lounge, colors),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCoverStack(
    BuildContext context,
    LoungeModel lounge,
    PlaySpotColors colors,
  ) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Hero(
          tag: widget.heroTag ?? 'lounge_image_${lounge.id}',
          child: _buildImageWidget(lounge.imageUrl, colors),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.14),
                  Colors.transparent,
                  Colors.black.withValues(alpha: 0.30),
                ],
                stops: const [0.0, 0.5, 1.0],
              ),
            ),
          ),
        ),
        PositionedDirectional(
          top: widget.compact ? 4.h : 6.h,
          start: widget.compact ? 4.w : 6.w,
          child: LoungeFavoriteButton(loungeId: lounge.id),
        ),
        PositionedDirectional(
          top: widget.compact ? 10.h : 12.h,
          end: widget.compact ? 10.w : 12.w,
          child: LoungeStatusBadge(isOpen: lounge.isOpen),
        ),
        if (_hasDiscount)
          PositionedDirectional(
            bottom: 10.h,
            start: widget.compact ? 10.w : 12.w,
            child: _buildSavingsBadge(context, colors),
          ),
      ],
    );
  }

  /// Screen 09 (Favorites 2-col Grid) & Home 2x2 Grid exact body anatomy.
  Widget _buildCompactBody(
    BuildContext context,
    LoungeModel lounge,
    PlaySpotColors colors,
  ) {
    final city = lounge.city?.trim() ?? '';
    final locationText = city.isNotEmpty ? city : (lounge.location ?? '');
    final double discountedPrice = _hasDiscount
        ? lounge.pricePerHour * (1 - (lounge.discountPercentage / 100))
        : lounge.pricePerHour;
    final priceColor = _hasDiscount
        ? colors.success
        : (colors.isDark ? colors.secondaryAccent : colors.accent);
    final priceBg = _hasDiscount ? colors.successSoft : colors.accentSoft;

    return Expanded(
      child: Container(
        color: colors.surface,
        padding: EdgeInsets.all(11.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                AppText(
                  text: lounge.name,
                  fontSize: 13.5.sp,
                  fontWeight: FontWeight.w800,
                  color: colors.ink,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                SizedBox(height: 3.h),
                Row(
                  children: [
                    if (lounge.rating > 0) ...[
                      Icon(
                        Icons.star_rounded,
                        size: 12.sp,
                        color: colors.warning,
                      ),
                      SizedBox(width: 2.w),
                      AppText(
                        text: lounge.rating.toStringAsFixed(1),
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w700,
                        color: colors.inkSecondary,
                      ),
                      if (locationText.isNotEmpty)
                        AppText(
                          text: ' · ',
                          fontSize: 11.sp,
                          color: colors.inkMuted,
                        ),
                    ],
                    if (locationText.isNotEmpty)
                      Expanded(
                        child: AppText(
                          text: locationText,
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w600,
                          color: colors.inkMuted,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                ),
              ],
            ),
            PlaySpotStatusPill(
              label: lounge.pricePerHour <= 0
                  ? AppStrings.priceOnRequest.tr()
                  : '${AppStrings.from.tr()} ${discountedPrice.toInt()} ${AppStrings.egp.tr()}',
              foregroundColor: priceColor,
              backgroundColor: priceBg,
              fontSize: 10.5,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFullBody(
    BuildContext context,
    LoungeModel lounge,
    PlaySpotColors colors,
  ) {
    return Container(
      color: colors.surface,
      padding: EdgeInsets.fromLTRB(14.w, 12.h, 14.w, 12.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: AppText(
                  text: lounge.name,
                  fontSize: 15.5.sp,
                  fontWeight: FontWeight.w800,
                  color: colors.ink,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (lounge.rating > 0) ...[
                SizedBox(width: 8.w),
                Container(
                  padding: EdgeInsetsDirectional.symmetric(
                    horizontal: 8.w,
                    vertical: 3.h,
                  ),
                  decoration: BoxDecoration(
                    color: colors.warningSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.star_rounded,
                        color: colors.warning,
                        size: 13.sp,
                      ),
                      SizedBox(width: 2.w),
                      AppText(
                        text: lounge.rating.toStringAsFixed(1),
                        fontSize: 11.5.sp,
                        fontWeight: FontWeight.w800,
                        color: colors.warning,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          SizedBox(height: 5.h),
          _buildLocationRow(colors),
          SizedBox(height: 10.h),
          Divider(color: colors.border, height: 1),
          SizedBox(height: 10.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  if (lounge.categoryIcons.isNotEmpty)
                    ...lounge.categoryIcons
                        .take(4)
                        .map(
                          (iconKey) => LoungeCategoryIcon(
                            icon: LoungeHelper.getIconFromKey(iconKey),
                          ),
                        )
                  else ...[
                    const LoungeCategoryIcon(
                      icon: Icons.videogame_asset_outlined,
                    ),
                    const LoungeCategoryIcon(icon: Icons.computer_outlined),
                  ],
                ],
              ),
              Flexible(child: _buildPriceInfo(colors)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSavingsBadge(BuildContext context, PlaySpotColors colors) {
    final int percent = widget.lounge.discountPercentage.toInt();
    final String label = AppStrings.saveAmount.tr(args: ['$percent%']);

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: colors.success,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.local_offer_rounded, size: 11.sp, color: colors.onAccent),
          SizedBox(width: 4.w),
          AppText(
            text: label,
            fontSize: 11.sp,
            fontWeight: FontWeight.w800,
            color: colors.onAccent,
          ),
        ],
      ),
    );
  }

  Widget _buildLocationRow(PlaySpotColors colors) {
    final lounge = widget.lounge;
    final isArabic = context.locale.languageCode == 'ar';
    final city = lounge.city?.trim() ?? '';
    final locationText = city.isNotEmpty ? city : (lounge.location ?? '');
    final distanceText = lounge.getFormattedDistance(isArabic: isArabic);

    if (locationText.isEmpty && distanceText.isEmpty) {
      return const SizedBox.shrink();
    }

    return Row(
      children: [
        PlaySpotSvgIcon(PlaySpotIcons.loungePin, size: 15.sp),
        SizedBox(width: 5.w),
        if (locationText.isNotEmpty)
          Flexible(
            child: AppText(
              text: locationText,
              fontSize: 12.5.sp,
              fontWeight: FontWeight.w500,
              color: colors.inkSecondary,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        if (locationText.isNotEmpty && distanceText.isNotEmpty)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 6.w),
            child: AppText(text: '•', fontSize: 12.sp, color: colors.inkMuted),
          ),
        if (distanceText.isNotEmpty)
          AppText(
            text: distanceText,
            fontSize: 12.5.sp,
            fontWeight: FontWeight.w700,
            color: colors.accent,
            maxLines: 1,
          ),
      ],
    );
  }

  Widget _buildPriceInfo(PlaySpotColors colors) {
    final lounge = widget.lounge;
    final bool hasDiscount =
        lounge.isDiscountActive && lounge.discountPercentage > 0;
    final double discountedPrice = hasDiscount
        ? lounge.pricePerHour * (1 - (lounge.discountPercentage / 100))
        : lounge.pricePerHour;
    final fg = hasDiscount
        ? colors.success
        : (colors.isDark ? colors.secondaryAccent : colors.accent);
    final bg = hasDiscount ? colors.successSoft : colors.accentSoft;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: lounge.pricePerHour <= 0
            ? [
                AppText(
                  text: AppStrings.priceOnRequest.tr(),
                  fontSize: 11.5.sp,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ]
            : [
                AppText(
                  text: '${AppStrings.from.tr()} ',
                  fontSize: 10.5.sp,
                  color: colors.inkSecondary,
                  fontWeight: FontWeight.w600,
                ),
                if (hasDiscount) ...[
                  AppText(
                    text: '${lounge.pricePerHour.toInt()}',
                    style: TextStyle(
                      fontSize: 10.5.sp,
                      color: colors.inkMuted,
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                  SizedBox(width: 4.w),
                ],
                AppText(
                  text: '${discountedPrice.toInt()}',
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w900,
                  color: fg,
                ),
                AppText(
                  text: ' ${AppStrings.egp.tr()}',
                  fontSize: 10.5.sp,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ],
      ),
    );
  }

  Widget _buildImageWidget(String? rawUrl, PlaySpotColors colors) {
    if (rawUrl == null ||
        rawUrl.trim().isEmpty ||
        !rawUrl.trim().startsWith('http')) {
      return _buildImagePlaceholder(colors);
    }
    return CachedNetworkImage(
      imageUrl: '$rawUrl?width=720&quality=82',
      fit: BoxFit.cover,
      memCacheWidth: 720,
      memCacheHeight: 400,
      placeholder: (context, url) => Container(
        color: colors.surfaceSunken,
        child: const Center(child: AppLoader(size: 24, strokeWidth: 2)),
      ),
      errorWidget: (context, url, error) => _buildImagePlaceholder(colors),
    );
  }

  Widget _buildImagePlaceholder(PlaySpotColors colors) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: colors.isDark
              ? const [Color(0xFF191B2C), Color(0xFF0D0E14)]
              : const [Color(0xFF312E81), Color(0xFF1E1B4B), Color(0xFF0D0E14)],
        ),
      ),
      child: Center(
        child: Container(
          padding: EdgeInsets.all(14.w),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.onDarkSurface.withValues(alpha: 0.1),
            border: Border.all(
              color: colors.onDarkSurface.withValues(alpha: 0.18),
            ),
          ),
          child: PlaySpotSvgIcon(
            PlaySpotIcons.gamepad,
            size: 38.sp,
            color: colors.onDarkSurface.withValues(alpha: 0.92),
          ),
        ),
      ),
    );
  }
}
