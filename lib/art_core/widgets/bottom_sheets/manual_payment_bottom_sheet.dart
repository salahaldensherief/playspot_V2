import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:image_picker/image_picker.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/utils/app_logger.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/bottom_sheets/payment_method_selector_row.dart';
import 'package:playspot/art_core/widgets/bottom_sheets/payment_receipt_picker_card.dart';
import 'package:playspot/art_core/widgets/cards/play_spot_surface_card.dart';
import 'package:playspot/art_core/widgets/notifications/game_hud_toast.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/art_core/widgets/text_field/app_text_field.dart';
import 'package:playspot/core/di.dart';
import 'package:playspot/core/services/contact_launcher_service.dart';
import 'package:playspot/core/utils/image_picker_utils.dart';
import 'package:playspot/core/utils/payment_form_validators.dart';
import 'package:playspot/features/profile/data/datasources/remote/support_remote_data_source.dart';

class ManualPaymentBottomSheet extends StatefulWidget {
  final double amount;
  final String? walletNumber;
  final String? instaPayAccount;
  final String loungeName;
  final Function(
    String paymentMethod,
    XFile receiptFile,
    String senderAccount,
    String transactionReference,
  )
  onConfirm;

  const ManualPaymentBottomSheet({
    super.key,
    required this.amount,
    this.walletNumber,
    this.instaPayAccount,
    required this.loungeName,
    required this.onConfirm,
  });

  static Future<void> show({
    required BuildContext context,
    required double amount,
    required String loungeName,
    String? walletNumber,
    String? instaPayAccount,
    required Function(
      String paymentMethod,
      XFile receiptFile,
      String senderAccount,
      String transactionReference,
    )
    onConfirm,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: PlaySpotColors.of(context).surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
      ),
      builder: (_) => ManualPaymentBottomSheet(
        amount: amount,
        walletNumber: walletNumber,
        instaPayAccount: instaPayAccount,
        loungeName: loungeName,
        onConfirm: onConfirm,
      ),
    );
  }

  @override
  State<ManualPaymentBottomSheet> createState() =>
      _ManualPaymentBottomSheetState();
}

class _ManualPaymentBottomSheetState extends State<ManualPaymentBottomSheet> {
  final _senderAccountController = TextEditingController();
  final _transactionRefController = TextEditingController();

  String _selectedMethod = 'Vodafone Cash';
  String _vodafoneCashNumber = '';
  String _instaPayAccount = '';
  bool _hasVodafoneCash = false;
  bool _hasInstaPay = false;
  XFile? _receiptFile;
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    _vodafoneCashNumber = widget.walletNumber?.trim() ?? '';
    _instaPayAccount = widget.instaPayAccount?.trim() ?? '';

    _hasVodafoneCash = _vodafoneCashNumber.isNotEmpty;
    _hasInstaPay = _instaPayAccount.isNotEmpty;

    if (_hasVodafoneCash) {
      _selectedMethod = 'Vodafone Cash';
    } else if (_hasInstaPay) {
      _selectedMethod = 'InstaPay';
    }

