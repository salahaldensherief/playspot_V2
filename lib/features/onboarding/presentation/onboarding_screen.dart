import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/assets_manager.dart';
import 'package:playspot/art_core/presentation/locale_cubit.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/art_core/utils/app_logger.dart';
import 'package:playspot/art_core/widgets/animations/play_spot_entrance.dart';
import 'package:playspot/art_core/widgets/animations/play_spot_pressable.dart';
import 'package:playspot/art_core/widgets/buttons/language_toggle_widget.dart';
import 'package:playspot/art_core/widgets/layout/safe_bottom_spacer.dart';
import 'package:playspot/art_core/widgets/logo/logo_widget.dart';

import '../../../art_core/app_strings.dart';
import '../../../art_core/theme/play_spot_theme.dart';
import '../../../art_core/widgets/buttons/app_button.dart';
import '../../../art_core/widgets/buttons/res/button_behavior.dart';
import '../../../art_core/widgets/buttons/res/button_content.dart';
import '../../../art_core/widgets/buttons/res/button_style_config.dart';
import '../../../art_core/widgets/text/app_text.dart';
import '../../../core/cache/preference_manager.dart';
import '../../../core/di.dart';

class _OnboardingItem {
  final String image;
  final String title;
  final String desc;
  final Color accentColor;

  const _OnboardingItem({
    required this.image,
    required this.title,
    required this.desc,
    required this.accentColor,
  });
}

class OnBoardingPage extends StatefulWidget {
  const OnBoardingPage({super.key});

  @override
  State<OnBoardingPage> createState() => _OnBoardingPageState();
}

