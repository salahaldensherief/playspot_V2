import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:image_picker/image_picker.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/utils/app_logger.dart';
import 'package:playspot/art_core/widgets/bottom_sheets/payment_method_selector_row.dart';
import 'package:playspot/art_core/widgets/bottom_sheets/payment_receipt_picker_card.dart';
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
import 'package:playspot/features/booking/data/models/booking_params.dart';
import 'package:playspot/features/profile/data/datasources/remote/support_remote_data_source.dart';

import '../checkout_cubit.dart';
import '../checkout_state.dart';

CheckoutCubit? _maybeCheckoutCubit(BuildContext context) {
  try {
    return context.read<CheckoutCubit>();
  } on ProviderNotFoundException {
    return null;
  }
}

class VodafoneCashBottomSheet extends StatefulWidget {
  final double amount;
  final String walletNumber;
  final String? instaPayAccount;
  final String loungeName;
  final String? initialMethod;
  final CheckoutParams? checkoutParams;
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
    this.checkoutParams,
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
    CheckoutParams? checkoutParams,
  }) {
    final cubit = _maybeCheckoutCubit(context);
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: PlaySpotColors.of(context).surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
      ),
      builder: (_) {
        final sheet = VodafoneCashBottomSheet(
          amount: amount,
          walletNumber: walletNumber,
          instaPayAccount: instaPayAccount,
          loungeName: loungeName,
          initialMethod: initialMethod,
          checkoutParams: checkoutParams,
          onConfirm: onConfirm,
        );
        if (cubit == null) return sheet;
        return BlocProvider<CheckoutCubit>.value(value: cubit, child: sheet);
      },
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
  bool _isUploading = false;
  CheckoutCubit? _cubit;

  @override
  void initState() {
    super.initState();
    _cubit = _maybeCheckoutCubit(context);
    _vodafoneCashNumber = widget.walletNumber.trim();
    _instaPayAccount = widget.instaPayAccount?.trim() ?? '';

    _hasVodafoneCash = _vodafoneCashNumber.isNotEmpty;
    _hasInstaPay = _instaPayAccount.isNotEmpty;

    final cubit = _cubit;
    final savedMethod = cubit?.state.draftTransferMethod;
    final savedSupported =
        (savedMethod == 'Vodafone Cash' && _hasVodafoneCash) ||
        (savedMethod == 'InstaPay' && _hasInstaPay);
    final initialMethod =
        (savedSupported ? savedMethod : null) ?? widget.initialMethod;
    if (initialMethod != null && initialMethod.isNotEmpty) {
      _selectedMethod = initialMethod;
    } else if (_hasVodafoneCash) {
      _selectedMethod = 'Vodafone Cash';
    } else if (_hasInstaPay) {
      _selectedMethod = 'InstaPay';
    }

    if (cubit != null) {
      final savedAccount = cubit.state.senderWalletNumber;
      final savedRef = cubit.state.transactionReference;
      if (savedAccount != null && savedAccount.isNotEmpty) {
        _senderAccountController.text = savedAccount;
      }
      if (savedRef != null && savedRef.isNotEmpty) {
        _transactionRefController.text = savedRef;
      }
      _receiptFile = cubit.state.pendingReceiptFile;
      cubit.requestExtendHoldForTransfer(widget.checkoutParams);
    }

    _senderAccountController.addListener(_syncDraftToCubit);
    _transactionRefController.addListener(_syncDraftToCubit);

    _fetchFallbackSettingsIfNeeded();
  }

  void _syncDraftToCubit() {
    if (!mounted) return;
    _cubit?.saveTransferDraft(
      senderAccount: _senderAccountController.text,
      transactionReference: _transactionRefController.text,
      transferMethod: _selectedMethod,
    );
  }

  Future<void> _fetchFallbackSettingsIfNeeded() async {
    if (!_hasVodafoneCash && !_hasInstaPay) {
      if (!sl.isRegistered<SupportRemoteDataSource>()) return;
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
              final draftMethod = _cubit?.state.draftTransferMethod;
              if (vcNumber != null && vcNumber.isNotEmpty) {
                _vodafoneCashNumber = vcNumber;
                _hasVodafoneCash = true;
              }
              if (ipAccount != null && ipAccount.isNotEmpty) {
                _instaPayAccount = ipAccount;
                _hasInstaPay = true;
              }
              if (draftMethod == 'InstaPay' && _hasInstaPay) {
                _selectedMethod = 'InstaPay';
              } else if (draftMethod == 'Vodafone Cash' && _hasVodafoneCash) {
                _selectedMethod = 'Vodafone Cash';
              } else if (_hasVodafoneCash) {
                _selectedMethod = 'Vodafone Cash';
              } else if (_hasInstaPay) {
                _selectedMethod = 'InstaPay';
              }
            });
          }
        }
      } on Object catch (e) {
        AppLogger.debug(
          'VodafoneCashBottomSheet._fetchFallbackSettingsIfNeeded failed: $e',
        );
      }
    }
  }

  @override
  void dispose() {
    _senderAccountController.removeListener(_syncDraftToCubit);
    _transactionRefController.removeListener(_syncDraftToCubit);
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
        setState(() {
          _receiptFile = compressedFile;
        });
        _cubit?.saveTransferDraft(
          receiptFile: compressedFile,
          transferMethod: _selectedMethod,
        );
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

  Future<void> _handleSubmit() async {
    if (_isUploading || _activeDestination.isEmpty) return;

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

    final receipt = _receiptFile;
    if (receipt == null) {
      GameHudToast.show(
        context,
        AppStrings.uploadReceipt.tr(),
        type: ToastType.error,
      );
      return;
    }

    final cubit = _cubit;
    cubit?.saveTransferDraft(
      senderAccount: senderAccount,
      transactionReference: transRef,
      receiptFile: receipt,
      transferMethod: _selectedMethod,
    );

    setState(() => _isUploading = true);

    if (cubit != null && cubit.state.isHoldExpired) {
      final reacquired = await cubit.ensureHoldForTransferSubmit(
        widget.checkoutParams,
      );
      if (!mounted) return;
      if (!reacquired) {
        setState(() => _isUploading = false);
        final msg =
            cubit.state.errorMessage ?? AppStrings.slotTakenTransferSaved.tr();
        GameHudToast.show(context, msg, type: ToastType.error);
        return;
      }
    }

    if (!mounted) return;
    Navigator.pop(context);
    widget.onConfirm(_selectedMethod, receipt, senderAccount, transRef);
  }

  Widget _buildHoldBanner(BuildContext context, PlaySpotColors colors) {
    final cubit = _cubit;
    if (cubit == null) return const SizedBox.shrink();

    return BlocBuilder<CheckoutCubit, CheckoutState>(
      buildWhen: (previous, current) =>
          previous.remainingSeconds != current.remainingSeconds ||
          previous.isHoldExpired != current.isHoldExpired ||
          previous.isSlotTaken != current.isSlotTaken ||
          previous.errorMessage != current.errorMessage,
      builder: (context, state) {
        final isExpired = state.isHoldExpired;
        final bannerColor = isExpired ? colors.danger : colors.warning;
        final bannerBg = isExpired ? colors.dangerSoft : colors.warningSoft;
        final statusLabel = isExpired
            ? AppStrings.holdExpiredLabel.tr()
            : state.formattedRemainingTime;

        return Padding(
          padding: EdgeInsets.only(bottom: 16.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
                decoration: BoxDecoration(
                  color: bannerBg,
                  borderRadius: BorderRadius.circular(14.r),
                  border: Border.all(
                    color: bannerColor.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      isExpired
                          ? TablerIcons.alert_triangle
                          : TablerIcons.clock,
                      size: 18.sp,
                      color: bannerColor,
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: AppText(
                        text: AppStrings.remainingTime.tr(),
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w600,
                        color: colors.ink,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Flexible(
                      child: AppText(
                        text: statusLabel,
                        fontSize: 14.sp,
                        fontWeight: FontWeight.bold,
                        color: bannerColor,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ],
                ),
              ),
              if (state.isSlotTaken) ...[
                SizedBox(height: 8.h),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 14.w,
                    vertical: 10.h,
                  ),
                  decoration: BoxDecoration(
                    color: colors.dangerSoft,
                    borderRadius: BorderRadius.circular(14.r),
                    border: Border.all(color: colors.danger),
                  ),
                  child: AppText(
                    text:
                        state.errorMessage ??
                        AppStrings.slotTakenTransferSaved.tr(),
                    fontSize: 12.sp,
                    color: colors.danger,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final showMethodSelector =
        (_hasVodafoneCash && _hasInstaPay) ||
        (_activeDestination.isEmpty && (_hasVodafoneCash || _hasInstaPay));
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
          _buildHoldBanner(context, colors),

          if (showMethodSelector) ...[
            PaymentMethodSelectorRow(
              hasVodafoneCash: _hasVodafoneCash,
              hasInstaPay: _hasInstaPay,
              selectedMethod: _selectedMethod,
              onSelectMethod: (method) {
                setState(() => _selectedMethod = method);
                _cubit?.selectPaymentMethod(
                  method == 'InstaPay'
                      ? PaymentMethod.instaPay
                      : PaymentMethod.vodafoneCash,
                );
                _cubit?.saveTransferDraft(transferMethod: method);
              },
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

          PaymentReceiptPickerCard(
            receiptFile: _receiptFile,
            onPickSource: _pickReceipt,
            onClear: () {
              setState(() => _receiptFile = null);
              _cubit?.saveTransferDraft(clearReceipt: true);
            },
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
}
