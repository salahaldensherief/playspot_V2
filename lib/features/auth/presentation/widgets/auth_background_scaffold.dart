import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/theme/app_colors.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/layout/glass_container.dart';
import 'package:playspot/art_core/widgets/layout/safe_bottom_spacer.dart';

class AuthBackgroundScaffold extends StatelessWidget {
  final Widget child;
  final Widget? appBar;
  final Widget? footer;
  final EdgeInsetsGeometry? padding;

  static final ImageFilter _neonOrbBlurFilter = ImageFilter.blur(
    sigmaX: 70,
    sigmaY: 70,
  );

  const AuthBackgroundScaffold({
    super.key,
    required this.child,
    this.appBar,
    this.footer,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Scaffold(
      backgroundColor: colors.canvas,
      body: Stack(
        children: [
          Positioned(
            top: -60.h,
            right: -40.w,
            child: _buildNeonOrb(
              color: colors.accent.withValues(
                alpha: colors.isDark ? 0.22 : 0.12,
              ),
              size: 240.r,
            ),
          ),
          Positioned(
            bottom: 120.h,
            left: -50.w,
            child: _buildNeonOrb(
              color: colors.secondaryAccent.withValues(
                alpha: colors.isDark ? 0.20 : 0.10,
              ),
              size: 260.r,
            ),
          ),
          Positioned(
            top: 280.h,
            right: -30.w,
            child: _buildNeonOrb(
              color: (colors.isDark ? colors.accent : colors.coral).withValues(
                alpha: colors.isDark ? 0.12 : 0.08,
              ),
              size: 180.r,
            ),
          ),

          SafeArea(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                children: [
                  ?appBar,
                  SizedBox(height: 12.h),
                  Padding(
                    padding: padding ?? EdgeInsets.symmetric(horizontal: 16.w),
                    child: GlassContainer(
                      borderRadius: 24.r,
                      blur: 16,
                      borderOpacity: 0.12,
                      borderColor: colors.isDark
                          ? AppColors.primary.withValues(alpha: 0.3)
                          : colors.border,
                      color: colors.isDark
                          ? AppColors.cardBackground.withValues(alpha: 0.55)
                          : null,
                      padding: EdgeInsets.all(20.r),
                      shadow: colors.isDark
                          ? [
                              BoxShadow(
                                color: AppColors.black.withValues(alpha: 0.4),
                                blurRadius: 20.r,
                                spreadRadius: 2.r,
                                offset: const Offset(0, 10),
                              ),
                              BoxShadow(
                                color: AppColors.neonBlue.withValues(
                                  alpha: 0.05,
                                ),
                                blurRadius: 30.r,
                                spreadRadius: 1.r,
                              ),
                            ]
                          : colors.cardShadow,
                      child: child,
                    ),
                  ),
                  if (footer != null) ...[SizedBox(height: 20.h), footer!],
                  SizedBox(height: 16.h),
                  const SafeBottomSpacer(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNeonOrb({required Color color, required double size}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      child: BackdropFilter(
        filter: _neonOrbBlurFilter,
        child: Container(
          decoration: const BoxDecoration(color: AppColors.transparent),
        ),
      ),
    );
  }
}
