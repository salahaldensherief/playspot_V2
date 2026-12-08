import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';

class CancelBookingReasonDialog extends StatefulWidget {
  const CancelBookingReasonDialog({super.key});

  @override
  State<CancelBookingReasonDialog> createState() =>
      _CancelBookingReasonDialogState();
}

class _CancelBookingReasonDialogState extends State<CancelBookingReasonDialog> {
  final _detailsController = TextEditingController();
  String? _selectedReason;
  bool _showError = false;

  static const _reasons = [
    AppStrings.cancelReasonEmergency,
    AppStrings.cancelReasonCannotArrive,
    AppStrings.cancelReasonPlansChanged,
    AppStrings.cancelReasonOther,
  ];

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  void _submit() {
    final details = _detailsController.text.trim();
    final reason = _selectedReason == AppStrings.cancelReasonOther
        ? details
        : _selectedReason?.tr();
    if (reason == null || reason.isEmpty) {
      setState(() => _showError = true);
      return;
    }
    Navigator.of(context).pop(reason);
  }

  @override
  Widget build(BuildContext context) {
    final otherSelected = _selectedReason == AppStrings.cancelReasonOther;
    final colors = PlaySpotColors.of(context);
    return Dialog(
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppText(
                text: AppStrings.cancelBookingTitle.tr(),
                color: colors.ink,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
              const SizedBox(height: 8),
              AppText(
                text: AppStrings.cancelReasonPrompt.tr(),
                color: colors.inkSecondary,
                fontSize: 13,
              ),
              const SizedBox(height: 16),
              for (final reason in _reasons) ...[
                _reasonOption(colors, reason),
                const SizedBox(height: 8),
              ],
              if (otherSelected) ...[
                TextField(
                  controller: _detailsController,
                  autofocus: true,
                  maxLength: 300,
                  maxLines: 3,
                  minLines: 2,
                  style: TextStyle(color: colors.ink),
                  onChanged: (_) {
                    if (_showError) setState(() => _showError = false);
                  },
                  decoration: InputDecoration(
                    hintText: AppStrings.cancelReasonDetailsHint.tr(),
                    hintStyle: TextStyle(color: colors.inkSecondary),
                    filled: true,
                    fillColor: colors.surfaceSunken,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
              if (_showError) ...[
                const SizedBox(height: 4),
                AppText(
                  text: AppStrings.cancelReasonRequired.tr(),
                  color: colors.danger,
                  fontSize: 12,
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      content: ButtonContent(
                        label: AppStrings.keepBooking.tr(),
                      ),
                      buttonConfig: ButtonConfig(
                        height: 46,
                        borderRadius: 12,
                        backgroundColor: colors.surfaceSunken,
                        borderColor: colors.border,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        textStyle: TextStyle(
                          color: colors.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      behavior: ButtonBehavior.tap(
                        onTap: () => Navigator.of(context).pop(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppButton(
                      content: ButtonContent(label: AppStrings.yesCancel.tr()),
                      buttonConfig: ButtonConfig(
                        height: 46,
                        borderRadius: 12,
                        backgroundColor: colors.danger,
                        borderColor: colors.danger,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        textStyle: TextStyle(
                          color: colors.onAccent,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      behavior: ButtonBehavior.tap(onTap: _submit),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _reasonOption(PlaySpotColors colors, String reason) {
    final selected = _selectedReason == reason;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        key: ValueKey(reason),
        onTap: () => setState(() {
          _selectedReason = reason;
          _showError = false;
        }),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? colors.danger.withValues(alpha: 0.12)
                : colors.surfaceSunken,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? colors.danger : colors.border),
          ),
          child: Row(
            children: [
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                size: 20,
                color: selected ? colors.danger : colors.inkSecondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppText(
                  text: reason.tr(),
                  color: colors.ink,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
