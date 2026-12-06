import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/art_core/widgets/text_field/app_text_field.dart';

class _StaffOption {
  final String id;
  final String label;
  final IconData icon;

  const _StaffOption({
    required this.id,
    required this.label,
    required this.icon,
  });
}

class StaffCallBottomSheet extends StatefulWidget {
  final Function(String type, String? notes) onSubmit;

  const StaffCallBottomSheet({super.key, required this.onSubmit});

  @override
  State<StaffCallBottomSheet> createState() => _StaffCallBottomSheetState();
}

class _StaffCallBottomSheetState extends State<StaffCallBottomSheet> {
  String _selectedType = 'assistance';
  final TextEditingController _notesController = TextEditingController();

  static const List<_StaffOption> _types = [
    _StaffOption(
      id: 'assistance',
      label: AppStrings.assistance,
      icon: Icons.support_agent_rounded,
    ),
    _StaffOption(
      id: 'cleaning',
      label: AppStrings.cleaning,
      icon: Icons.cleaning_services_rounded,
    ),
    _StaffOption(
      id: 'controller_issue',
      label: AppStrings.controllerIssue,
      icon: Icons.sports_esports_rounded,
    ),
  ];

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
      ),
      padding: EdgeInsets.only(
        left: 24.w,
        right: 24.w,
        top: 16.h,
        bottom: 24.h + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: colors.borderStrong,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            20.verticalSpace,
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(10.w),
                  decoration: BoxDecoration(
                    color: colors.accentSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.room_service_rounded,
                    color: colors.accent,
                    size: 22.sp,
                  ),
                ),
                12.horizontalSpace,
                AppText(
                  text: AppStrings.callStaff.tr(),
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                  color: colors.ink,
                ),
              ],
            ),
            20.verticalSpace,
            ..._types.map((type) => _buildTypeOption(colors, type)),
            16.verticalSpace,
            AppTextField(
              controller: _notesController,
              hint: AppStrings.addNote.tr(),
              maxLines: 2,
              borderRadius: 13.r,
            ),
            24.verticalSpace,
            AppButton(
              content: ButtonContent(label: AppStrings.continueText.tr()),
              behavior: TapBehavior(
                isEnabled: true,
                onTap: () {
                  final noteText = _notesController.text.trim();
                  widget.onSubmit(
                    _selectedType,
                    noteText.isEmpty ? null : noteText,
                  );
                  Navigator.pop(context);
                },
              ),
              buttonConfig: ButtonConfig.gradient(
                width: double.infinity,
                gradient: colors.primaryGradient,
                glowColor: colors.accent,
                borderRadius: 999,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTypeOption(PlaySpotColors colors, _StaffOption type) {
    final isSelected = _selectedType == type.id;
    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            setState(() => _selectedType = type.id);
          },
          borderRadius: BorderRadius.circular(18.r),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: EdgeInsets.symmetric(horizontal: 15.w, vertical: 14.h),
            decoration: BoxDecoration(
              color: isSelected ? colors.accentSoft : colors.surfaceSubtle,
              borderRadius: BorderRadius.circular(18.r),
              border: Border.all(
                color: isSelected ? colors.accent : colors.border,
                width: isSelected ? 1.5 : 1.0,
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(8.w),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? colors.accent.withValues(alpha: 0.16)
                        : colors.surface,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    type.icon,
                    color: isSelected ? colors.accent : colors.inkSecondary,
                    size: 20.sp,
                  ),
                ),
                14.horizontalSpace,
                Expanded(
                  child: AppText(
                    text: type.label.tr(),
                    fontSize: 15.sp,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    color: isSelected ? colors.ink : colors.inkSecondary,
                  ),
                ),
                Icon(
                  isSelected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: isSelected ? colors.accent : colors.inkSecondary,
                  size: 20.sp,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
