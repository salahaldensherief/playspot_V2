import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/back_button_widget.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/cards/play_spot_surface_card.dart';
import 'package:playspot/art_core/widgets/layout/safe_bottom_spacer.dart';
import 'package:playspot/art_core/widgets/notifications/game_hud_toast.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/art_core/widgets/text_field/app_text_field.dart';
import 'package:playspot/core/di.dart';
import 'package:playspot/core/services/contact_launcher_service.dart';
import 'package:playspot/features/profile/data/datasources/remote/support_remote_data_source.dart';

class HelpSupportScreen extends StatefulWidget {
  const HelpSupportScreen({super.key});

  @override
  State<HelpSupportScreen> createState() => _HelpSupportScreenState();
}

class _HelpSupportScreenState extends State<HelpSupportScreen> {
  final _formKey = GlobalKey<FormState>();
  final _messageController = TextEditingController();
  String _selectedCategory = AppStrings.issueCategoryBooking;
  bool _isSubmitting = false;

  String _whatsappPhone = '';
  String _supportPhone = '';
  String _supportEmail = '';
  List<Map<String, String>> _faqs = [];
  bool _supportLoading = true;
  bool _supportLoadError = false;

  @override
  void initState() {
    super.initState();
    _loadSupportData();
  }

  Future<void> _loadSupportData() async {
    setState(() {
      _supportLoading = true;
      _supportLoadError = false;
    });
    try {
      final dataSource = sl<SupportRemoteDataSource>();
      final settings = await dataSource.getSupportSettings();
      if (!mounted) return;
      final lang = context.locale.languageCode;
      final remoteFaqs = await dataSource.getFaqs(lang);
      if (!mounted) return;
      final faqs = remoteFaqs
          .map((item) {
            final q =
                item['question_$lang'] ??
                item['question_ar'] ??
                item['question_en'] ??
                item['question'] ??
                '';
            final a =
                item['answer_$lang'] ??
                item['answer_ar'] ??
                item['answer_en'] ??
                item['answer'] ??
                '';
            return {'q': q.toString(), 'a': a.toString()};
          })
          .where((f) => (f['q'] ?? '').isNotEmpty)
          .toList();
      setState(() {
        _whatsappPhone = settings['whatsapp_phone']?.toString().trim() ?? '';
        _supportPhone = settings['support_phone']?.toString().trim() ?? '';
        _supportEmail = settings['support_email']?.toString().trim() ?? '';
        _faqs = faqs;
        _supportLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _supportLoading = false;
        _supportLoadError = true;
      });
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _submitTicket() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSubmitting = true);

    try {
      await sl<SupportRemoteDataSource>().createSupportTicket(
        issueType: _selectedCategory,
        message: _messageController.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _messageController.clear();
      });
      GameHudToast.show(
        context,
        AppStrings.ticketSentSuccess.tr(),
        type: ToastType.success,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      GameHudToast.show(
        context,
        AppStrings.ticketSendFailed.tr(),
        type: ToastType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = [
      AppStrings.issueCategoryBooking,
      AppStrings.issueCategoryPayment,
      AppStrings.issueCategoryTechnical,
      AppStrings.issueCategoryOther,
    ];

    final colors = PlaySpotColors.of(context);
    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(
        backgroundColor: colors.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: const BackButtonWidget(),
        title: AppText(
          text: AppStrings.helpSupportTitle.tr(),
          fontSize: 18.sp,
          fontWeight: FontWeight.w800,
          color: colors.ink,
        ),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 24.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_supportLoading) const LinearProgressIndicator(minHeight: 2),
            if (_supportLoadError)
              Padding(
                padding: EdgeInsets.only(bottom: 12.h),
                child: PlaySpotSurfaceCard(
                  key: const ValueKey('support-load-error'),
                  borderRadius: 18,
                  padding: EdgeInsets.all(14.w),
                  child: Row(
                    children: [
                      Expanded(
                        child: AppText(
                          text: AppStrings.supportDataLoadFailed.tr(),
                          fontSize: 13.sp,
                          color: colors.inkSecondary,
                        ),
                      ),
                      SizedBox(width: 10.w),
                      AppButton(
                        content: ButtonContent(label: AppStrings.retry.tr()),
                        buttonConfig: ButtonConfig(
                          height: 40.h,
                          padding: EdgeInsets.symmetric(horizontal: 14.w),
                          backgroundColor: colors.accentSoft,
                          borderRadius: 999,
                          textStyle: TextStyle(
                            color: colors.accent,
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        behavior: ButtonBehavior.tap(onTap: _loadSupportData),
                      ),
                    ],
                  ),
                ),
              ),
            AppText(
              text: AppStrings.sendSupportTicket.tr(),
              fontSize: 15.5.sp,
              fontWeight: FontWeight.w800,
              color: colors.ink,
            ),
            SizedBox(height: 4.h),
            AppText(
              text: AppStrings.supportFormIntro.tr(),
              fontSize: 12.5.sp,
              color: colors.inkSecondary,
            ),
            SizedBox(height: 14.h),
            _buildSupportForm(categories),
            if (_whatsappPhone.isNotEmpty ||
                _supportPhone.isNotEmpty ||
                _supportEmail.isNotEmpty) ...[
              SizedBox(height: 20.h),
              AppText(
                text: AppStrings.supportContactUs.tr(),
                fontSize: 15.5.sp,
                fontWeight: FontWeight.w800,
                color: colors.ink,
              ),
              SizedBox(height: 12.h),
              _buildContactActions(colors),
            ],
            if (_faqs.isNotEmpty) ...[
              SizedBox(height: 20.h),
              AppText(
                text: AppStrings.faqTitle.tr(),
                fontSize: 15.5.sp,
                fontWeight: FontWeight.w800,
                color: colors.ink,
              ),
              SizedBox(height: 14.h),
              _buildFaqSection(),
            ],
            const SafeBottomSpacer(),
          ],
        ),
      ),
    );
  }

