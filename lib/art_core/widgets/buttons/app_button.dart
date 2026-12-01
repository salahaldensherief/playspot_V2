import 'package:flutter/material.dart';
import 'dart:math' as math;
import 'package:playspot/art_core/widgets/buttons/res/button_animator.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/layout/app_loader.dart';
import '../../theme/app_colors.dart';
import '../../theme/play_spot_theme.dart';

class AppButton extends StatefulWidget {
  final ButtonConfig buttonConfig;
  final ButtonBehavior behavior;
  final ButtonContent content;

  AppButton({
    super.key,
    ButtonConfig? buttonConfig,
    this.behavior = const TapBehavior(isEnabled: false),
    this.content = const ButtonContent(label: 'Button'),
  }) : buttonConfig = buttonConfig ?? ButtonConfig();

  @override
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton>
    with SingleTickerProviderStateMixin {
  late ButtonAnimator _animator;

  @override
  void initState() {
    super.initState();
    _animator = ButtonAnimator(this, widget.buttonConfig.animationDuration);
  }

  @override
  void dispose() {
    _animator.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canActivate = widget.behavior.isEnabled && !widget.behavior.isLoading;
    return Semantics(
      container: true,
      button: true,
      enabled: canActivate,
      onTap: canActivate ? () => widget.behavior.handleTap(context) : null,
      child: GestureDetector(
        excludeFromSemantics: true,
        onTapDown: (details) => _animator.onTapDown(),
        onTapUp: (details) => _animator.onTapUp(),
        onTapCancel: () => _animator.onTapCancel(),
        onTap: canActivate ? () => widget.behavior.handleTap(context) : null,
        child: AnimatedBuilder(
          animation: _animator.controller,
          builder: (context, child) {
            return Transform.scale(
              scale: widget.behavior.isEnabled
                  ? _animator.scaleAnimation.value
                  : 1.0,
              child: MouseRegion(
                onEnter: (_) => _animator.onHover(true),
                onExit: (_) => _animator.onHover(false),
                child: Container(
                  width: widget.buttonConfig.width,
                  constraints: BoxConstraints(
                    minHeight: math.max(widget.buttonConfig.height, 48),
                  ),
                  padding: widget.buttonConfig.padding,
                  margin: widget.buttonConfig.margin,
                  decoration: _buildDecoration(context),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(
                        widget.buttonConfig.borderRadius,
                      ),
                      splashColor: _resolveBackgroundColor(context)
                          .withAlpha((255 * 0.3).round()),
                      highlightColor: _resolveBackgroundColor(context)
                          .withAlpha((255 * 0.1).round()),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Center(
                          heightFactor: 1,
                          child: _buildChild(context),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  bool _isLegacyPrimaryGradient(Gradient? gradient) {
    if (gradient == AppColors.primaryGradient) return true;
    if (gradient is LinearGradient && gradient.colors.length == 2) {
      return gradient.colors[0] == AppColors.neonBlue &&
          gradient.colors[1] == AppColors.neonPurple;
    }
    return false;
  }

  Gradient? _resolveGradient(BuildContext context) {
    final gradient = widget.buttonConfig.gradient;
    if (gradient == null) return null;
    final colors = PlaySpotColors.of(context);
    if (!colors.isDark && _isLegacyPrimaryGradient(gradient)) {
      return colors.primaryGradient;
    }
    return gradient;
  }

  Color _resolveBackgroundColor(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final bg = widget.buttonConfig.backgroundColor;
    if (colors.isDark) return bg;
    if (bg == AppColors.neonBlue ||
        bg == AppColors.primary ||
        bg == AppColors.buttonPrimary) {
      return colors.accent;
    }
    if (bg == AppColors.cardBackground ||
        bg == AppColors.mutedBackground ||
        bg == AppColors.buttonPrimary2) {
      return colors.surface;
    }
    if (bg == AppColors.danger) return colors.danger;
    if (bg == AppColors.success) return colors.success;
    return bg;
  }

  Color _resolveDisabledColor(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    if (colors.isDark) return widget.buttonConfig.disabledColor;
    return colors.surfaceSunken;
  }

  Decoration _buildDecoration(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final resolvedBg = _resolveBackgroundColor(context);
    final resolvedGradient = _resolveGradient(context);

    if (widget.buttonConfig.isOutlined) {
      final rawBorder = widget.buttonConfig.borderColor ?? resolvedBg;
      final effectiveBorder = !colors.isDark &&
              (rawBorder == AppColors.primary ||
                  rawBorder == AppColors.neonBlue ||
                  rawBorder == AppColors.borderDefault)
          ? colors.accent
          : rawBorder;
      return BoxDecoration(
        color: (widget.buttonConfig.backgroundColor == AppColors.primary ||
                widget.buttonConfig.backgroundColor == AppColors.neonBlue)
            ? Colors.transparent
            : resolvedBg,
        border: Border.all(
          color: widget.behavior.isEnabled
              ? effectiveBorder
              : colors.isDark
              ? widget.buttonConfig.disabledColor
              : colors.borderStrong,
          width: colors.isDark ? 0.5 : 1.2,
        ),
        borderRadius: BorderRadius.circular(widget.buttonConfig.borderRadius),
      );
    } else {
      final isLightSurfaceButton =
          !colors.isDark &&
          resolvedGradient == null &&
          resolvedBg == colors.surface;
      return BoxDecoration(
        gradient: widget.behavior.isEnabled ? resolvedGradient : null,
        color: resolvedGradient != null && widget.behavior.isEnabled
            ? null
            : widget.behavior.isEnabled
            ? resolvedBg
            : _resolveDisabledColor(context),
        border: !widget.behavior.isEnabled
            ? Border.all(
                color: colors.isDark
                    ? Colors.white.withAlpha((255 * 0.1).round())
                    : colors.border,
                width: 1,
              )
            : widget.buttonConfig.borderColor != null
            ? Border.all(
                color: !colors.isDark &&
                        widget.buttonConfig.borderColor ==
                            AppColors.borderDefault
                    ? colors.border
                    : widget.buttonConfig.borderColor!,
                width: 1,
              )
            : isLightSurfaceButton
            ? Border.all(color: colors.border, width: 1)
            : null,
        borderRadius: BorderRadius.circular(widget.buttonConfig.borderRadius),
        boxShadow: widget.behavior.isEnabled
            ? [
                if (widget.buttonConfig.glowColor != null)
                  BoxShadow(
                    color: (!colors.isDark &&
                                (widget.buttonConfig.glowColor ==
                                        AppColors.neonBlue ||
                                    widget.buttonConfig.glowColor ==
                                        AppColors.primary)
                            ? colors.accent
                            : widget.buttonConfig.glowColor!)
                        .withAlpha((255 * (colors.isDark ? 0.5 : 0.28)).round()),
                    blurRadius: colors.isDark ? 20 : 14,
                    spreadRadius: colors.isDark ? 1 : 0,
                    offset: Offset(0, colors.isDark ? 0 : 4),
                  )
                else if (!colors.isDark && resolvedGradient != null)
                  ...colors.accentButtonShadow
                else
                  BoxShadow(
                    color: AppColors.black.withAlpha((255 * 0.04).round()),
                    blurRadius: 3.0,
                    offset: const Offset(0, 2),
                  ),
              ]
            : null,
      );
    }
  }

  Widget _buildChild(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final resolvedGradient = _resolveGradient(context);
    final resolvedBg = _resolveBackgroundColor(context);
    final isTransparentOrSurface =
        resolvedBg == Colors.transparent || resolvedBg == colors.surface;

    Color? resolvedTextColor;
    if (!widget.behavior.isEnabled) {
      resolvedTextColor = colors.isDark
          ? Colors.white.withAlpha((255 * 0.2).round())
          : colors.inkMuted;
    } else if (resolvedGradient != null) {
      resolvedTextColor = colors.isDark ? Colors.black : colors.onAccent;
    } else if (!colors.isDark && widget.buttonConfig.isOutlined) {
      final baseColor = widget.buttonConfig.textStyle.color;
      if (baseColor == null ||
          baseColor == AppColors.primary ||
          baseColor == AppColors.neonBlue ||
          baseColor == Colors.white) {
        resolvedTextColor = colors.accent;
      }
    } else if (!colors.isDark && isTransparentOrSurface) {
      final baseColor = widget.buttonConfig.textStyle.color;
      if (baseColor == Colors.white || baseColor == AppColors.textPrimary) {
        resolvedTextColor = colors.ink;
      } else if (baseColor == AppColors.primary ||
          baseColor == AppColors.neonBlue) {
        resolvedTextColor = colors.accent;
      }
    } else if (!colors.isDark &&
        (resolvedBg == colors.accent ||
            resolvedBg == colors.danger ||
            resolvedBg == colors.success)) {
      resolvedTextColor = colors.onAccent;
    }

    final resolvedLoadingColor = !colors.isDark &&
            (widget.buttonConfig.loadingColor == AppColors.primary ||
                widget.buttonConfig.loadingColor == AppColors.neonBlue)
        ? colors.accent
        : (!colors.isDark && resolvedGradient != null)
        ? colors.onAccent
        : widget.buttonConfig.loadingColor;

    return AnimatedSwitcher(
      duration: widget.buttonConfig.animationDuration,
      transitionBuilder: (child, animation) =>
          FadeTransition(opacity: animation, child: child),
      child: widget.behavior.isLoading
          ? AppLoader(
              key: const ValueKey('loading'),
              size: 22,
              strokeWidth: 2.5,
              color: resolvedLoadingColor,
            )
          : ButtonContentWidget(
              key: const ValueKey('content'),
              content: ButtonContent(
                label: widget.content.label,
                icon: widget.content.icon,
                body: widget.content.body,
              ),
              textStyle: widget.buttonConfig.textStyle.copyWith(
                color: resolvedTextColor,
              ),
            ),
    );
  }
}