    _fetchFallbackSettingsIfNeeded();
  }

  Future<void> _fetchFallbackSettingsIfNeeded() async {
    if (!_hasVodafoneCash && !_hasInstaPay) {
      try {
        final settings = await sl<SupportRemoteDataSource>()
            .getSupportSettings();
        if (settings.isNotEmpty) {
          final vcNumber =
              settings['vodafone_cash_number']?.toString().trim() ??
              settings['vodafone_cash']?.toString().trim();
          final ipAccount =
              settings['instapay_account']?.toString().trim() ??
              settings['instapay_number']?.toString().trim() ??
              settings['instapay']?.toString().trim();

          setState(() {
            if (vcNumber != null && vcNumber.isNotEmpty) {
              _vodafoneCashNumber = vcNumber;
              _hasVodafoneCash = true;
              _selectedMethod = 'Vodafone Cash';
            }
            if (ipAccount != null && ipAccount.isNotEmpty) {
              _instaPayAccount = ipAccount;
              _hasInstaPay = true;
              if (!_hasVodafoneCash) {
                _selectedMethod = 'InstaPay';
              }
            }
          });
        }
      } on Object catch (e) {
        AppLogger.debug(
          'ManualPaymentBottomSheet._fetchFallbackSettingsIfNeeded failed: $e',
        );
      }
    }
  }

  @override
  void dispose() {
    _senderAccountController.dispose();
    _transactionRefController.dispose();
    super.dispose();
  }

  String get _activeDestination => _selectedMethod == 'Vodafone Cash'
      ? _vodafoneCashNumber
      : _instaPayAccount;

  void _copyDestination() {
    if (_activeDestination.isEmpty) return;
    Clipboard.setData(ClipboardData(text: _activeDestination));
    HapticFeedback.lightImpact();
    GameHudToast.show(
      context,
      AppStrings.codeCopied.tr(),
      type: ToastType.success,
    );
  }

  Future<void> _pickReceipt(ImageSource source) async {
    try {
      final compressedFile = await ImagePickerUtils.pickAndCompressImage(
        source,
      );
      if (compressedFile != null && mounted) {
        setState(() {
          _receiptFile = compressedFile;
        });
      }
    } on Object {
      if (!mounted) return;
      GameHudToast.show(
        context,
        AppStrings.somethingWentWrong.tr(),
        type: ToastType.error,
      );
    }
  }

  Future<void> _launchWhatsApp() async {
    final senderAccount = _senderAccountController.text.trim();
    final transRef = _transactionRefController.text.trim();
    final message =
        "أهلاً PlaySpot 👋\n"
        "أود تأكيد تحويل $_selectedMethod بقيمة ${widget.amount.toStringAsFixed(0)} ج.م "
        "لصالة ${widget.loungeName}.\n"
        "${senderAccount.isNotEmpty ? 'حساب / رقم التحويل: $senderAccount\n' : ''}"
        "${transRef.isNotEmpty ? 'الرقم المرجعي: $transRef' : ''}";

    await ContactLauncherService.launchWhatsApp(
      phone: _vodafoneCashNumber.isNotEmpty
          ? _vodafoneCashNumber
          : '01012345678',
      message: message,
    );
  }

  void _handleSubmit() {
    final senderAccount = _senderAccountController.text.trim();
    final transRef = _transactionRefController.text.trim();

    final accountError = PaymentFormValidators.validateSenderAccount(
      senderAccount,
    );
    if (accountError != null) {
      GameHudToast.show(context, accountError, type: ToastType.error);
      return;
    }

    final refError = PaymentFormValidators.validateTransactionReference(
      transRef,
    );
    if (refError != null) {
      GameHudToast.show(context, refError, type: ToastType.error);
      return;
    }

    final receiptFile = _receiptFile;
    if (receiptFile == null) {
      GameHudToast.show(
        context,
        AppStrings.uploadReceipt.tr(),
        type: ToastType.error,
      );
      return;
    }

    setState(() => _isUploading = true);
    Navigator.pop(context);
    widget.onConfirm(_selectedMethod, receiptFile, senderAccount, transRef);
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final showMethodSelector = _hasVodafoneCash && _hasInstaPay;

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
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: Icon(Icons.close, color: colors.inkSecondary),
              ),
            ],
          ),
          SizedBox(height: 16.h),

          if (showMethodSelector) ...[
            PaymentMethodSelectorRow(
              hasVodafoneCash: _hasVodafoneCash,
              hasInstaPay: _hasInstaPay,
              selectedMethod: _selectedMethod,
              showBrandAssets: false,
              onSelectMethod: (method) =>
                  setState(() => _selectedMethod = method),
            ),
            SizedBox(height: 16.h),
          ],

          PlaySpotSurfaceCard(
            borderRadius: 18,
            padding: EdgeInsets.all(15.w),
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
                            : '---',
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
                            borderRadius: BorderRadius.circular(10.r),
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
                      text: AppStrings.totalAmount.tr(),
                      fontSize: 13.sp,
                      color: colors.inkSecondary,
                    ),
                    AppText(
                      text:
                          "${widget.amount.toStringAsFixed(2)} ${AppStrings.egp.tr()}",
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

          AppTextField(
            controller: _senderAccountController,
            label: AppStrings.senderWalletOrInstapay.tr(),
            hint: AppStrings.senderWalletOrInstapayHint.tr(),
            textInputType: TextInputType.text,
          ),
          SizedBox(height: 12.h),

          AppTextField(
            controller: _transactionRefController,
            label: AppStrings.transactionReferenceNumber.tr(),
            hint: AppStrings.transactionReferenceHint.tr(),
            textInputType: TextInputType.text,
          ),
          SizedBox(height: 16.h),

          PaymentReceiptPickerCard(
            receiptFile: _receiptFile,
            onPickSource: _pickReceipt,
            onClear: () => setState(() => _receiptFile = null),
          ),
          SizedBox(height: 20.h),

          Row(
            children: [
              Expanded(
                child: AppButton(
                  content: ButtonContent(
                    label: AppStrings.confirmViaWhatsApp.tr(),
                    icon: Icon(
                      TablerIcons.brand_whatsapp,
                      color: colors.success,
                      size: 18.sp,
                    ),
                  ),
                  buttonConfig: ButtonConfig(
                    height: 48.h,
                    backgroundColor: colors.successSoft,
                    borderColor: colors.success.withValues(alpha: 0.45),
                    borderRadius: 999,
                    textStyle: TextStyle(
                      color: colors.success,
                      fontSize: 12.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  behavior: ButtonBehavior.tap(onTap: _launchWhatsApp),
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: AppButton(
                  content: ButtonContent(label: AppStrings.confirmAndPay.tr()),
                  buttonConfig: ButtonConfig(
                    height: 48.h,
                    gradient: colors.primaryGradient,
                    borderRadius: 999,
                  ),
                  behavior: ButtonBehavior.tap(
                    isEnabled: !_isUploading,
                    onTap: _handleSubmit,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 16.h),
        ],
      ),
    );
  }
}