  Widget _buildContactActions(PlaySpotColors colors) {
    return Column(
      children: [
        if (_whatsappPhone.isNotEmpty)
          Padding(
            padding: EdgeInsets.only(bottom: 10.h),
            child: _buildContactCard(
              icon: TablerIcons.brand_whatsapp,
              color: colors.success,
              title: AppStrings.supportWhatsApp.tr(),
              onTap: () async {
                final success = await ContactLauncherService.launchWhatsApp(
                  phone: _whatsappPhone,
                  message: AppStrings.supportWhatsAppGreeting.tr(),
                );
                if (!success && mounted) {
                  GameHudToast.show(
                    context,
                    AppStrings.somethingWentWrong.tr(),
                    type: ToastType.error,
                  );
                }
              },
            ),
          ),
        if (_supportPhone.isNotEmpty)
          Padding(
            padding: EdgeInsets.only(bottom: 10.h),
            child: _buildContactCard(
              icon: TablerIcons.phone_call,
              color: colors.accent,
              title: AppStrings.supportCall.tr(),
              onTap: () async {
                final success = await ContactLauncherService.launchPhoneCall(
                  _supportPhone,
                );
                if (!success && mounted) {
                  GameHudToast.show(
                    context,
                    AppStrings.somethingWentWrong.tr(),
                    type: ToastType.error,
                  );
                }
              },
            ),
          ),
        if (_supportEmail.isNotEmpty)
          _buildContactCard(
            icon: TablerIcons.mail,
            color: colors.purple,
            title: AppStrings.supportEmail.tr(),
            onTap: () async {
              final success = await ContactLauncherService.launchEmail(
                email: _supportEmail,
                subject: AppStrings.supportEmailSubject.tr(),
              );
              if (!success && mounted) {
                GameHudToast.show(
                  context,
                  AppStrings.somethingWentWrong.tr(),
                  type: ToastType.error,
                );
              }
            },
          ),
      ],
    );
  }

