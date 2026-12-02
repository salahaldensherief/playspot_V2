import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:image_picker/image_picker.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/assets_manager.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/cards/play_spot_surface_card.dart';
import 'package:playspot/art_core/widgets/notifications/game_hud_toast.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/art_core/widgets/text_field/app_text_field.dart';
import 'package:playspot/core/di.dart';
import 'package:playspot/core/services/contact_launcher_service.dart';
import 'package:playspot/core/utils/image_picker_utils.dart';
import 'package:playspot/core/utils/payment_form_validators.dart';
import 'package:playspot/features/profile/data/datasources/remote/support_remote_data_source.dart';

class VodafoneCashBottomSheet extends StatefulWidget {
  final double amount;
  final String walletNumber;
  final String? instaPayAccount;
  final String loungeName;
  final String? initialMethod;
  final Function(
    String paymentMethod,
    XFile receiptFile,
    String senderAccount,
    String transactionReference,
  )
  onConfirm;

  const VodafoneCashBottomSheet({
    super.key,
    required this.amount,
    this.walletNumber = '',
    this.instaPayAccount,
    required this.loungeName,
    this.initialMethod,
    required this.onConfirm,
  });

  static Future<void> show({
    required BuildContext context,
    required double amount,
    required String loungeName,
    required Function(
      String paymentMethod,
      XFile receiptFile,
      String senderAccount,
      String transactionReference,
    )
    onConfirm,
    String walletNumber = '',
    String? instaPayAccount,
    String? initialMethod,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: PlaySpotColors.of(context).surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
      ),
      builder: (_) => VodafoneCashBottomSheet(
        amount: amount,
        walletNumber: walletNumber,
        instaPayAccount: instaPayAccount,
        loungeName: loungeName,
        initialMethod: initialMethod,
        onConfirm: onConfirm,
      ),
    );
  }

  @override
  State<VodafoneCashBottomSheet> createState() =>
      _VodafoneCashBottomSheetState();
}

class _VodafoneCashBottomSheetState extends State<VodafoneCashBottomSheet> {
  final _senderAccountController = TextEditingController();
  final _transactionRefController = TextEditingController();

  String _selectedMethod = 'Vodafone Cash';
  String _vodafoneCashNumber = '';
  String _instaPayAccount = '';
  bool _hasVodafoneCash = false;
  bool _hasInstaPay = false;
  XFile? _receiptFile;
  Uint8List? _receiptBytes;
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    _vodafoneCashNumber = widget.walletNumber.trim();
    _instaPayAccount = widget.instaPayAccount?.trim() ?? '';

    _hasVodafoneCash = _vodafoneCashNumber.isNotEmpty;
    _hasInstaPay = _instaPayAccount.isNotEmpty;

