import 'package:flutter/material.dart';
import 'dart:math' as math;
import 'package:playspot/art_core/widgets/buttons/res/button_animator.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/layout/app_loader.dart';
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
                      splashColor: _resolveBackgroundColor(
                        context,
                      ).withAlpha((255 * 0.3).round()),
                      highlightColor: _resolveBackgroundColor(
                        context,
                      ).withAlpha((255 * 0.1).round()),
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

  Gradient? _resolveGradient(BuildContext context) {
    return widget.buttonConfig.gradient;
  }

  Color _resolveBackgroundColor(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final bg = widget.buttonConfig.backgroundColor;
    if (bg != null) return bg;
    return widget.buttonConfig.isOutlined ? Colors.transparent : colors.surface;
  }

  Color _resolveDisabledColor(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final explicit = widget.buttonConfig.disabledColor;
    if (explicit != null && colors.isDark) return explicit;
    return colors.isDark
        ? Colors.white.withAlpha((255 * 0.05).round())
        : colors.surfaceSunken;
  }

  Decoration _buildDecoration(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final resolvedBg = _resolveBackgroundColor(context);
    final resolvedGradient = _resolveGradient(context);

    if (widget.buttonConfig.isOutlined) {
      final effectiveBorder =
          widget.buttonConfig.borderColor ??
          (resolvedBg != Colors.transparent ? resolvedBg : colors.accent);
      return BoxDecoration(
        color: resolvedBg,
        border: Border.all(
          color: widget.behavior.isEnabled
              ? effectiveBorder
              : (widget.buttonConfig.disabledColor ?? colors.borderStrong),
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
                color: widget.buttonConfig.borderColor ?? colors.border,
                width: 1,
              )
            : isLightSurfaceButton
            ? Border.all(color: colors.border, width: 1)
            : null,
        borderRadius: BorderRadius.circular(widget.buttonConfig.borderRadius),
        boxShadow: widget.behavior.isEnabled && !colors.isDark
            ? [
                if (widget.buttonConfig.glowColor != null)
                  BoxShadow(
                    color: (widget.buttonConfig.glowColor ?? colors.accent)
                        .withAlpha((255 * 0.24).round()),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  )
                else if (resolvedGradient != null)
                  ...colors.accentButtonShadow
                else
                  BoxShadow(
                    color: colors.ink.withAlpha((255 * 0.04).round()),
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
    final baseColor = widget.buttonConfig.textStyle.color;

    Color? resolvedTextColor;
    if (!widget.behavior.isEnabled) {
      resolvedTextColor = colors.isDark
          ? Colors.white.withAlpha((255 * 0.2).round())
          : colors.inkMuted;
    } else if (resolvedGradient != null) {
      resolvedTextColor = colors.onAccent;
    } else if (widget.buttonConfig.isOutlined) {
      if (baseColor == null || (!colors.isDark && baseColor == Colors.white)) {
        resolvedTextColor = colors.accent;
      }
    } else if (isTransparentOrSurface) {
      if (baseColor == null) {
        resolvedTextColor =
            widget.buttonConfig.backgroundColor == null &&
                resolvedBg == colors.surface
            ? colors.accent
            : colors.ink;
      } else if (!colors.isDark && baseColor == Colors.white) {
        resolvedTextColor = colors.ink;
      }
    } else if (baseColor == null ||
        (!colors.isDark &&
            (resolvedBg == colors.accent ||
                resolvedBg == colors.danger ||
                resolvedBg == colors.success))) {
      resolvedTextColor = colors.onAccent;
    }

    final resolvedLoadingColor =
        widget.buttonConfig.loadingColor ??
        ((resolvedGradient != null ||
                resolvedBg == colors.accent ||
                resolvedBg == colors.danger ||
                resolvedBg == colors.success)
            ? colors.onAccent
            : colors.accent);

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