  Widget _buildContactCard({
    required IconData icon,
    required Color color,
    required String title,
    required VoidCallback onTap,
  }) {
    final colors = PlaySpotColors.of(context);
    return PlaySpotSurfaceCard(
      borderRadius: 18,
      padding: EdgeInsets.symmetric(horizontal: 15.w, vertical: 13.h),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 38.w,
            height: 38.w,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(11.r),
            ),
            child: Icon(icon, color: color, size: 20.sp),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: AppText(
              text: title,
              fontSize: 14.sp,
              fontWeight: FontWeight.w700,
              color: colors.ink,
            ),
          ),
          Icon(
            Icons.arrow_forward_ios_rounded,
            size: 14.sp,
            color: colors.inkMuted,
          ),
        ],
      ),
    );
  }

  Widget _buildSupportForm(List<String> categories) {
    final colors = PlaySpotColors.of(context);
    return PlaySpotSurfaceCard(
      borderRadius: 18,
      padding: EdgeInsets.all(15.w),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText(
              text: AppStrings.selectIssueCategory.tr(),
              fontSize: 11.5.sp,
              fontWeight: FontWeight.w700,
              color: colors.inkSecondary,
            ),
            SizedBox(height: 6.h),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 14.w),
              decoration: BoxDecoration(
                color: colors.surfaceSubtle,
                borderRadius: BorderRadius.circular(13.r),
                border: Border.all(color: colors.border),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedCategory,
                  isExpanded: true,
                  dropdownColor: colors.surface,
                  icon: Icon(
                    Icons.arrow_drop_down,
                    color: colors.accent,
                  ),
                  items: categories.map((catKey) {
                    return DropdownMenuItem<String>(
                      value: catKey,
                      child: AppText(
                        text: catKey.tr(),
                        fontSize: 14.sp,
                        color: colors.ink,
                      ),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _selectedCategory = value);
                    }
                  },
                ),
              ),
            ),
            SizedBox(height: 14.h),
            AppTextField(
              controller: _messageController,
              label: AppStrings.describeIssue.tr(),
              hint: AppStrings.describeIssue.tr(),
              maxLines: 4,
              validator: (val) {
                if (val == null || val.trim().isEmpty) {
                  return AppStrings.isRequired.tr();
                }
                return null;
              },
            ),
            SizedBox(height: 16.h),
            AppButton(
              content: ButtonContent(
                label: _isSubmitting
                    ? AppStrings.processing.tr()
                    : AppStrings.sendSupportTicket.tr(),
              ),
              buttonConfig: ButtonConfig.gradient(
                height: 48.h,
                width: double.infinity,
                gradient: colors.primaryGradient,
                glowColor: colors.accent,
                borderRadius: 999,
              ),
              behavior: ButtonBehavior.tap(
                isEnabled: !_isSubmitting,
                onTap: _submitTicket,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFaqSection() {
    final colors = PlaySpotColors.of(context);
    return Column(
      children: _faqs.map((faq) {
        return Padding(
          padding: EdgeInsets.only(bottom: 12.h),
          child: PlaySpotSurfaceCard(
            borderRadius: 18,
            padding: EdgeInsets.zero,
            child: ExpansionTile(
              shape: const Border(),
              collapsedShape: const Border(),
              tilePadding: EdgeInsets.symmetric(
                horizontal: 15.w,
                vertical: 4.h,
              ),
              iconColor: colors.accent,
              collapsedIconColor: colors.inkSecondary,
              title: AppText(
                text: faq['q'] ?? '',
                fontSize: 14.sp,
                fontWeight: FontWeight.bold,
                color: colors.ink,
              ),
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(15.w, 0, 15.w, 15.h),
                  child: AppText(
                    text: faq['a'] ?? '',
                    fontSize: 13.sp,
                    color: colors.inkSecondary,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
