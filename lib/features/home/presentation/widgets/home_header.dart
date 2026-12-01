import 'package:easy_localization/easy_localization.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/app_colors.dart';
import 'package:playspot/art_core/theme/app_sizes.dart';
import 'package:playspot/art_core/theme/play_spot_icons.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/svg_icon/play_spot_svg_icon.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/art_core/widgets/text/font_manager.dart';
import 'package:playspot/art_core/widgets/layout/glass_container.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:playspot/art_core/presentation/locale_cubit.dart';
import '../../../notifications/presentation/notifications_cubit.dart';
import '../../../notifications/presentation/notifications_state.dart';

class HomeHeader extends StatelessWidget {
  final String userName;
  final String currentLocation;
  final List<Map<String, dynamic>> cities;
  final String? selectedCity;
  final int pointsBalance;
  final Function(String?) onCitySelected;

  const HomeHeader({
    super.key,
    required this.userName,
    required this.currentLocation,
    required this.cities,
    required this.selectedCity,
    required this.pointsBalance,
    required this.onCitySelected,
  });

  String _getDisplayName(String fullName) {
    final clean = fullName.trim();
    if (clean.isEmpty) return '';
    return clean.split(' ').first;
  }

  double _lineHeight(
    BuildContext context,
    String text,
    double size, {
    FontWeight weight = FontWeight.bold,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: FontsManager.getStyle(
          context: context,
          fontSize: size,
          fontWeight: weight,
        ),
      ),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final height = painter.height;
    painter.dispose();
    return height;
  }

  double _cityHeight(BuildContext context) {
    final labels = [
      AppStrings.all.tr(),
      ...cities.map((c) => '${c['city'] ?? ''}'),
    ];
    final line = labels
        .map(
          (s) => _lineHeight(
            context,
            s.toUpperCase(),
            10.sp,
            weight: FontWeight.w900,
          ),
        )
        .reduce(math.max);
    return math.max(32.h, line + 8.h + 3);
  }

