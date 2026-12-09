import 'package:playspot/art_core/app_strings.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/helper/screens_size_handler.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/back_button_widget.dart';
import 'package:playspot/art_core/theme/app_sizes.dart';
import 'package:playspot/art_core/widgets/badges/play_spot_status_pill.dart';
import 'package:playspot/art_core/widgets/layout/app_state_view.dart';
import 'package:playspot/art_core/widgets/layout/app_loader.dart';
import 'package:playspot/art_core/widgets/layout/sliver_bottom_spacing.dart';
import 'package:playspot/art_core/widgets/layout/safe_bottom_spacer.dart';
import 'package:playspot/art_core/widgets/layout/app_refresh_indicator.dart';
import 'package:playspot/art_core/widgets/cards/lounge_card.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/core/services/network_connectivity_service.dart';
import 'favorites_cubit.dart';
import 'favorites_state.dart';

/// The wishlist.
///
/// Following a lounge is the same object as loving it (decision D1), so this is
/// the existing favourites screen rather than a second, near-identical one. What
/// is new here is the per-lounge notification state: a muted lounge is marked,
/// and the mark is the way back into that lounge's notification settings.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  @override
  void initState() {
    super.initState();
    context.read<FavoritesCubit>().getFavoriteLounges();
  }

  void _openFollowSettings(String loungeId, String loungeName) {
    context.pushNamed(
      RouterKeys.loungeNotificationSettings,
      extra: {'loungeId': loungeId, 'loungeName': loungeName},
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(
        backgroundColor: colors.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: const BackButtonWidget(),
        title: AppText(
          text: AppStrings.favoritesTitle.tr(),
          color: colors.ink,
          fontSize: 18.sp,
          fontWeight: FontWeight.w800,
        ),
      ),
      body: ValueListenableBuilder<bool>(
        valueListenable: NetworkConnectivityService().isConnectedNotifier,
        builder: (context, isConnected, child) {
          return Column(
            children: [
              if (!isConnected) const _OfflineBanner(),
              Expanded(
                child: AppRefreshIndicator(
                  onRefresh: () =>
                      context.read<FavoritesCubit>().getFavoriteLounges(),
                  child: BlocBuilder<FavoritesCubit, FavoritesState>(
                    buildWhen: (prev, curr) =>
                        prev.status != curr.status ||
                        prev.favoriteLounges != curr.favoriteLounges ||
                        prev.preferences != curr.preferences,
                    builder: (context, state) {
                      if (state.status == FavoritesStatus.loading) {
                        return const AppLoader(size: 40);
                      }

                      if (state.status == FavoritesStatus.failure) {
                        return AppStateView.error(
                          title: AppStrings.favoritesLoadError.tr(),
                          onRetry: () => context
                              .read<FavoritesCubit>()
                              .getFavoriteLounges(),
                        );
                      }

                      if (state.favoriteLounges.isEmpty) {
                        // Offline and empty is not the same as empty: saying
                        // "no favourites yet" to someone with no connection is a
                        // lie that makes them think their list was lost.
                        return AppStateView.empty(
                          title: isConnected
                              ? AppStrings.favoritesEmptyTitle.tr()
                              : AppStrings.wishlistOfflineEmptyTitle.tr(),
                          subtitle: isConnected
                              ? AppStrings.favoritesEmptyDescription.tr()
                              : AppStrings.wishlistOfflineEmptyDesc.tr(),
                          icon: isConnected
                              ? Icons.favorite_border
                              : Icons.wifi_off_rounded,
                        );
                      }

                      return _buildGrid(context, state);
                    },
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildGrid(BuildContext context, FavoritesState state) {
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final columns = DeviceTypeHelper.gridColumnCount(
      context,
      textScale: textScale,
    );

    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.all(AppSizes.screenPadding),
          sliver: SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: AppSizes.w12,
              mainAxisSpacing: AppSizes.s12,
              mainAxisExtent: columns == 1 ? 250.h : 206.h,
            ),
            delegate: SliverChildBuilderDelegate((context, index) {
              final lounge = state.favoriteLounges[index];
              final preferences = state.preferencesFor(lounge.id);
              final heroTag = 'lounge_${lounge.id}_fav';

              return Stack(
                children: [
                  Positioned.fill(
                    child: LoungeCard(
                      lounge: lounge,
                      heroTag: heroTag,
                      compact: columns > 1,
                      onTap: () {
                        context.pushNamed(
                          RouterKeys.loungeDetails,
                          extra: {'lounge': lounge, 'heroTag': heroTag},
                        );
                      },
                    ),
                  ),
                  if (preferences.isMuted)
                    PositionedDirectional(
                      bottom: 8.h,
                      end: 8.w,
                      child: Semantics(
                        button: true,
                        label: AppStrings.notificationMuteAction.tr(),
                        child: GestureDetector(
                          onTap: () =>
                              _openFollowSettings(lounge.id, lounge.name),
                          child: PlaySpotStatusPill(
                            label: AppStrings.wishlistMutedBadge.tr(),
                            foregroundColor: PlaySpotColors.of(
                              context,
                            ).inkMuted,
                            backgroundColor: PlaySpotColors.of(
                              context,
                            ).surfaceSubtle,
                            fontSize: 9.5,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            }, childCount: state.favoriteLounges.length),
          ),
        ),
        const SliverBottomSpacing(),
        const SliverSafeBottomSpacer(),
      ],
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Container(
      width: double.infinity,
      margin: EdgeInsets.fromLTRB(16.w, 4.h, 16.w, 8.h),
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 9.h),
      decoration: BoxDecoration(
        color: colors.warning.withValues(alpha: colors.isDark ? 0.16 : 0.10),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: colors.warning.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.wifi_off_rounded, size: 15.sp, color: colors.warning),
          SizedBox(width: 8.w),
          Expanded(
            child: AppText(
              text: AppStrings.wishlistOfflineNotice.tr(),
              fontSize: 11.5.sp,
              color: colors.inkSecondary,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
