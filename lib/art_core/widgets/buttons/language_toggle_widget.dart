import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:playspot/art_core/presentation/locale_cubit.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/font_manager.dart';

class LanguageToggleWidget extends StatelessWidget {
  final bool isCompact;

  const LanguageToggleWidget({super.key, this.isCompact = false});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return BlocBuilder<LocaleCubit, Locale>(
      buildWhen: (prev, curr) => prev.languageCode != curr.languageCode,
      builder: (context, currentLocale) {
        final isArabic = currentLocale.languageCode == 'ar';
        final targetLanguageLabel = isArabic ? 'EN' : 'عربي';

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              context.read<LocaleCubit>().toggleLocale(context);
            },
            borderRadius: BorderRadius.circular(18.r),
            splashColor: colors.accent.withValues(alpha: 0.16),
            highlightColor: colors.accent.withValues(alpha: 0.08),
            child: Container(
              height: 32.h,
              padding: EdgeInsets.symmetric(horizontal: 11.w),
              decoration: BoxDecoration(
                color: colors.surfaceSubtle,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: colors.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  FaIcon(
                    FontAwesomeIcons.globe,
                    size: 13.sp,
                    color: colors.isDark
                        ? colors.secondaryAccent
                        : colors.accent,
                  ),
                  SizedBox(width: 5.w),
                  AppText(
                    text: targetLanguageLabel,
                    style: TextStyle(
                      fontFamily: FontsManager.getFontFamily(context),
                      color: colors.ink,
                      fontSize: 11.5.sp,
                      fontWeight: FontWeight.w700,
                      height: 1.1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
