import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/back_button_widget.dart';
import 'package:playspot/art_core/widgets/layout/safe_bottom_spacer.dart';
import 'package:playspot/art_core/widgets/avatar_picker/avatar_picker_widget.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/layout/app_dialog.dart';
import 'package:playspot/art_core/widgets/cards/play_spot_surface_card.dart';
import 'package:playspot/art_core/widgets/notifications/game_hud_toast.dart';
import 'edit_profile_cubit.dart';
import 'edit_profile_state.dart';
import 'widgets/edit_profile_form.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  bool _isInitialized = false;
  bool _allowPop = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isInitialized) {
      _isInitialized = true;
      final isArabic = context.locale.languageCode == 'ar';
      context.read<EditProfileCubit>().init(isArabic: isArabic);
    }
  }

  void _popNow() {
    if (!mounted) return;
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  void _handleBackAttempt() {
    final cubit = context.read<EditProfileCubit>();
    if (cubit.state.status == EditProfileStatus.loading) return;
    if (!cubit.hasUnsavedChanges) {
      _popNow();
      return;
    }
    AppDialog.show(
      context,
      type: AppDialogType.confirm,
      title: AppStrings.discardChangesTitle,
      description: AppStrings.discardChangesMessage,
      confirmText: AppStrings.discardAction,
      cancelText: AppStrings.cancel,
      onConfirm: _popNow,
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBackAttempt();
      },
      child: BlocListener<EditProfileCubit, EditProfileState>(
        listenWhen: (previous, current) => previous.status != current.status,
        listener: _handleStateChange,
        child: Scaffold(
          backgroundColor: PlaySpotColors.of(context).canvas,
          appBar: AppBar(
            backgroundColor: PlaySpotColors.of(context).canvas,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            centerTitle: true,
            title: AppText(
              text: AppStrings.editProfile.tr(),
              style: TextStyle(
                color: PlaySpotColors.of(context).ink,
                fontSize: 18.sp,
                fontWeight: FontWeight.w800,
              ),
            ),
            leading: BackButtonWidget(onPressed: _handleBackAttempt),
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(16.w),
              child: Column(
                children: [
                  const _AvatarSection(),
                  16.verticalSpace,
                  PlaySpotSurfaceCard(
                    padding: EdgeInsets.all(15.w),
                    borderRadius: 18,
                    child: Column(
                      children: [
                        _FormSection(),
                        16.verticalSpace,
                        const _SaveButton(),
                      ],
                    ),
                  ),
                  14.verticalSpace,
                  const _DeleteAccountButton(),
                  const SafeBottomSpacer(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _handleStateChange(BuildContext context, EditProfileState state) {
    if (state.status == EditProfileStatus.locationUpdated) {
      GameHudToast.show(
        context,
        AppStrings.locationUpdatedSuccessfully.tr(),
        type: ToastType.success,
      );
    } else if (state.status == EditProfileStatus.success) {
      GameHudToast.show(
        null,
        AppStrings.profileUpdatedSuccessfully.tr(),
        type: ToastType.success,
      );
      if (context.mounted) {
        Navigator.pop(context, true);
      }
    } else if (state.status == EditProfileStatus.accountDeleted) {
      GameHudToast.show(
        null,
        AppStrings.accountDeletedSuccessfully.tr(),
        type: ToastType.success,
      );
      if (context.mounted) {
        context.goNamed(RouterKeys.signIn);
      }
    } else if (state.status == EditProfileStatus.error) {
      GameHudToast.show(
        context,
        state.errorMessage ?? AppStrings.errorUpdatingProfile.tr(),
        type: ToastType.error,
      );
    }
  }
}

class _AvatarSection extends StatelessWidget {
  const _AvatarSection();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<EditProfileCubit, EditProfileState>(
      buildWhen: (previous, current) =>
          previous.user?.avatarUrl != current.user?.avatarUrl ||
          previous.avatarFile != current.avatarFile ||
          previous.status != current.status,
      builder: (context, state) {
        final cubit = context.read<EditProfileCubit>();
        final name = state.user?.name ?? '';
        final parts = name
            .trim()
            .split(RegExp(r'\s+'))
            .where((p) => p.isNotEmpty)
            .take(2)
            .toList();
        final initials = parts.isNotEmpty
            ? parts.map((e) => e[0]).join().toUpperCase()
            : null;
        return AvatarPickerWidget(
          avatarFile: state.avatarFile,
          imageUrl: state.user?.avatarUrl,
          onTap: cubit.pickAvatar,
          radius: 38,
          initials: initials,
          showChangePhotoPill: true,
        );
      },
    );
  }
}

class _FormSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return EditProfileForm(cubit: context.read<EditProfileCubit>());
  }
}

class _SaveButton extends StatelessWidget {
  const _SaveButton();

  @override
  Widget build(BuildContext context) {
    return BlocSelector<EditProfileCubit, EditProfileState, bool>(
      selector: (state) => state.status == EditProfileStatus.loading,
      builder: (context, isLoading) {
        final cubit = context.read<EditProfileCubit>();
        final colors = PlaySpotColors.of(context);
        return AppButton(
          buttonConfig: ButtonConfig.gradient(
            gradient: colors.primaryGradient,
            glowColor: colors.accent,
            borderRadius: 999,
            width: double.infinity,
            height: 52.h,
            textStyle: TextStyle(
              color: colors.onAccent,
              fontSize: 15.sp,
              fontWeight: FontWeight.w800,
            ),
          ),
          behavior: TapBehavior(
            isLoading: isLoading,
            onTap: cubit.updateProfile,
          ),
          content: ButtonContent(label: AppStrings.saveChanges.tr()),
        );
      },
    );
  }
}

class _DeleteAccountButton extends StatelessWidget {
  const _DeleteAccountButton();

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return AppButton(
      content: ButtonContent(label: AppStrings.deleteAccount.tr()),
      behavior: ButtonBehavior.tap(
        onTap: () => _showDeleteConfirmation(context),
      ),
      buttonConfig: ButtonConfig(
        height: 48.h,
        width: double.infinity,
        backgroundColor: colors.dangerSoft,
        borderColor: colors.danger.withValues(alpha: 0.25),
        borderRadius: 999,
        textStyle: TextStyle(
          color: colors.danger,
          fontSize: 13.5.sp,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  void _showDeleteConfirmation(BuildContext context) {
    final cubit = context.read<EditProfileCubit>();
    AppDialog.show(
      context,
      type: AppDialogType.confirm,
      title: AppStrings.deleteAccount,
      description: AppStrings.deleteAccountConfirmation,
      confirmText: AppStrings.deleteAccount,
      cancelText: AppStrings.cancel,
      onConfirm: () {
        cubit.deleteAccount();
      },
    );
  }
}
