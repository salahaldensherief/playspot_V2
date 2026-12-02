import 'package:playspot/art_core/app_strings.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/back_button_widget.dart';
import 'package:playspot/art_core/theme/app_sizes.dart';
import 'package:playspot/art_core/widgets/layout/app_state_view.dart';
import 'package:playspot/art_core/widgets/layout/app_loader.dart';
import 'package:playspot/art_core/widgets/layout/sliver_bottom_spacing.dart';
import 'package:playspot/art_core/widgets/layout/safe_bottom_spacer.dart';
import 'package:playspot/art_core/widgets/layout/app_refresh_indicator.dart';
import 'package:playspot/art_core/widgets/cards/lounge_card.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'favorites_cubit.dart';
import 'favorites_state.dart';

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
      body: AppRefreshIndicator(
        onRefresh: () => context.read<FavoritesCubit>().getFavoriteLounges(),
        child: BlocBuilder<FavoritesCubit, FavoritesState>(
          buildWhen: (prev, curr) =>
              prev.status != curr.status ||
              prev.favoriteLounges != curr.favoriteLounges,
          builder: (context, state) {
            if (state.status == FavoritesStatus.loading) {
              return const AppLoader(size: 40);
            }

            if (state.status == FavoritesStatus.failure) {
              return AppStateView.error(
                title: AppStrings.favoritesLoadError.tr(),
                onRetry: () =>
                    context.read<FavoritesCubit>().getFavoriteLounges(),
              );
            }

            if (state.favoriteLounges.isEmpty) {
              return AppStateView.empty(
                title: AppStrings.favoritesEmptyTitle.tr(),
                subtitle: AppStrings.favoritesEmptyDescription.tr(),
                icon: Icons.favorite_border,
              );
            }

            final width = MediaQuery.sizeOf(context).width;
            final textScale = MediaQuery.textScalerOf(context).scale(1);
            final columns = width >= 900
                ? 4
                : width >= 600
                ? 3
                : width < 340 || textScale > 1.3
                ? 1
                : 2;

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
                      final heroTag = 'lounge_${lounge.id}_fav';
                      return LoungeCard(
                        lounge: lounge,
                        heroTag: heroTag,
                        compact: columns > 1,
                        onTap: () {
                          context.pushNamed(
                            RouterKeys.loungeDetails,
                            extra: {'lounge': lounge, 'heroTag': heroTag},
                          );
                        },
                      );
                    }, childCount: state.favoriteLounges.length),
                  ),
                ),
                const SliverBottomSpacing(),
                const SliverSafeBottomSpacer(),
              ],
            );
          },
        ),
      ),
    );
  }
}
