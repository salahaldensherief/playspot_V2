import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../art_core/app_strings.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/buttons/app_button.dart';
import '../../../../art_core/widgets/buttons/res/button_behavior.dart';
import '../../../../art_core/widgets/buttons/res/button_content.dart';
import '../../../../art_core/widgets/buttons/res/button_style_config.dart';
import '../../../../art_core/widgets/cards/play_spot_surface_card.dart';
import '../../../../art_core/widgets/images/x_file_image.dart';
import '../../../../art_core/widgets/notifications/game_hud_toast.dart';
import '../../../../art_core/widgets/text/app_text.dart';

class TournamentPaymentBottomSheet extends StatefulWidget {
  final double entryFee;
  final String? vodafoneCashNumber;
  final String? instaPayAccount;
  final Function(String paymentMethod, XFile receiptFile) onSubmit;

  const TournamentPaymentBottomSheet({
    super.key,
    required this.entryFee,
    this.vodafoneCashNumber,
    this.instaPayAccount,
    required this.onSubmit,
  });

  static Future<void> show({
    required BuildContext context,
    required double entryFee,
    String? vodafoneCashNumber,
    String? instaPayAccount,
    required Function(String paymentMethod, XFile receiptFile) onSubmit,
  }) {
    final colors = PlaySpotColors.of(context);
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
      ),
      builder: (_) => TournamentPaymentBottomSheet(
        entryFee: entryFee,
        vodafoneCashNumber: vodafoneCashNumber,
        instaPayAccount: instaPayAccount,
        onSubmit: onSubmit,
      ),
    );
  }

  @override
  State<TournamentPaymentBottomSheet> createState() =>
      _TournamentPaymentBottomSheetState();
}

