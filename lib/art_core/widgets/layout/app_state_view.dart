import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/presentation/locale_cubit.dart';

import '../../app_strings.dart';
import '../../theme/app_sizes.dart';
import '../../theme/play_spot_theme.dart';
import '../buttons/app_button.dart';
import '../buttons/res/button_behavior.dart';
import '../buttons/res/button_content.dart';
import '../buttons/res/button_style_config.dart';
import '../text/app_text.dart';

enum AppStateViewType { error, empty }

class AppStateView extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? icon;
  final AppStateViewType type;
  final VoidCallback? onRetry;
  final String? actionLabel;
  final VoidCallback? onAction;

  const AppStateView({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.type = AppStateViewType.empty,
    this.onRetry,
    this.actionLabel,
    this.onAction,
  });

  factory AppStateView.error({
    String title = "somethingWentWrong",
    String? subtitle,
    VoidCallback? onRetry,
  }) => AppStateView(
    title: title,
    subtitle: subtitle,
    icon: Icons.error_outline_rounded,
    type: AppStateViewType.error,
    onRetry: onRetry,
  );

  factory AppStateView.empty({
    required String title,
    String? subtitle,
    IconData icon = Icons.hourglass_empty_rounded,
    String? actionLabel,
    VoidCallback? onAction,
  }) => AppStateView(
    title: title,
    subtitle: subtitle,
    icon: icon,
    type: AppStateViewType.empty,
    actionLabel: actionLabel,
    onAction: onAction,
  );

  String _safeTranslate(String text) {
    if (text.isEmpty) return text;
    if (text.contains(' ') || text.contains('\n')) {
      return text;
    }
    return text.tr();
  }

  @override
  Widget build(BuildContext context) {
    EasyLocalization.of(context);
    try {
      context.watch<LocaleCubit>();
    } on ProviderNotFoundException catch (_) {}
    final colors = PlaySpotColors.of(context);
    return Center(
      child: Padding(
        padding: EdgeInsets.all(AppSizes.w24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon ??
                  (type == AppStateViewType.error
                      ? Icons.error_outline
                      : Icons.inbox_outlined),
              size: 64.sp,
              color: type == AppStateViewType.error
                  ? colors.danger
                  : colors.inkSecondary,
            ),
            SizedBox(height: AppSizes.s16),
            AppText(
              text: _safeTranslate(title),
              fontSize: 18.sp,
              fontWeight: FontWeight.bold,
              color: colors.ink,
              textAlign: TextAlign.center,
            ),
            if (subtitle case final sub?) ...[
              SizedBox(height: AppSizes.s8),
              AppText(
                text: _safeTranslate(sub),
                fontSize: 14.sp,
                color: colors.inkSecondary,
                textAlign: TextAlign.center,
              ),
            ],
            if (onAction != null && actionLabel != null) ...[
              SizedBox(height: AppSizes.s24),
              AppButton(
                content: ButtonContent(
                  body: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16.w),
                    child: AppText(
                      text: _safeTranslate(actionLabel ?? ''),
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.bold,
                      color: colors.onAccent,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                behavior: ButtonBehavior.tap(onTap: onAction),
                buttonConfig: ButtonConfig(
                  height: 48.h,
                  width: null,
                  padding: EdgeInsets.symmetric(horizontal: 20.w),
                  gradient: colors.primaryGradient,
                  borderRadius: AppSizes.r12,
                ),
              ),
            ] else if (onRetry != null) ...[
              SizedBox(height: AppSizes.s24),
              AppButton(
                content: ButtonContent(label: AppStrings.retry.tr()),
                behavior: ButtonBehavior.tap(onTap: onRetry),
                buttonConfig: ButtonConfig(
                  height: 44.h,
                  width: 120.w,
                  backgroundColor: colors.accent,
                  borderRadius: AppSizes.r12,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class SliverAppStateView extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? icon;
  final AppStateViewType type;
  final VoidCallback? onRetry;
  final bool fillRemaining;

  const SliverAppStateView({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.type = AppStateViewType.empty,
    this.onRetry,
    this.fillRemaining = false,
  });

  @override
  Widget build(BuildContext context) {
    final child = AppStateView(
      title: title,
      subtitle: subtitle,
      icon: icon,
      type: type,
      onRetry: onRetry,
    );

    return fillRemaining
        ? SliverFillRemaining(hasScrollBody: false, child: child)
        : SliverToBoxAdapter(child: child);
  }
}