    if (widget.initialMethod != null && widget.initialMethod!.isNotEmpty) {
      _selectedMethod = widget.initialMethod!;
    } else if (_hasVodafoneCash) {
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

          if (mounted) {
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
        }
      } catch (_) {}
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
      final compressedFile = await ImagePickerUtils.pickAndCompressXFile(
        source,
      );
      if (compressedFile != null && mounted) {
        final bytes = await compressedFile.readAsBytes();
        if (!mounted) return;
        setState(() {
          _receiptFile = compressedFile;
          _receiptBytes = bytes;
        });
      }
    } catch (e) {
      if (!mounted) return;
      GameHudToast.show(
        context,
        AppStrings.somethingWentWrong.tr(),
        type: ToastType.error,
      );
    }
  }

  Future<void> _launchWhatsApp() async {
    final isArabic = context.locale.languageCode == 'ar';
    final targetPhone = _vodafoneCashNumber.isNotEmpty
        ? _vodafoneCashNumber
        : widget.walletNumber.trim();

    if (targetPhone.isEmpty) {
      GameHudToast.show(
        context,
        isArabic
            ? 'رقم هاتف الصالة غير متوفر حالياً لتأكيد الواتساب'
            : 'Lounge phone number is currently unavailable',
        type: ToastType.error,
      );
      return;
    }

    final senderAccount = _senderAccountController.text.trim();
    final transRef = _transactionRefController.text.trim();
    final formattedAmount = widget.amount.toStringAsFixed(2);
    final message =
        "أهلاً PlaySpot 👋\n"
        "أود تأكيد تحويل $_selectedMethod بقيمة $formattedAmount ${AppStrings.egp.tr()} "
        "لصالة ${widget.loungeName}.\n"
        "${senderAccount.isNotEmpty ? 'حساب / رقم التحويل: $senderAccount\n' : ''}"
        "${transRef.isNotEmpty ? 'الرقم المرجعي: $transRef' : ''}";

    await ContactLauncherService.launchWhatsApp(
      phone: targetPhone,
      message: message,
    );
  }

  void _handleSubmit() {
    if (_isUploading || _activeDestination.isEmpty) return;

    final isArabic = context.locale.languageCode == 'ar';
    final senderAccount = _senderAccountController.text.trim();
    final transRef = _transactionRefController.text.trim();

    final accountError = PaymentFormValidators.validateSenderAccount(
      senderAccount,
      isArabic: isArabic,
    );
    if (accountError != null) {
      GameHudToast.show(context, accountError, type: ToastType.error);
      return;
    }

    final refError = PaymentFormValidators.validateTransactionReference(
      transRef,
      isArabic: isArabic,
    );
    if (refError != null) {
      GameHudToast.show(context, refError, type: ToastType.error);
      return;
    }

    final receipt = _receiptFile;
    if (receipt == null) {
      GameHudToast.show(
        context,
        AppStrings.uploadReceipt.tr(),
        type: ToastType.error,
      );
      return;
    }

    setState(() => _isUploading = true);
    Navigator.pop(context);
    widget.onConfirm(_selectedMethod, receipt, senderAccount, transRef);
  }

  @override
  Widget build(BuildContext context) {
    final showMethodSelector = _hasVodafoneCash && _hasInstaPay;
    final colors = PlaySpotColors.of(context);

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.only(
        left: 24.w,
        right: 24.w,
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
                      title: 'Vodafone Cash',
                      isSelected: _selectedMethod == 'Vodafone Cash',
                      imagePath: AssetsManager.vodafoneCashLogo,
                      imageFit: BoxFit.cover,
                      imageBorderRadius: 6.r,
                      onTap: () =>
                          setState(() => _selectedMethod = 'Vodafone Cash'),
                    ),
                  ),
                if (_hasVodafoneCash && _hasInstaPay) SizedBox(width: 12.w),
                if (_hasInstaPay)
                  Expanded(
                    child: _buildMethodTile(
                      colors: colors,
                      title: 'InstaPay',
                      isSelected: _selectedMethod == 'InstaPay',
                      imagePath: AssetsManager.instaPayLogo,
                      imageBgColor: Colors.white,
                      imageBorderRadius: 4.r,
                      onTap: () => setState(() => _selectedMethod = 'InstaPay'),
                    ),
                  ),
              ],
            ),
            SizedBox(height: 16.h),
          ],

          PlaySpotSurfaceCard(
            borderRadius: 18,
            backgroundColor: colors.surfaceSubtle,
            elevated: false,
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
                            : AppStrings.transferDestinationUnavailable.tr(),
                        fontSize: 18.sp,
                        fontWeight: FontWeight.bold,
                        color: colors.accent,
                      ),
                    ),
                    SizedBox(width: 8.w),
                    if (_activeDestination.isNotEmpty)
                      InkWell(
                        onTap: _copyDestination,
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          alignment: Alignment.center,
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 10.w,
                              vertical: 6.h,
                            ),
                            decoration: BoxDecoration(
                              color: colors.accentSoft,
                              borderRadius: BorderRadius.circular(999),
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
                      ),
                  ],
                ),
                  SizedBox(height: 12.h),
                  Divider(color: colors.border, height: 1),
                  SizedBox(height: 12.h),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      AppText(
                        text: AppStrings.transferAmountDue.tr(),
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

          AppText(
            text: AppStrings.receiptAttachmentPendingNotice.tr(),
            fontSize: 12.sp,
            color: colors.inkSecondary,
          ),
          SizedBox(height: 12.h),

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

          AppText(
            text: AppStrings.uploadReceipt.tr(),
            fontSize: 14.sp,
            fontWeight: FontWeight.bold,
            color: colors.ink,
          ),
          SizedBox(height: 8.h),

          if (_receiptBytes case final receiptBytes?) ...[
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14.r),
                  child: Image.memory(
                    receiptBytes,
                    height: 150.h,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
                PositionedDirectional(
                  top: 8,
                  end: 8,
                  child: CircleAvatar(
                    backgroundColor: Colors.black.withValues(alpha: 0.7),
                    radius: 16,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      icon: const Icon(
                        Icons.close,
                        color: Colors.white,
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
                  child: InkWell(
                    onTap: () => _pickReceipt(ImageSource.gallery),
                    borderRadius: BorderRadius.circular(12.r),
                    child: Container(
                      padding: EdgeInsets.symmetric(vertical: 20.h),
                      decoration: BoxDecoration(
                        color: colors.surfaceSunken,
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(color: colors.border),
                      ),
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
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: InkWell(
                    onTap: () => _pickReceipt(ImageSource.camera),
                    borderRadius: BorderRadius.circular(12.r),
                    child: Container(
                      padding: EdgeInsets.symmetric(vertical: 20.h),
                      decoration: BoxDecoration(
                        color: colors.surfaceSunken,
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(color: colors.border),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            TablerIcons.camera,
                            color: colors.purple,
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
                ),
              ],
            ),
          ],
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
                    borderColor: colors.success,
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
                  content: ButtonContent(
                    label: AppStrings.submitTransferProof.tr(),
                  ),
                  buttonConfig: ButtonConfig(
                    height: 48.h,
                    gradient: colors.primaryGradient,
                    borderRadius: 999,
                  ),
                  behavior: ButtonBehavior.tap(
                    isEnabled: !_isUploading && _activeDestination.isNotEmpty,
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
