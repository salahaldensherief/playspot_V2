import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/art_core/widgets/lounge/lounge_favorite_button.dart';
import 'package:playspot/features/favorites/presentation/favorites_cubit.dart';
import '../lounge_details_cubit.dart';
import '../lounge_details_state.dart';
import 'lounge_hero_header.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/back_button_widget.dart';
import 'package:playspot/features/home/data/models/lounge_model.dart';
import 'lounge_header_title.dart';
import 'lounge_gallery_action.dart';

class LoungeDetailsAppBar extends StatelessWidget {
  final LoungeModel? lounge;
  final String? heroTag;
  const LoungeDetailsAppBar({super.key, this.lounge, this.heroTag});

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<LoungeDetailsCubit, LoungeDetailsState>(
        buildWhen: (previous, current) => previous.lounge != current.lounge,
        builder: (context, state) {
          final currentLounge = state.lounge ?? lounge;
          return SliverAppBar(
            pinned: true,
            stretch: true,
            expandedHeight: currentLounge == null
                ? null
                : (currentLounge.galleryImages.isEmpty ? 160.0 : 240.0) +
                      60.0 *
                          (MediaQuery.textScalerOf(context).scale(1) - 1).clamp(
                            0.0,
                            1.0,
                          ),
            backgroundColor: PlaySpotColors.of(context).surface,
            surfaceTintColor: Colors.transparent,
            leadingWidth: 64,
            leading: const Padding(
              padding: EdgeInsets.all(8),
              child: BackButtonWidget(),
            ),
            actions: currentLounge == null
                ? null
                : [
                    // Reuses the same heart the lounge card uses, so the two
                    // surfaces can never disagree about whether a lounge is
                    // followed.
                    LoungeFavoriteButton(loungeId: currentLounge.id),
                    _FollowSettingsAction(lounge: currentLounge),
                    SizedBox(width: 4.w),
                  ],
            flexibleSpace: currentLounge == null
                ? null
                : FlexibleSpaceBar(
                    centerTitle: true,
                    title: LayoutBuilder(
                      builder: (context, constraints) =>
                          constraints.maxHeight < 120
                          ? LoungeHeaderTitle(initialLounge: currentLounge)
                          : const SizedBox.shrink(),
                    ),
                    background: Semantics(
                      button: currentLounge.galleryImages.isNotEmpty,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: currentLounge.galleryImages.isEmpty
                            ? null
                            : () => LoungeGalleryAction.openGallery(
                                context,
                                currentLounge,
                                heroTag,
                              ),
                        child: LoungeHeroHeader(
                          lounge: currentLounge,
                          heroTag:
                              heroTag ?? 'lounge_image_${currentLounge.id}',
                        ),
                      ),
                    ),
                  ),
          );
        },
      );
}

/// Bell in the lounge header. Same 32.w circle, fill and border as
/// [LoungeFavoriteButton] so the two actions read as one pair.
///
/// Shows a struck-through bell when the user has muted this lounge, which is the
/// only place outside settings where that state is visible.
class _FollowSettingsAction extends StatelessWidget {
  final LoungeModel lounge;

  const _FollowSettingsAction({required this.lounge});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final isFollowing = context.select<FavoritesCubit, bool>(
      (cubit) => cubit.state.favoriteIds.contains(lounge.id),
    );
    final isMuted = context.select<FavoritesCubit, bool>((cubit) {
      final state = cubit.state;
      if (!state.favoriteIds.contains(lounge.id)) return false;
      return state.preferencesFor(lounge.id).isMuted;
    });

    return SizedBox(
      width: 48,
      height: 48,
      child: Semantics(
        button: true,
        label: AppStrings.loungeNotificationSettingsTitle.tr(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => context.pushNamed(
            RouterKeys.loungeNotificationSettings,
            extra: {'loungeId': lounge.id, 'loungeName': lounge.name},
          ),
          child: Center(
            child: Container(
              width: 32.w,
              height: 32.w,
              decoration: BoxDecoration(
                color: colors.isDark
                    ? Colors.black.withValues(alpha: 0.45)
                    : Colors.white.withValues(alpha: 0.92),
                shape: BoxShape.circle,
                border: Border.all(
                  color: colors.isDark
                      ? Colors.white.withValues(alpha: 0.12)
                      : colors.border,
                ),
              ),
              child: Icon(
                isMuted ? TablerIcons.bell_off : TablerIcons.bell,
                color: !isFollowing
                    ? (colors.isDark ? colors.onDarkSurface : colors.inkMuted)
                    : (isMuted
                          ? colors.inkMuted
                          : (colors.isDark
                                ? colors.onDarkSurface
                                : colors.accent)),
                size: 16.sp,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