class _TournamentPaymentBottomSheetState
    extends State<TournamentPaymentBottomSheet> {
  String _selectedMethod = 'Vodafone Cash';
  String _vodafoneCashNumber = '';
  String _instaPayAccount = '';
  bool _hasVodafoneCash = false;
  bool _hasInstaPay = false;
  XFile? _receiptFile;
  bool _isUploading = false;

  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _vodafoneCashNumber = widget.vodafoneCashNumber?.trim() ?? '';
    _instaPayAccount = widget.instaPayAccount?.trim() ?? '';

    _hasVodafoneCash = _vodafoneCashNumber.isNotEmpty;
    _hasInstaPay = _instaPayAccount.isNotEmpty;

    if (_hasVodafoneCash) {
      _selectedMethod = 'Vodafone Cash';
    } else if (_hasInstaPay) {
      _selectedMethod = 'InstaPay';
    }
  }

  String get _activeDestination => _selectedMethod == 'Vodafone Cash'
      ? _vodafoneCashNumber
      : _instaPayAccount;

  void _copyDestination() {
    Clipboard.setData(ClipboardData(text: _activeDestination));
    GameHudToast.show(
      context,
      AppStrings.codeCopied.tr(),
      type: ToastType.success,
    );
  }

  Future<void> _pickReceipt(ImageSource source) async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1200,
      );

      if (picked != null) {
        final length = await picked.length();
        if (length > 5 * 1024 * 1024) {
          if (mounted) {
            GameHudToast.show(
              context,
              AppStrings.receiptImageSizeLimit.tr(),
              type: ToastType.error,
            );
          }
          return;
        }
        setState(() {
          _receiptFile = picked;
        });
      }
    } on Object catch (e) {
      if (mounted) {
        GameHudToast.show(
          context,
          AppStrings.errorPickingImage.tr(args: ['$e']),
          type: ToastType.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final showMethodSelector = _hasVodafoneCash && _hasInstaPay;
    final receiptFile = _receiptFile;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsetsDirectional.only(
        start: 24.w,
        end: 24.w,
        top: 24.w,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24.w,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(10.w),
                decoration: BoxDecoration(
                  color: colors.accentSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  TablerIcons.receipt_2,
                  color: colors.accent,
                  size: 24.sp,
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: AppText(
                  text: AppStrings.paymentInstructions.tr(),
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                  color: colors.ink,
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(Icons.close, color: colors.inkSecondary),
              ),
            ],
          ),
          SizedBox(height: 16.h),

          PlaySpotSurfaceCard(
            borderRadius: 18,
            padding: EdgeInsets.all(15.w),
            backgroundColor: colors.surfaceSubtle,
            elevated: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  text: _selectedMethod == 'Vodafone Cash'
                      ? AppStrings.vodafoneCashWalletNumber.tr()
                      : AppStrings.instaPayDetails.tr(),
                  fontSize: 12.sp,
                  color: colors.inkSecondary,
                ),
                SizedBox(height: 6.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: AppText(
                        text: _activeDestination.isNotEmpty
                            ? _activeDestination
                            : AppStrings.noInternetConnection.tr(),
                        fontSize: 18.sp,
                        fontWeight: FontWeight.bold,
                        color: colors.accent,
                      ),
                    ),
                    SizedBox(width: 8.w),
                    if (_activeDestination.isNotEmpty)
                      GestureDetector(
                        onTap: _copyDestination,
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 10.w,
                            vertical: 6.h,
                          ),
                          decoration: BoxDecoration(
                            color: colors.accentSoft,
                            borderRadius: BorderRadius.circular(8.r),
                            border: Border.all(
                              color: colors.accent.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                TablerIcons.copy,
                                size: 14.sp,
                                color: colors.accent,
                              ),
                              SizedBox(width: 4.w),
                              AppText(
                                text: AppStrings.copyNumber.tr(),
                                fontSize: 12.sp,
                                color: colors.accent,
                                fontWeight: FontWeight.bold,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                SizedBox(height: 12.h),
                Divider(color: colors.border, height: 1.h),
                SizedBox(height: 12.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    AppText(
                      text: AppStrings.entryFee.tr(),
                      fontSize: 13.sp,
                      color: colors.inkSecondary,
                    ),
                    AppText(
                      text:
                          '${widget.entryFee.toStringAsFixed(2)} ${AppStrings.egp.tr()}',
                      fontSize: 16.sp,
                      fontWeight: FontWeight.bold,
                      color: colors.ink,
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(height: 16.h),

          if (showMethodSelector) ...[
            AppText(
              text: AppStrings.paymentMethod.tr(),
              fontSize: 14.sp,
              fontWeight: FontWeight.bold,
              color: colors.ink,
            ),
            SizedBox(height: 8.h),
            Row(
              children: [
                if (_hasVodafoneCash)
                  Expanded(
                    child: _buildMethodTile(
                      colors: colors,
                      title: AppStrings.vodafoneCash.tr(),
                      isSelected: _selectedMethod == 'Vodafone Cash',
                      icon: TablerIcons.wallet,
                      onTap: () =>
                          setState(() => _selectedMethod = 'Vodafone Cash'),
                    ),
                  ),
                if (_hasVodafoneCash && _hasInstaPay) SizedBox(width: 12.w),
                if (_hasInstaPay)
                  Expanded(
                    child: _buildMethodTile(
                      colors: colors,
                      title: AppStrings.instaPay.tr(),
                      isSelected: _selectedMethod == 'InstaPay',
                      icon: TablerIcons.device_mobile,
                      onTap: () => setState(() => _selectedMethod = 'InstaPay'),
                    ),
                  ),
              ],
            ),
            SizedBox(height: 16.h),
          ],

          AppText(
            text: AppStrings.uploadReceipt.tr(),
            fontSize: 14.sp,
            fontWeight: FontWeight.bold,
            color: colors.ink,
          ),
          SizedBox(height: 8.h),

          if (receiptFile != null) ...[
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12.r),
                  child: XFileImage(
                    file: receiptFile,
                    height: 150.h,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
                PositionedDirectional(
                  top: 8,
                  end: 8,
                  child: CircleAvatar(
                    backgroundColor: const Color(
                      0xFF0F172A,
                    ).withValues(alpha: 0.75),
                    radius: 16,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      icon: Icon(
                        Icons.close,
                        color: colors.onDarkSurface,
                        size: 18,
                      ),
                      onPressed: () => setState(() => _receiptFile = null),
                    ),
                  ),
                ),
              ],
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: PlaySpotSurfaceCard(
                    padding: EdgeInsets.symmetric(vertical: 20.h),
                    borderRadius: 14,
                    backgroundColor: colors.surfaceSubtle,
                    elevated: false,
                    onTap: () => _pickReceipt(ImageSource.gallery),
                    child: Column(
                      children: [
                        Icon(
                          TablerIcons.photo,
                          color: colors.accent,
                          size: 24.sp,
                        ),
                        SizedBox(height: 6.h),
                        AppText(
                          text: AppStrings.selectReceiptImage.tr(),
                          fontSize: 11.sp,
                          color: colors.inkSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: PlaySpotSurfaceCard(
                    padding: EdgeInsets.symmetric(vertical: 20.h),
                    borderRadius: 14,
                    backgroundColor: colors.surfaceSubtle,
                    elevated: false,
                    onTap: () => _pickReceipt(ImageSource.camera),
                    child: Column(
                      children: [
                        Icon(
                          TablerIcons.camera,
                          color: colors.accent,
                          size: 24.sp,
                        ),
                        SizedBox(height: 6.h),
                        AppText(
                          text: AppStrings.camera.tr(),
                          fontSize: 11.sp,
                          color: colors.inkSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
          SizedBox(height: 20.h),

          AppButton(
            content: ButtonContent(label: AppStrings.submitPayment.tr()),
            buttonConfig: ButtonConfig(
              height: 48.h,
              gradient: colors.primaryGradient,
              borderRadius: 999,
            ),
            behavior: ButtonBehavior.tap(
              isEnabled: receiptFile != null && !_isUploading,
              onTap: () async {
                if (receiptFile == null) {
                  GameHudToast.show(
                    context,
                    AppStrings.uploadReceipt.tr(),
                    type: ToastType.error,
                  );
                  return;
                }
                setState(() => _isUploading = true);
                final nav = Navigator.of(context);
                await widget.onSubmit(_selectedMethod, receiptFile);
                if (mounted) {
                  setState(() => _isUploading = false);
                  nav.pop();
                }
              },
            ),
          ),
          SizedBox(height: 16.h),
        ],
      ),
    );
  }

  Widget _buildMethodTile({
    required PlaySpotColors colors,
    required String title,
    required bool isSelected,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return PlaySpotSurfaceCard(
      padding: EdgeInsets.all(12.w),
      borderRadius: 14,
      backgroundColor: isSelected ? colors.accentSoft : colors.surfaceSubtle,
      borderColor: isSelected ? colors.accent : colors.border,
      borderWidth: isSelected ? 1.5 : 1.0,
      elevated: false,
      onTap: onTap,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            color: isSelected ? colors.accent : colors.inkSecondary,
            size: 18.sp,
          ),
          SizedBox(width: 8.w),
          AppText(
            text: title,
            fontSize: 12.sp,
            fontWeight: FontWeight.bold,
            color: isSelected ? colors.accent : colors.ink,
          ),
        ],
      ),
    );
  }
}
