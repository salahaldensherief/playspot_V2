import 'package:cached_network_image/cached_network_image.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/theme/app_sizes.dart';
import 'package:playspot/art_core/utils/lounge_helper.dart';
import 'package:playspot/art_core/widgets/layout/app_loader.dart';
import 'package:playspot/art_core/widgets/lounge/lounge_category_icon.dart';

import '../../../features/home/data/models/lounge_model.dart';
import '../../app_strings.dart';
import '../../theme/app_colors.dart';
import '../../theme/play_spot_icons.dart';
import '../../theme/play_spot_theme.dart';
import '../layout/glass_container.dart';
import '../lounge/lounge_favorite_button.dart';
import '../lounge/lounge_status_badge.dart';
import '../svg_icon/play_spot_svg_icon.dart';
import '../text/app_text.dart';

class LoungeCard extends StatefulWidget {
  final LoungeModel lounge;
  final VoidCallback? onTap;
  final String? heroTag;

  const LoungeCard({super.key, required this.lounge, this.onTap, this.heroTag});

  @override
  State<LoungeCard> createState() => _LoungeCardState();
}

class _LoungeCardState extends State<LoungeCard> {
  bool _isPressed = false;

  /// خصم فعلي (نسبة أكبر من صفر) → هو اللي بيظهر بيه شريط "وفّر X%"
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
        scale: _isPressed ? 0.98 : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOutCubic,
        child: Container(
          decoration: BoxDecoration(
            color: colors.isDark ? null : colors.surface,
            borderRadius: BorderRadius.circular(AppSizes.r16),
            border: Border.all(
              color: colors.isDark
                  ? AppColors.withOpacity(AppColors.neonBlue, 0.2)
                  : colors.border,
              width: 1,
            ),
            boxShadow: colors.isDark
                ? [
                    BoxShadow(
                      color: AppColors.withOpacity(Colors.black, 0.35),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : colors.cardShadow,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppSizes.r16),
            child: colors.isDark
                ? _buildDarkCardLayout(context, lounge)
                : _buildLightCardLayout(context, lounge, colors),
          ),
        ),
      ),
    );
  }

  Widget _buildLightCardLayout(
    BuildContext context,
    LoungeModel lounge,
    PlaySpotColors colors,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              Hero(
                tag: widget.heroTag ?? 'lounge_image_${lounge.id}',
                child: _buildImageWidget(lounge.imageUrl, colors),
              ),
              Positioned.directional(
                textDirection: Directionality.of(context),
                top: AppSizes.s8,
                start: AppSizes.w8,
                child: LoungeFavoriteButton(loungeId: lounge.id),
              ),
              Positioned.directional(
                textDirection: Directionality.of(context),
                top: AppSizes.s8,
                end: AppSizes.w8,
                child: LoungeStatusBadge(isOpen: lounge.isOpen),
              ),
              if (_hasDiscount)
                Positioned.directional(
                  textDirection: Directionality.of(context),
                  bottom: 0,
                  start: 0,
                  child: _buildSavingsStrip(context),
                ),
            ],
          ),
        ),
        Container(
          color: colors.surface,
          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              AppText(
                text: lounge.name,
                fontSize: 13.sp,
                fontWeight: FontWeight.bold,
                color: colors.ink,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              3.verticalSpace,
              _buildRatingAndLocation(colors),
              6.verticalSpace,
              _buildAmenitiesAndPrice(colors),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDarkCardLayout(BuildContext context, LoungeModel lounge) {
    final colors = PlaySpotColors.of(context);
    return Stack(
      children: [
        // 1. Full-Cover Image
        Positioned.fill(
          child: Hero(
            tag: widget.heroTag ?? 'lounge_image_${lounge.id}',
            child: _buildImageWidget(lounge.imageUrl, colors),
          ),
        ),

        // 2. Gradient Overlay for readability
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.withOpacity(Colors.black, 0.25),
                  Colors.transparent,
                  AppColors.withOpacity(Colors.black, 0.55),
                  AppColors.withOpacity(Colors.black, 0.92),
                ],
                stops: const [0.0, 0.25, 0.6, 1.0],
              ),
            ),
          ),
        ),

        // 3. Top Badges
        Positioned.directional(
          textDirection: Directionality.of(context),
          top: AppSizes.s8,
          start: AppSizes.w8,
          child: LoungeFavoriteButton(loungeId: lounge.id),
        ),
        Positioned.directional(
          textDirection: Directionality.of(context),
          top: AppSizes.s8,
          end: AppSizes.w8,
          child: LoungeStatusBadge(isOpen: lounge.isOpen),
        ),

        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_hasDiscount) _buildSavingsStrip(context),

              GlassContainer(
                borderRadius: AppSizes.r16,
                color: Colors.black.withValues(alpha: 0.35),
                borderColor: Colors.white.withValues(alpha: 0.14),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 8.w,
                    vertical: 5.h,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppText(
                        text: lounge.name,
                        fontSize: 13.sp,
                        fontWeight: FontWeight.bold,
                        color: AppColors.white,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      2.verticalSpace,
                      _buildRatingAndLocation(colors),
                      4.verticalSpace,
                      _buildAmenitiesAndPrice(colors),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// شريط صغير ملزوق في حرف الـ glass panel من فوق: "وفّر 20%"
  Widget _buildSavingsStrip(BuildContext context) {
    final int percent = widget.lounge.discountPercentage.toInt();
    final String label = AppStrings.saveAmount.tr(args: ['$percent%']);

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        // بنبعده عن الطرف بقدر انحناء الـ panel عشان يركب عليه مظبوط
        margin: EdgeInsetsDirectional.only(start: AppSizes.r16),
        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
        decoration: BoxDecoration(
          color: AppColors.withOpacity(AppColors.success, 0.95),
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(AppSizes.r8),
            topRight: Radius.circular(AppSizes.r8),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.local_offer_rounded, size: 9.sp, color: Colors.black),
            3.horizontalSpace,
            AppText(
              text: label,
              fontSize: 8.sp,
              fontWeight: FontWeight.bold,
              color: Colors.black,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRatingAndLocation(PlaySpotColors colors) {
    final lounge = widget.lounge;
    final isArabic = context.locale.languageCode == 'ar';

    final String ratingDisplay = lounge.rating > 0
        ? lounge.rating.toStringAsFixed(1)
        : "--";

    final String locationText = (lounge.city != null && lounge.city!.isNotEmpty)
        ? lounge.city!
        : (lounge.location ?? '');

    final String distanceText = lounge.getFormattedDistance(isArabic: isArabic);
    final ratingColor = colors.isDark ? AppColors.warning : colors.warning;
    final accentColor = colors.isDark ? AppColors.neonBlue : colors.accent;
    final locationColor = colors.isDark
        ? AppColors.withOpacity(AppColors.white, 0.8)
        : colors.inkSecondary;

    return Row(
      children: [
        // Star Rating
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.star_rounded, color: ratingColor, size: 12.sp),
            2.horizontalSpace,
            AppText(
              text: ratingDisplay,
              fontSize: 9.sp,
              fontWeight: FontWeight.bold,
              color: ratingColor,
            ),
          ],
        ),
        4.horizontalSpace,
        // Location (City/Address) + Distance in Expanded Row
        if (locationText.isNotEmpty || distanceText.isNotEmpty)
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Icon(
                  Icons.location_on_rounded,
                  color: accentColor,
                  size: 11.sp,
                ),
                2.horizontalSpace,
                if (locationText.isNotEmpty) ...[
                  Flexible(
                    child: AppText(
                      text: locationText,
                      fontSize: 9.sp,
                      color: locationColor,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                    ),
                  ),
                  if (distanceText.isNotEmpty)
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 2.w),
                      child: AppText(
                        text: "•",
                        fontSize: 8.sp,
                        color: colors.inkMuted,
                      ),
                    ),
                ],
                if (distanceText.isNotEmpty)
                  AppText(
                    text: distanceText,
                    fontSize: 9.sp,
                    fontWeight: FontWeight.bold,
                    color: accentColor,
                    maxLines: 1,
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildAmenitiesAndPrice(PlaySpotColors colors) {
    final lounge = widget.lounge;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Category Icons
        Row(
          children: [
            if (lounge.categoryIcons.isNotEmpty)
              ...lounge.categoryIcons
                  .take(3)
                  .map(
                    (iconKey) => LoungeCategoryIcon(
                      icon: LoungeHelper.getIconFromKey(iconKey),
                    ),
                  )
            else ...[
              const LoungeCategoryIcon(icon: Icons.videogame_asset_outlined),
              const LoungeCategoryIcon(icon: Icons.computer_outlined),
            ],
          ],
        ),
        // Price Tag Pill
        _buildPriceInfo(colors),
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
    final accentColor = colors.isDark ? AppColors.neonBlue : colors.accent;
    final successColor = colors.isDark ? AppColors.success : colors.success;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
      decoration: BoxDecoration(
        color: hasDiscount
            ? successColor.withValues(alpha: colors.isDark ? 0.18 : 0.12)
            : (colors.isDark
                ? AppColors.withOpacity(AppColors.neonBlue, 0.18)
                : colors.accentSoft),
        borderRadius: BorderRadius.circular(AppSizes.r6),
        border: Border.all(
          color: hasDiscount
              ? successColor.withValues(alpha: colors.isDark ? 0.5 : 0.3)
              : accentColor.withValues(alpha: colors.isDark ? 0.4 : 0.25),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppText(
            text: "${AppStrings.from.tr()} ",
            fontSize: 7.sp,
            color: colors.isDark
                ? AppColors.withOpacity(AppColors.white, 0.7)
                : colors.inkSecondary,
          ),
          if (hasDiscount) ...[
            AppText(
              text: "${lounge.pricePerHour.toInt()}",
              style: TextStyle(
                fontSize: 8.sp,
                color: colors.isDark
                    ? AppColors.withOpacity(AppColors.white, 0.5)
                    : colors.inkMuted,
                decoration: TextDecoration.lineThrough,
              ),
            ),
            3.horizontalSpace,
          ],
          AppText(
            text: "${discountedPrice.toInt()}",
            fontSize: 11.sp,
            fontWeight: FontWeight.w900,
            color: hasDiscount ? successColor : accentColor,
          ),
          AppText(
            text: " ${AppStrings.egp.tr()}",
            fontSize: 7.sp,
            color: hasDiscount ? successColor : accentColor,
            fontWeight: FontWeight.bold,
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
      imageUrl: "$rawUrl?width=400&quality=80",
      fit: BoxFit.cover,
      memCacheWidth: 350,
      memCacheHeight: 430,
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
        gradient: colors.metallicHeaderGradient,
      ),
      child: Center(
        child: Container(
          padding: EdgeInsets.all(10.w),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.onDarkSurface.withValues(alpha: 0.08),
            border: Border.all(
              color: colors.onDarkSurface.withValues(alpha: 0.14),
            ),
          ),
          child: PlaySpotSvgIcon(
            PlaySpotIcons.gamepad,
            size: 38.sp,
          ),
        ),
      ),
    );
  }
}
