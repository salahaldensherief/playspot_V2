import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/back_button_widget.dart';
import 'package:playspot/art_core/widgets/layout/app_state_view.dart';
import 'package:playspot/art_core/widgets/layout/safe_bottom_spacer.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/features/lounge_details/data/models/review_model.dart';
import 'package:playspot/features/lounge_details/presentation/lounge_details/widgets/reviews_section.dart';

class AllReviewsScreen extends StatelessWidget {
  final List<ReviewModel> reviews;
  final String loungeName;

  const AllReviewsScreen({
    super.key,
    required this.reviews,
    required this.loungeName,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Scaffold(
      backgroundColor: colors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            _buildAppBar(context, colors),
            Expanded(
              child: reviews.isEmpty
                  ? AppStateView.empty(title: AppStrings.noReviewsYet)
                  : CustomScrollView(
                      slivers: [
                        ReviewsSection(reviews: reviews),
                        const SliverSafeBottomSpacer(),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context, PlaySpotColors colors) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
      child: Row(
        children: [
          const BackButtonWidget(),
          SizedBox(width: 14.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  text: AppStrings.reviews.tr(),
                  fontSize: 19.sp,
                  fontWeight: FontWeight.w800,
                  color: colors.ink,
                ),
                AppText(
                  text: loungeName,
                  fontSize: 12.sp,
                  color: colors.accent,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