class _OnBoardingPageState extends State<OnBoardingPage> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;
  Locale? _lastLocale;
  List<_OnboardingItem> _boardingData = const [];

  void _updateBoardingDataIfNeeded(Locale locale, PlaySpotColors colors) {
    if (_lastLocale != locale || _boardingData.isEmpty) {
      _lastLocale = locale;
      _boardingData = [
        _OnboardingItem(
          image: AssetsManager.onboarding1,
          title: AppStrings.onboardingTitle1.tr(),
          desc: AppStrings.onboardingDesc1.tr(),
          accentColor: colors.accent,
        ),
        _OnboardingItem(
          image: AssetsManager.onboarding2,
          title: AppStrings.onboardingTitle2.tr(),
          desc: AppStrings.onboardingDesc2.tr(),
          accentColor: colors.success,
        ),
        _OnboardingItem(
          image: AssetsManager.onboarding3,
          title: AppStrings.onboardingTitle3.tr(),
          desc: AppStrings.onboardingDesc3.tr(),
          accentColor: colors.gold,
        ),
      ];
    }
  }

  Future<void> _completeOnboarding() async {
    try {
      await sl<PreferenceManager>().saveIsFirstTime(false);
    } catch (e) {
      AppLogger.debug(
        'ONBOARDING_STORAGE_ERROR: Failed to save isFirstTime(false): $e',
      );
    }
    if (mounted) {
      context.goNamed(RouterKeys.signIn);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return BlocBuilder<LocaleCubit, Locale>(
      buildWhen: (prev, curr) => prev != curr,
      builder: (context, locale) {
        _updateBoardingDataIfNeeded(locale, colors);
        final boardingData = _boardingData;
        final isLastSlide = _currentIndex == boardingData.length - 1;
        final currentAccent = boardingData[_currentIndex].accentColor;

        return Scaffold(
          backgroundColor: colors.canvas,
          body: SafeArea(
            child: Column(
              children: [
                // Top Brand & Language / Skip Bar
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 16.w,
                    vertical: 10.h,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      LogoWidget(fontSize: 19.sp, width: 32.w),
                      Row(
                        children: [
                          const LanguageToggleWidget(isCompact: true),
                          if (!isLastSlide) ...[
                            SizedBox(width: 8.w),
                            PlaySpotPressable(
                              pressedScale: 0.94,
                              onTap: _completeOnboarding,
                              child: Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 14.w,
                                  vertical: 7.h,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.surface,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: colors.border),
                                ),
                                child: AppText(
                                  text: AppStrings.skip.tr(),
                                  color: colors.inkSecondary,
                                  fontSize: 12.5.sp,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),

                // Main Editorial Slide PageView
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: boardingData.length,
                    onPageChanged: (i) => setState(() => _currentIndex = i),
                    itemBuilder: (context, index) {
                      final item = boardingData[index];
                      return LayoutBuilder(
                        builder: (context, constraints) {
                          final heroHeight = (constraints.maxHeight * 0.56)
                              .clamp(210.0, 340.h);
                          return SingleChildScrollView(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: constraints.maxHeight,
                              ),
                              child: Padding(
                                padding: EdgeInsets.symmetric(horizontal: 24.w),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    PlaySpotEntrance(
                                      key: ValueKey('onb_img_$index'),
                                      offsetY: 16,
                                      child: Container(
                                        height: heroHeight,
                                        width: double.infinity,
                                        decoration: BoxDecoration(
                                          color: colors.surface,
                                          borderRadius: BorderRadius.circular(
                                            24.r,
                                          ),
                                          border: Border.all(
                                            color: item.accentColor.withValues(
                                              alpha: 0.22,
                                            ),
                                            width: 1.2,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: item.accentColor
                                                  .withValues(
                                                    alpha: colors.isDark
                                                        ? 0.18
                                                        : 0.10,
                                                  ),
                                              blurRadius: 28,
                                              offset: const Offset(0, 12),
                                            ),
                                          ],
                                        ),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            23.r,
                                          ),
                                          child: Image.asset(
                                            item.image,
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                      ),
                                    ),
                                    SizedBox(height: 24.h),
                                    PlaySpotEntrance(
                                      key: ValueKey('onb_txt_$index'),
                                      offsetY: 10,
                                      index: 1,
                                      child: Column(
                                        children: [
                                          AppText(
                                            text: item.title,
                                            color: colors.ink,
                                            fontSize: 21.sp,
                                            fontWeight: FontWeight.w900,
                                            textAlign: TextAlign.center,
                                            maxLines: 2,
                                            height: 1.25,
                                          ),
                                          SizedBox(height: 8.h),
                                          Padding(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: 6.w,
                                            ),
                                            child: AppText(
                                              color: colors.inkSecondary,
                                              text: item.desc,
                                              fontSize: 13.5.sp,
                                              fontWeight: FontWeight.w500,
                                              textAlign: TextAlign.center,
                                              maxLines: 3,
                                              height: 1.45,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),

                SizedBox(height: 14.h),

                // Smooth Pill Page Indicator
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    boardingData.length,
                    (index) {
                      final active = _currentIndex == index;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        margin: EdgeInsets.symmetric(horizontal: 3.w),
                        width: active ? 26.w : 7.w,
                        height: 7.h,
                        decoration: BoxDecoration(
                          color: active
                              ? currentAccent
                              : colors.borderStrong,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      );
                    },
                  ),
                ),

                SizedBox(height: 22.h),

                // Full-Pill Primary Action CTA
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24.w),
                  child: PlaySpotPressable(
                    child: AppButton(
                      behavior: TapBehavior(
                        onTap: () {
                          if (isLastSlide) {
                            _completeOnboarding();
                          } else {
                            _pageController.nextPage(
                              duration: const Duration(milliseconds: 340),
                              curve: Curves.easeOutCubic,
                            );
                          }
                        },
                      ),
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
                      content: ButtonContent(
                        label: isLastSlide
                            ? AppStrings.getStarted.tr()
                            : AppStrings.next.tr(),
                      ),
                    ),
                  ),
                ),

                SizedBox(height: 16.h),
                const SafeBottomSpacer(),
              ],
            ),
          ),
        );
      },
    );
  }
}
