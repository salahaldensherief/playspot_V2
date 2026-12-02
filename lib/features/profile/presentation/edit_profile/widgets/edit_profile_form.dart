import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/layout/app_loader.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/art_core/widgets/text_field/app_text_field.dart';
import 'package:playspot/core/utils/app_validators.dart';
import 'package:playspot/features/profile/presentation/edit_profile/edit_profile_state.dart';
import '../edit_profile_cubit.dart';

class EditProfileForm extends StatelessWidget {
  final EditProfileCubit cubit;

  const EditProfileForm({super.key, required this.cubit});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);

    return Form(
      key: cubit.formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppTextField(
            controller: cubit.nameController,
            label: AppStrings.name.tr(),
            hint: AppStrings.name.tr(),
            isRequired: true,
            validator: AppValidators.validateName,
          ),
          SizedBox(height: 18.h),
          AppTextField(
            controller: cubit.emailController,
            label: AppStrings.email.tr(),
            hint: AppStrings.email.tr(),
            isRequired: true,
            textInputType: TextInputType.emailAddress,
            validator: AppValidators.validateEmail,
          ),
          SizedBox(height: 18.h),
          AppTextField(
            controller: cubit.phoneController,
            label: AppStrings.phone.tr(),
            hint: AppStrings.phone.tr(),
            isRequired: true,
            textInputType: TextInputType.phone,
            validator: AppValidators.validatePhone,
          ),
          SizedBox(height: 18.h),
          AppText(
            text: AppStrings.cityGpsLabel.tr(),
            fontSize: 13.5.sp,
            fontWeight: FontWeight.w600,
            color: colors.inkSecondary,
          ),
          SizedBox(height: 8.h),
          BlocBuilder<EditProfileCubit, EditProfileState>(
            bloc: cubit,
            buildWhen: (prev, curr) =>
                prev.user != curr.user || prev.status != curr.status,
            builder: (context, state) {
              final isArabic = context.locale.languageCode == 'ar';
              final isLoading = state.status == EditProfileStatus.loading;

              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: AppTextField(
                      controller: cubit.locationController,
                      hint: AppStrings.tapUpdateLocation.tr(),
                      readOnly: true,
                      prefixIcon: Icons.location_on_outlined,
                    ),
                  ),
                  SizedBox(width: 10.w),
                  SizedBox(
                    width: 104.w,
                    child: AppButton(
                      buttonConfig: ButtonConfig(
                        backgroundColor: colors.accentSoft,
                        borderColor: colors.accent.withValues(alpha: 0.3),
                        textStyle: TextStyle(
                          color: colors.accent,
                          fontSize: 12.5.sp,
                          fontWeight: FontWeight.w700,
                        ),
                        borderRadius: 14.r,
                        height: 50.h,
                        padding: EdgeInsets.symmetric(horizontal: 10.w),
                      ),
                      content: ButtonContent(
                        label: AppStrings.update.tr(),
                        icon: isLoading
                            ? null
                            : Icon(
                                Icons.my_location_rounded,
                                size: 15.sp,
                                color: colors.accent,
                              ),
                        body: isLoading
                            ? SizedBox(
                                width: 16,
                                height: 16,
                                child: AppLoader(
                                  size: 16,
                                  strokeWidth: 2,
                                  color: colors.accent,
                                ),
                              )
                            : null,
                      ),
                      behavior: TapBehavior(
                        isEnabled: !isLoading,
                        onTap: isLoading
                            ? null
                            : () => cubit.updateLocation(isArabic: isArabic),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
