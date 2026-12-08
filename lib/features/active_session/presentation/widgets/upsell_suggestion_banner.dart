import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../art_core/app_strings.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/buttons/app_button.dart';
import '../../../../art_core/widgets/buttons/res/button_behavior.dart';
import '../../../../art_core/widgets/buttons/res/button_content.dart';
import '../../../../art_core/widgets/buttons/res/button_style_config.dart';
import '../../../../art_core/widgets/images/app_images.dart';
import '../../../../art_core/widgets/text/app_text.dart';
import '../../domain/entities/order_item.dart';
import '../active_session_cubit.dart';
import '../active_session_state.dart';

class UpsellSuggestionBanner extends StatefulWidget {
  const UpsellSuggestionBanner({super.key});

  @override
  State<UpsellSuggestionBanner> createState() => _UpsellSuggestionBannerState();
}

class _UpsellSuggestionBannerState extends State<UpsellSuggestionBanner> {
  String? _recordedSuggestionId;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ActiveSessionCubit, ActiveSessionState>(
      buildWhen: (prev, curr) =>
          prev.upsellSuggestions != curr.upsellSuggestions ||
          prev.upsellImpressionsCount != curr.upsellImpressionsCount ||
          prev.orderStatus != curr.orderStatus,
      builder: (context, state) {
        if (state.upsellSuggestions.isEmpty) {
          return const SizedBox.shrink();
        }

        final suggestion = state.upsellSuggestions.first;
        final cubit = context.read<ActiveSessionCubit>();

        // Record impression once when rendered
        if (_recordedSuggestionId != suggestion.ruleId) {
          _recordedSuggestionId = suggestion.ruleId;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              cubit.recordUpsellImpression(suggestion);
            }
          });
        }

        final colors = PlaySpotColors.of(context);
        final isArabic = context.locale.languageCode == 'ar';
        final title = suggestion.getName(isArabic);
        final price = suggestion.finalPrice;
        final imageUrl = suggestion.imageUrl;

        return Container(
          width: double.infinity,
          margin: EdgeInsetsDirectional.only(bottom: 16.h),
          padding: EdgeInsetsDirectional.all(14.w),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(18.r),
            border: Border.all(
              color: colors.purple.withValues(alpha: 0.35),
              width: 1.2,
            ),
            boxShadow: colors.cardShadow,
          ),
          child: Row(
            children: [
              if (imageUrl != null && imageUrl.isNotEmpty) ...[
                AppImage(
                  urlImg: imageUrl,
                  width: 44.w,
                  height: 44.w,
                  fit: BoxFit.cover,
                  borderRadius: 12.r,
                ),
                SizedBox(width: 10.w),
              ] else ...[
                Container(
                  width: 44.w,
                  height: 44.w,
                  decoration: BoxDecoration(
                    color: colors.purpleSoft,
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Icon(
                    suggestion.isCombo
                        ? Icons.fastfood_rounded
                        : Icons.local_cafe_rounded,
                    color: colors.purple,
                    size: 22.sp,
                  ),
                ),
                SizedBox(width: 10.w),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: EdgeInsetsDirectional.symmetric(
                            horizontal: 7.w,
                            vertical: 2.h,
                          ),
                          decoration: BoxDecoration(
                            color: colors.purpleSoft,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: AppText(
                            text: AppStrings.specialOffer.tr(),
                            fontSize: 10.sp,
                            fontWeight: FontWeight.bold,
                            color: colors.purple,
                          ),
                        ),
                        if (suggestion.discountPercent > 0) ...[
                          SizedBox(width: 6.w),
                          AppText(
                            text: "-${suggestion.discountPercent.toInt()}%",
                            fontSize: 10.sp,
                            fontWeight: FontWeight.bold,
                            color: colors.success,
                          ),
                        ],
                      ],
                    ),
                    SizedBox(height: 3.h),
                    AppText(
                      text: title,
                      fontSize: 13.sp,
                      fontWeight: FontWeight.bold,
                      color: colors.ink,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    AppText(
                      text:
                          "${price.toStringAsFixed(2)} ${AppStrings.egpSymbol.tr()}",
                      fontSize: 11.5.sp,
                      fontWeight: FontWeight.w600,
                      color: colors.accent,
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8.w),
              AppButton(
                content: ButtonContent(
                  label: AppStrings.addSuggestion.tr(),
                  icon: Icon(Icons.add, size: 14.sp, color: Colors.white),
                ),
                behavior: TapBehavior(
                  isEnabled: state.orderStatus != ActionStatus.loading,
                  onTap: () {
                    final orderItem = OrderItem(
                      id: suggestion.targetId,
                      name: title,
                      nameAr: suggestion.nameAr,
                      nameEn: suggestion.nameEn,
                      price: price,
                      quantity: 1,
                      isCombo: suggestion.isCombo,
                      upsellRuleId: suggestion.ruleId,
                    );
                    cubit.placeOrder([orderItem]);
                  },
                ),
                buttonConfig: ButtonConfig(
                  height: 36.h,
                  padding: EdgeInsets.symmetric(horizontal: 12.w),
                  backgroundColor: colors.purple,
                  borderRadius: 999,
                  textStyle: TextStyle(
                    fontSize: 12.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
              SizedBox(width: 4.w),
              IconButton(
                icon: Icon(
                  Icons.close_rounded,
                  size: 18.sp,
                  color: colors.inkSecondary,
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: () => cubit.dismissUpsellSuggestion(suggestion),
              ),
            ],
          ),
        );
      },
    );
  }
}
