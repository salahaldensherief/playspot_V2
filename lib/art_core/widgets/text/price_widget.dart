import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../app_strings.dart';
import '../../theme/play_spot_theme.dart';
import 'font_manager.dart';

class PriceWidget extends StatelessWidget {
  final double price;
  final double? fontSize;
  final double? currencyFontSize;
  final Color? color;
  final bool showCurrency;
  final String? fontFamily;

  const PriceWidget({
    super.key,
    required this.price,
    this.fontSize,
    this.currencyFontSize,
    this.color,
    this.showCurrency = true,
    this.fontFamily,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final effectiveColor = color ?? colors.accent;
    final effectiveFamily = fontFamily ?? FontsManager.getFontFamily(context);
    final amount = NumberFormat(
      '#,##0.##',
      context.locale.toLanguageTag(),
    ).format(price);

    return RichText(
      textScaler: MediaQuery.textScalerOf(context),
      text: TextSpan(
        children: [
          TextSpan(
            text: amount,
            style: TextStyle(
              color: effectiveColor,
              fontSize: fontSize ?? 18.sp,
              fontWeight: FontWeight.w800,
              fontFamily: effectiveFamily,
            ),
          ),
          if (showCurrency)
            TextSpan(
              text: ' ${AppStrings.egp.tr()}',
              style: TextStyle(
                color: effectiveColor,
                fontSize: FontsManager.getScaledFontSize(
                  context,
                  currencyFontSize ?? 11.sp,
                ),
                fontWeight: FontWeight.w700,
                fontFamily: FontsManager.getFontFamily(context),
              ),
            ),
        ],
      ),
    );
  }
}
