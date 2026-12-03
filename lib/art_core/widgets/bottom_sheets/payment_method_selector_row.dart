import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/assets_manager.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';

/// Shared selector row for Vodafone Cash & InstaPay transfer methods.
class PaymentMethodSelectorRow extends StatelessWidget {
  final bool hasVodafoneCash;
  final bool hasInstaPay;
  final String selectedMethod;
  final ValueChanged<String> onSelectMethod;
  final bool showBrandAssets;

  const PaymentMethodSelectorRow({
    super.key,
    required this.hasVodafoneCash,
    required this.hasInstaPay,
    required this.selectedMethod,
    required this.onSelectMethod,
    this.showBrandAssets = true,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText(
          text: AppStrings.paymentMethod.tr(),
          fontSize: 14.sp,
          fontWeight: FontWeight.bold,
          color: colors.ink,
        ),
        SizedBox(height: 8.h),
        Row(
          children: [
            if (hasVodafoneCash)
              Expanded(
                child: _buildMethodTile(
                  colors: colors,
                  title: 'Vodafone Cash',
                  isSelected: selectedMethod == 'Vodafone Cash',
                  imagePath: showBrandAssets
                      ? AssetsManager.vodafoneCashLogo
                      : null,
                  imageFit: BoxFit.cover,
                  imageBorderRadius: 6.r,
                  icon: showBrandAssets ? null : TablerIcons.wallet,
                  onTap: () => onSelectMethod('Vodafone Cash'),
                ),
              ),
            if (hasVodafoneCash && hasInstaPay) SizedBox(width: 12.w),
            if (hasInstaPay)
              Expanded(
                child: _buildMethodTile(
                  colors: colors,
                  title: 'InstaPay',
                  isSelected: selectedMethod == 'InstaPay',
                  imagePath: showBrandAssets
                      ? AssetsManager.instaPayLogo
                      : null,
                  imageBgColor: showBrandAssets ? Colors.white : null,
                  imageBorderRadius: 4.r,
                  icon: showBrandAssets ? null : TablerIcons.device_mobile,
                  onTap: () => onSelectMethod('InstaPay'),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildMethodTile({
    required PlaySpotColors colors,
    required String title,
    required bool isSelected,
    String? imagePath,
    BoxFit imageFit = BoxFit.contain,
    Color? imageBgColor,
    double? imageBorderRadius,
    IconData? icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12.r),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 12.h),
        decoration: BoxDecoration(
          color: isSelected ? colors.accentSoft : colors.surfaceSubtle,
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(
            color: isSelected ? colors.accent : colors.border,
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (imagePath != null)
              Container(
                decoration: BoxDecoration(
                  color: imageBgColor ?? Colors.transparent,
                  borderRadius: BorderRadius.circular(imageBorderRadius ?? 4.r),
                ),
                padding: imageBgColor != null
                    ? EdgeInsets.all(2.w)
                    : EdgeInsets.zero,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(imageBorderRadius ?? 4.r),
                  child: Image.asset(
                    imagePath,
                    width: 20.w,
                    height: 20.w,
                    fit: imageFit,
                  ),
                ),
              )
            else if (icon != null)
              Icon(
                icon,
                color: isSelected ? colors.accent : colors.inkSecondary,
                size: 18.sp,
              ),
            SizedBox(width: 6.w),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: AppText(
                  text: title,
                  fontSize: 12.sp,
                  fontWeight: FontWeight.bold,
                  color: isSelected ? colors.accent : colors.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