  /// Match the actual font metrics, text scaling, padding and glass borders.
  /// A fixed 120.h clips the search row on short Arabic phone viewports.
  double expandedHeight(BuildContext context) {
    final greeting = _lineHeight(
      context,
      AppStrings.heyUser.tr(args: [_getDisplayName(userName)]),
      18.sp,
    );
    final location = math.max(
      13.sp,
      _lineHeight(context, currentLocation, 12.sp),
    );
    final identity = greeting + 2.h + location;
    final points = _lineHeight(context, '$pointsBalance', 12.sp) + 16.h + 2;
    final firstRow = math.max(identity, math.max(points, 38.h + 2));
    final searchText =
        TextPainter(
          text: TextSpan(
            text: AppStrings.searchLoungesHint.tr(),
            style: FontsManager.getStyle(
              context: context,
              fontFamily: FontsManager.arabicFontFamily,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(
          maxWidth: math.max(1.0, MediaQuery.sizeOf(context).width - 64.w - 32),
        );
    final search = math.max(48.0, math.max(22.0, searchText.height) + 20.h);
    searchText.dispose();
    final content =
        16.h +
        firstRow +
        10.h +
        search +
        (cities.isEmpty ? 0 : 10.h + _cityHeight(context));
    return math.max(cities.isEmpty ? 120.h : 165.h, content.ceilToDouble());
  }

  @override
  Widget build(BuildContext context) {
    context.watch<LocaleCubit>();
    final displayName = _getDisplayName(userName);

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppText(
                      text: AppStrings.heyUser.tr(args: [displayName]),
                      fontSize: 18.sp,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: 2.h),
                    Row(
                      children: [
                        PlaySpotSvgIcon(
                          PlaySpotIcons.loungePin,
                          size: 15.sp,
                        ),
                        SizedBox(width: 4.w),
                        Expanded(
                          child: AppText(
                            text: currentLocation,
                            fontSize: 12.sp,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.bold,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              SizedBox(width: 10.w),

              _buildTournamentsShortcut(context),

              SizedBox(width: 8.w),

              _buildPointsBadge(context),

              SizedBox(width: 8.w),

              _buildNotificationBell(context),
            ],
          ),

          SizedBox(height: 10.h),

          SizedBox(
            width: double.infinity,
            child: Builder(
              builder: (context) {
                final colors = PlaySpotColors.of(context);
                return FilledButton.tonal(
                  onPressed: () => context.pushNamed(RouterKeys.search),
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.isDark
                        ? AppColors.searchSurface
                        : colors.surface,
                    foregroundColor: colors.isDark
                        ? AppColors.searchInk
                        : colors.inkSecondary,
                    minimumSize: const Size(48, 48),
                    padding: EdgeInsets.symmetric(
                      horizontal: 16.w,
                      vertical: 10.h,
                    ),
                    side: colors.isDark
                        ? BorderSide.none
                        : BorderSide(color: colors.border),
                    elevation: colors.isDark ? 0 : 1,
                    shadowColor: const Color(0xFF4F46E5).withValues(alpha: 0.10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.search_rounded,
                        size: 22,
                        color: colors.isDark
                            ? AppColors.searchInk
                            : colors.accent,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: AppText(
                          text: AppStrings.searchLoungesHint.tr(),
                          fontFamily: FontsManager.arabicFontFamily,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          textAlign: TextAlign.start,
                          color: colors.isDark
                              ? AppColors.searchInk
                              : colors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),

          // Row 3: City Chips List
          if (cities.isNotEmpty) ...[
            SizedBox(height: 10.h),
            SizedBox(
              height: _cityHeight(context),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: cities.length + 1,
                separatorBuilder: (context, index) => SizedBox(width: 8.w),
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return _buildCityChip(context, null, AppStrings.all.tr());
                  }
                  final city = cities[index - 1];
                  return _buildCityChip(context, city['city'], city['city']);
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPointsBadge(BuildContext context) {
    return GestureDetector(
      onTap: () => context.pushNamed(RouterKeys.pointsHistory),
      child: GlassContainer(
        borderRadius: AppSizes.r12,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.stars_rounded, color: AppColors.warning, size: 16.sp),
              SizedBox(width: 4.w),
              AppText(
                text: pointsBalance.toString(),
                fontSize: 12.sp,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTournamentsShortcut(BuildContext context) {
    return GestureDetector(
      onTap: () => context.pushNamed(RouterKeys.tournaments),
      child: GlassContainer(
        borderRadius: AppSizes.r12,
        child: SizedBox(
          width: 38.w,
          height: 38.h,
          child: Center(
            child: PlaySpotSvgIcon(
              PlaySpotIcons.trophy,
              size: 22.sp,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationBell(BuildContext context) {
    return GestureDetector(
      onTap: () => context.pushNamed(RouterKeys.notifications),
      child: GlassContainer(
        borderRadius: AppSizes.r12,
        child: SizedBox(
          width: 38.w,
          height: 38.h,
          child: BlocBuilder<NotificationsCubit, NotificationsState>(
            buildWhen: (previous, current) =>
                previous.unreadCount != current.unreadCount,
            builder: (context, state) {
              return Stack(
                alignment: Alignment.center,
                children: [
                  Icon(
                    TablerIcons.bell,
                    color: Theme.of(context).colorScheme.onSurface,
                    size: 19.sp,
                  ),
                  if (state.unreadCount > 0)
                    Positioned(
                      right: 8.w,
                      top: 8.h,
                      child: Container(
                        width: 7.w,
                        height: 7.h,
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Theme.of(context).colorScheme.primary,
                              blurRadius: 4,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildCityChip(BuildContext context, String? cityValue, String label) {
    final colors = PlaySpotColors.of(context);
    final isSelected = selectedCity == cityValue;
    return GestureDetector(
      onTap: () => onCitySelected(cityValue),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
        decoration: BoxDecoration(
          color: isSelected
              ? (colors.isDark ? colors.accentSoft : colors.accent)
              : colors.surface,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(
            color: isSelected ? colors.accent : colors.border,
            width: 1.2,
          ),
        ),
        child: Center(
          child: AppText(
            text: label.toUpperCase(),
            fontSize: 10.sp,
            fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
            color: isSelected
                ? (colors.isDark ? colors.accent : colors.onAccent)
                : colors.inkSecondary,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }
}


