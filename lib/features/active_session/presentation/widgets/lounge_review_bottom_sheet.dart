import 'package:dartz/dartz.dart' hide State;
import '../../../../core/error/failures.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/notifications/game_hud_toast.dart';
import 'package:playspot/art_core/widgets/rating/interactive_rating_input.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/art_core/widgets/text_field/app_text_field.dart';

class LoungeReviewBottomSheet extends StatefulWidget {
  final String loungeName;

  /// Right means the backend confirmed persistence; Left leaves the sheet open.
  final Future<Either<Failure, void>> Function(double rating, String? comment)
  onSubmit;

  const LoungeReviewBottomSheet({
    super.key,
    required this.loungeName,
    required this.onSubmit,
  });

  @override
  State<LoungeReviewBottomSheet> createState() =>
      _LoungeReviewBottomSheetState();
}

class _LoungeReviewBottomSheetState extends State<LoungeReviewBottomSheet> {
  double _rating = 5.0;
  bool _submitting = false;
  String? _error;
  final _commentController = TextEditingController();

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting || _rating <= 0) return;
    final route = ModalRoute.of(context);
    final comment = _commentController.text.trim();
    setState(() {
      _submitting = true;
      _error = null;
    });
    Either<Failure, void> result;
    try {
      result = await widget.onSubmit(_rating, comment.isEmpty ? null : comment);
    } on Object catch (_) {
      result = const Left(ServerFailure(AppStrings.reviewSubmissionFailed));
    }
    if (!mounted) return;
    result.fold(
      (failure) {
        setState(() {
          _submitting = false;
          _error = failure.message.isEmpty
              ? AppStrings.reviewSubmissionFailed.tr()
              : failure.message.tr();
        });
      },
      (_) {
        setState(() {
          _submitting = false;
        });
        // A late result must never pop a different route pushed above this sheet.
        if (route?.isCurrent != true) return;
        GameHudToast.show(
          context,
          AppStrings.reviewSubmittedSuccess.tr(),
          type: ToastType.success,
        );
        Navigator.pop(context, true);
      },
    );
  }

  String _getRatingLabel(double rating) {
    if (rating >= 4.5) return AppStrings.ratingExcellent.tr();
    if (rating >= 3.5) return AppStrings.ratingVeryGood.tr();
    if (rating >= 2.5) return AppStrings.ratingGood.tr();
    if (rating >= 1.5) return AppStrings.ratingFair.tr();
    return AppStrings.ratingPoor.tr();
  }

  Color _getRatingColor(PlaySpotColors colors, double rating) {
    if (rating >= 4.0) return colors.warning;
    if (rating >= 3.0) return colors.gold;
    if (rating >= 2.0) return colors.coral;
    return colors.danger;
  }

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    final ratingColor = _getRatingColor(colors, _rating);
    return PopScope(
      canPop: !_submitting,
      child: Container(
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
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: IconButton(
                  key: const ValueKey('review-close'),
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  onPressed: _submitting ? null : () => Navigator.pop(context),
                  icon: Icon(Icons.close, color: colors.inkSecondary),
                ),
              ),
              20.verticalSpace,
              AppText(
                text: AppStrings.rateExperience.tr(),
                fontSize: 20.sp,
                fontWeight: FontWeight.bold,
                color: colors.ink,
              ),
              8.verticalSpace,
              AppText(
                text: AppStrings.howWasYourSession.tr(
                  args: [widget.loungeName],
                ),
                fontSize: 14.sp,
                color: colors.inkSecondary,
                textAlign: TextAlign.center,
              ),
              24.verticalSpace,
              _buildRatingBar(),
              12.verticalSpace,
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AppText(
                    text: _rating.toStringAsFixed(1),
                    fontSize: 24.sp,
                    fontWeight: FontWeight.bold,
                    color: ratingColor,
                  ),
                  8.horizontalSpace,
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 10.w,
                      vertical: 4.h,
                    ),
                    decoration: BoxDecoration(
                      color: ratingColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: ratingColor.withValues(alpha: 0.3),
                        width: 1,
                      ),
                    ),
                    child: AppText(
                      text: _getRatingLabel(_rating),
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w600,
                      color: ratingColor,
                    ),
                  ),
                ],
              ),
              24.verticalSpace,
              AppTextField(
                controller: _commentController,
                hint: AppStrings.feedbackHint.tr(),
                maxLines: 3,
                borderRadius: 13.r,
              ),
              if (_error != null)
                Padding(
                  padding: EdgeInsets.only(top: 12.h),
                  child: AppText(
                    text: _error ?? '',
                    key: const ValueKey('review-error'),
                    color: colors.danger,
                    textAlign: TextAlign.center,
                  ),
                ),
              32.verticalSpace,
              AppButton(
                content: ButtonContent(label: AppStrings.submitReview.tr()),
                behavior: TapBehavior(
                  isEnabled: _rating > 0 && !_submitting,
                  isLoading: _submitting,
                  onTap: _submit,
                ),
                buttonConfig: ButtonConfig(
                  width: double.infinity,
                  gradient: _rating > 0 ? colors.primaryGradient : null,
                  backgroundColor: colors.surfaceSubtle,
                  borderRadius: 999,
                  textStyle: TextStyle(
                    color: _rating > 0 ? colors.onAccent : colors.inkMuted,
                    fontWeight: FontWeight.w700,
                    fontSize: 14.sp,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRatingBar() {
    return IgnorePointer(
      ignoring: _submitting,
      child: Center(
        child: InteractiveRatingInput(
          initialRating: _rating,
          starSize: 44.sp,
          spacing: 8.w,
          onRatingChanged: (newRating) {
            setState(() {
              _rating = newRating;
            });
          },
        ),
      ),
    );
  }
}
