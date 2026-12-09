import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/back_button_widget.dart';
import 'package:playspot/art_core/widgets/layout/app_loader.dart';
import 'package:playspot/art_core/widgets/layout/app_state_view.dart';
import 'package:playspot/art_core/widgets/notifications/game_hud_toast.dart';
import 'package:playspot/art_core/widgets/settings/settings_group.dart';
import 'package:playspot/art_core/widgets/settings/settings_switch_tile.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/core/services/network_connectivity_service.dart';

import '../data/models/lounge_follow_preferences_model.dart';
import 'favorites_cubit.dart';
import 'favorites_state.dart';

/// Per-lounge notification settings.
///
/// Reuses [FavoritesCubit] rather than introducing a second cubit: the wishlist
/// screen and this screen must never disagree about whether a lounge is muted,
/// and one cubit is the cheapest way to guarantee that.
class LoungeNotificationSettingsScreen extends StatefulWidget {
  final String loungeId;
  final String? loungeName;

  const LoungeNotificationSettingsScreen({
    super.key,
    required this.loungeId,
    this.loungeName,
  });

  @override
  State<LoungeNotificationSettingsScreen> createState() =>
      _LoungeNotificationSettingsScreenState();
}

class _LoungeNotificationSettingsScreenState
    extends State<LoungeNotificationSettingsScreen> {
  bool _isLoading = true;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _loadFailed = false;
    });
    final preferences = await context
        .read<FavoritesCubit>()
        .loadFollowPreferences(widget.loungeId);
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _loadFailed = preferences == null;
    });
  }

  String _titleFor(FavoritesState state) {
    final passed = widget.loungeName?.trim();
    if (passed != null && passed.isNotEmpty) return passed;

    for (final lounge in state.favoriteLounges) {
      if (lounge.id == widget.loungeId) return lounge.name;
    }
    return AppStrings.loungeNotificationSettingsTitle.tr();
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Scaffold(
      backgroundColor: colors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            _buildAppBar(context),
            Expanded(
              child: BlocConsumer<FavoritesCubit, FavoritesState>(
                listenWhen: (previous, current) =>
                    previous.errorMessage != current.errorMessage,
                listener: (context, state) {
                  final message = state.errorMessage;
                  if (message == null) return;
                  GameHudToast.show(context, message, type: ToastType.error);
                  context.read<FavoritesCubit>().clearError();
                },
                builder: (context, state) {
                  if (_isLoading) {
                    return const Center(child: AppLoader(size: 40));
                  }

                  if (_loadFailed) {
                    return AppStateView.error(
                      title: AppStrings.favoritesLoadError.tr(),
                      onRetry: _load,
                    );
                  }

                  if (!state.favoriteIds.contains(widget.loungeId)) {
                    return AppStateView.empty(
                      title: AppStrings.wishlistFollowToNotifyTitle.tr(),
                      subtitle: AppStrings.wishlistFollowToNotifyDesc.tr(),
                      icon: Icons.favorite_border,
                      actionLabel: AppStrings.wishlistFollowAction.tr(),
                      onAction: () => context
                          .read<FavoritesCubit>()
                          .toggleFavorite(widget.loungeId),
                    );
                  }

                  return _buildBody(context, state);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(12.w, 8.h, 16.w, 8.h),
      child: Row(
        children: [
          const BackButtonWidget(),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  text: AppStrings.loungeNotificationSettingsTitle.tr(),
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w700,
                  color: colors.ink,
                ),
                SizedBox(height: 2.h),
                BlocSelector<FavoritesCubit, FavoritesState, String>(
                  selector: _titleFor,
                  builder: (context, name) => AppText(
                    text: name,
                    fontSize: 12.5.sp,
                    fontWeight: FontWeight.w600,
                    color: colors.inkSecondary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context, FavoritesState state) {
    final colors = PlaySpotColors.of(context);
    final preferences = state.preferencesFor(widget.loungeId);
    final masterOn = preferences.notifyEnabled;

    return ValueListenableBuilder<bool>(
      valueListenable: NetworkConnectivityService().isConnectedNotifier,
      builder: (context, isConnected, child) {
        return ListView(
          padding: EdgeInsets.fromLTRB(16.w, 4.h, 16.w, 24.h),
          children: [
            if (!isConnected) _buildOfflineNotice(context),
            Padding(
              padding: EdgeInsets.fromLTRB(4.w, 4.h, 4.w, 12.h),
              child: AppText(
                text: AppStrings.loungeNotificationSettingsIntro.tr(),
                fontSize: 12.5.sp,
                color: colors.inkSecondary,
                height: 1.5,
              ),
            ),
            SettingsGroup(
              title: AppStrings.wishlistSettingsGroupTitle.tr(),
              children: [
                SettingsSwitchTile(
                  title: AppStrings.notifyThisLounge.tr(),
                  subtitle: AppStrings.notifyThisLoungeDesc.tr(),
                  value: masterOn,
                  isEnabled: !state.isMutating,
                  onChanged: (value) => context
                      .read<FavoritesCubit>()
                      .setFollowMasterSwitch(widget.loungeId, value),
                ),
              ],
            ),
            SizedBox(height: 8.h),
            SettingsGroup(
              title: AppStrings.wishlistSettingsTypesTitle.tr(),
              children: [
                _buildTypeTile(
                  context,
                  state,
                  preferences,
                  LoungeNotificationKind.loungeOpen,
                  AppStrings.wishlistTypeLoungeOpen.tr(),
                  AppStrings.wishlistTypeLoungeOpenDesc.tr(),
                  showBorder: false,
                ),
                _buildTypeTile(
                  context,
                  state,
                  preferences,
                  LoungeNotificationKind.goodSlot,
                  AppStrings.wishlistTypeGoodSlot.tr(),
                  AppStrings.wishlistTypeGoodSlotDesc.tr(),
                ),
                _buildTypeTile(
                  context,
                  state,
                  preferences,
                  LoungeNotificationKind.offer,
                  AppStrings.wishlistTypeOffer.tr(),
                  AppStrings.wishlistTypeOfferDesc.tr(),
                ),
                _buildTypeTile(
                  context,
                  state,
                  preferences,
                  LoungeNotificationKind.tournament,
                  AppStrings.wishlistTypeTournament.tr(),
                  AppStrings.wishlistTypeTournamentDesc.tr(),
                ),
                _buildTypeTile(
                  context,
                  state,
                  preferences,
                  LoungeNotificationKind.roomTypeFree,
                  AppStrings.wishlistTypeRoomTypeFree.tr(),
                  AppStrings.wishlistTypeRoomTypeFreeDesc.tr(),
                ),
              ],
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(4.w, 14.h, 4.w, 0),
              child: AppText(
                text: AppStrings.wishlistFrequencyNote.tr(),
                fontSize: 11.5.sp,
                color: colors.inkMuted,
                height: 1.5,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTypeTile(
    BuildContext context,
    FavoritesState state,
    LoungeFollowPreferences preferences,
    LoungeNotificationKind kind,
    String title,
    String subtitle, {
    bool showBorder = true,
  }) {
    return SettingsSwitchTile(
      title: title,
      subtitle: subtitle,
      value: preferences.isEnabledFor(kind),
      showBorder: showBorder,
      // When the whole lounge is off, the type switches are shown dimmed and
      // inert rather than hidden, so the user can see what they are turning back
      // on. They are never silently rewritten.
      isEnabled: preferences.notifyEnabled && !state.isMutating,
      showStoredValueWhenDisabled: true,
      onChanged: (value) => context.read<FavoritesCubit>().setFollowType(
        widget.loungeId,
        kind,
        value,
      ),
    );
  }

  Widget _buildOfflineNotice(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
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
