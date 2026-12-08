import 'package:easy_localization/easy_localization.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_icons.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/svg_icon/play_spot_svg_icon.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/art_core/widgets/text/font_manager.dart';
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
  final bool showTurnOnLocation;
  final VoidCallback? onTurnOnLocation;
  final bool isManualCitySelection;
  final VoidCallback? onEnableAutoCity;

  const HomeHeader({
    super.key,
    required this.userName,
    required this.currentLocation,
    required this.cities,
    required this.selectedCity,
    required this.pointsBalance,
    required this.onCitySelected,
    this.showTurnOnLocation = false,
    this.onTurnOnLocation,
    this.isManualCitySelection = false,
    this.onEnableAutoCity,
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
    final firstRow = math.max(
      identity,
      math.max(points, math.max(48.0, 38.w + 2)),
    );
    final searchText =
        TextPainter(
          text: TextSpan(
            text: AppStrings.searchLoungesHint.tr(),
            style: FontsManager.getStyle(
              context: context,
              fontFamily: FontsManager.getFontFamily(context),
              fontSize: 14,
              fontWeight: FontWeight.w500,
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
    final colors = PlaySpotColors.of(context);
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
                      fontWeight: FontWeight.w800,
                      color: colors.ink,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: 2.h),
                    InkWell(
                      key: showTurnOnLocation
                          ? const Key('home_turn_on_location_row')
                          : null,
                      onTap: showTurnOnLocation ? onTurnOnLocation : null,
                      borderRadius: BorderRadius.circular(8.r),
                      child: Row(
                        children: [
                          PlaySpotSvgIcon(PlaySpotIcons.loungePin, size: 14.sp),
                          SizedBox(width: 4.w),
                          Expanded(
                            child: AppText(
                              text: showTurnOnLocation
                                  ? '${AppStrings.turnOnLocation.tr()} · $currentLocation'
                                  : currentLocation,
                              fontSize: 12.sp,
                              color: showTurnOnLocation
                                  ? colors.accent
                                  : colors.inkSecondary,
                              fontWeight: FontWeight.w600,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(width: 8.w),

              _buildTournamentsShortcut(context, colors),

              SizedBox(width: 6.w),

              _buildPointsBadge(context, colors),

              SizedBox(width: 6.w),

              _buildNotificationBell(context, colors),
            ],
          ),

          SizedBox(height: 10.h),

          SizedBox(
            width: double.infinity,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => context.pushNamed(RouterKeys.search),
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 46),
                  padding: EdgeInsets.symmetric(
                    horizontal: 14.w,
                    vertical: 11.h,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: colors.border),
                    boxShadow: colors.cardShadow,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.search_rounded,
                        size: 19.sp,
                        color: colors.isDark
                            ? colors.secondaryAccent
                            : colors.accent,
                      ),
                      SizedBox(width: 10.w),
                      Expanded(
                        child: AppText(
                          text: AppStrings.searchLoungesHint.tr(),
                          fontFamily: FontsManager.getFontFamily(context),
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w500,
                          textAlign: TextAlign.start,
                          color: colors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Row 3: City Chips List
          if (cities.isNotEmpty) ...[
            SizedBox(height: 10.h),
            SizedBox(
              height: _cityHeight(context),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount:
                    cities.length +
                    1 +
                    (isManualCitySelection && onEnableAutoCity != null ? 1 : 0),
                separatorBuilder: (context, index) => SizedBox(width: 8.w),
                itemBuilder: (context, index) {
                  final showAutoChip =
                      isManualCitySelection && onEnableAutoCity != null;
                  if (showAutoChip && index == 0) {
                    return InkWell(
                      key: const Key('home_auto_city_chip'),
                      onTap: onEnableAutoCity,
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 14.w,
                          vertical: 4.h,
                        ),
                        decoration: BoxDecoration(
                          color: colors.accentSoft,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: colors.accent),
                        ),
                        alignment: Alignment.center,
                        child: AppText(
                          text: AppStrings.automaticCity.tr().toUpperCase(),
                          fontSize: 10.sp,
                          fontWeight: FontWeight.w900,
                          color: colors.accent,
                        ),
                      ),
                    );
                  }
                  final adjustedIndex = showAutoChip ? index - 1 : index;
                  if (adjustedIndex == 0) {
                    return _buildCityChip(context, null, AppStrings.all.tr());
                  }
                  final city = cities[adjustedIndex - 1];
                  return _buildCityChip(context, city['city'], city['city']);
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPointsBadge(BuildContext context, PlaySpotColors colors) {
    return GestureDetector(
      onTap: () => context.pushNamed(RouterKeys.pointsHistory),
      child: Container(
        height: 38.w,
        padding: EdgeInsets.symmetric(horizontal: 10.w),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: colors.border),
          boxShadow: colors.isDark ? const [] : colors.cardShadow,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.stars_rounded, color: colors.warning, size: 16.sp),
            SizedBox(width: 4.w),
            AppText(
              text: pointsBalance.toString(),
              fontSize: 12.sp,
              fontWeight: FontWeight.w800,
              color: colors.ink,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTournamentsShortcut(
    BuildContext context,
    PlaySpotColors colors,
  ) {
    return Semantics(
      button: true,
      label: AppStrings.tournaments.tr(),
      child: SizedBox(
        width: 48,
        height: 48,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => context.pushNamed(RouterKeys.tournaments),
          child: Center(
            child: Container(
              width: 38.w,
              height: 38.w,
              decoration: BoxDecoration(
                color: colors.surface,
                shape: BoxShape.circle,
                border: Border.all(color: colors.border),
                boxShadow: colors.isDark ? const [] : colors.cardShadow,
              ),
              child: Center(
                child: PlaySpotSvgIcon(PlaySpotIcons.trophy, size: 19.sp),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationBell(BuildContext context, PlaySpotColors colors) {
    return Semantics(
      button: true,
      label: AppStrings.notifications.tr(),
      child: SizedBox(
        width: 48,
        height: 48,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => context.pushNamed(RouterKeys.notifications),
          child: Center(
            child: Container(
              width: 38.w,
              height: 38.w,
              decoration: BoxDecoration(
                color: colors.surface,
                shape: BoxShape.circle,
                border: Border.all(color: colors.border),
                boxShadow: colors.isDark ? const [] : colors.cardShadow,
              ),
              child: BlocBuilder<NotificationsCubit, NotificationsState>(
                buildWhen: (previous, current) =>
                    previous.unreadCount != current.unreadCount,
                builder: (context, state) {
                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(TablerIcons.bell, color: colors.ink, size: 18.sp),
                      if (state.unreadCount > 0)
                        PositionedDirectional(
                          end: 8.w,
                          top: 8.h,
                          child: Container(
                            width: 7.w,
                            height: 7.w,
                            decoration: BoxDecoration(
                              color: colors.danger,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: colors.surface,
                                width: 1.2,
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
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
        duration: const Duration(milliseconds: 220),
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
        decoration: BoxDecoration(
          color: isSelected ? colors.accent : colors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: isSelected ? colors.accent : colors.border),
        ),
        child: Center(
          child: AppText(
            text: label,
            fontSize: 11.sp,
            fontWeight: FontWeight.w700,
            color: isSelected ? colors.onAccent : colors.inkSecondary,
          ),
        ),
      ),
    );
  }
}
