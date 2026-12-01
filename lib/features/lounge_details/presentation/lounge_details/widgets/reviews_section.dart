import 'package:cached_network_image/cached_network_image.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_behavior.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_content.dart';
import 'package:playspot/art_core/widgets/buttons/res/button_style_config.dart';
import 'package:playspot/art_core/widgets/rating/rating_display_widget.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/features/lounge_details/data/models/review_model.dart';
import '../lounge_details_cubit.dart';
import '../lounge_details_state.dart';

class ReviewsSection extends StatelessWidget {
  final List<ReviewModel>? reviews;
  final bool isLimitApplied;

  const ReviewsSection({super.key, this.reviews, this.isLimitApplied = false});

  @override
  Widget build(BuildContext context) {
    final currentReviews = reviews;
    if (currentReviews != null) {
      return currentReviews.isEmpty
          ? _buildEmptyState()
          : _buildList(context, currentReviews, limit: isLimitApplied);
    }
    return BlocBuilder<LoungeDetailsCubit, LoungeDetailsState>(
      buildWhen: (previous, current) => previous.reviews != current.reviews,
      builder: (context, state) {
        if (state.reviews.isEmpty) return _buildEmptyState();
        return _buildList(context, state.reviews, limit: true);
      },
    );
  }

  Widget _buildEmptyState() {
    return const SliverToBoxAdapter(child: SizedBox.shrink());
  }

  Widget _buildList(
    BuildContext context,
    List<ReviewModel> reviewsList, {
    bool limit = false,
  }) {
    final double avgRating = reviewsList.isNotEmpty
        ? (reviewsList.fold(0.0, (sum, item) => sum + item.rating) /
              reviewsList.length)
        : 0.0;

    final bool shouldLimit = limit && reviewsList.length > 2;
    final int displayCount = shouldLimit ? 4 : (reviewsList.length + 1);

    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: 16.w),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate((context, index) {
          if (index == 0) {
            return _buildRatingSummaryHeader(
              context,
              avgRating,
              reviewsList.length,
            );
          }

          final reviewIndex = index - 1;
          final review = reviewsList[reviewIndex];

          // If we are at index 3 (the 3rd comment) and limiting, apply the gradient shadow fade
          if (shouldLimit && index == 3) {
            return _buildFadedReviewCard(context, review, reviewsList.length);
          }

          return _buildReviewCard(context, review);
        }, childCount: displayCount),
      ),
    );
  }

  Widget _buildReviewCard(BuildContext context, ReviewModel review) {
    final colors = PlaySpotColors.of(context);
    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: colors.border),
        boxShadow: colors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 16.r,
                backgroundColor: colors.accentSoft,
                backgroundImage:
                    review.userAvatar != null &&
                        review.userAvatar!.trim().isNotEmpty
                    ? CachedNetworkImageProvider(
                        review.userAvatar!.trim(),
                        maxHeight: 64,
                        maxWidth: 64,
                      )
                    : null,
                child:
                    review.userAvatar == null ||
                        review.userAvatar!.trim().isEmpty
                    ? Icon(Icons.person, size: 16, color: colors.accent)
                    : null,
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      text: review.userName,
                      fontSize: 13.sp,
                      fontWeight: FontWeight.bold,
                      color: colors.ink,
                    ),
                    SizedBox(height: 2.h),
                    RatingDisplayWidget(
                      rating: review.rating,
                      starSize: 12.sp,
                      spacing: 2.w,
                    ),
                  ],
                ),
              ),
              AppText(
                text: DateFormat('dd/MM/yyyy').format(review.createdAt),
                fontSize: 10.sp,
                color: colors.inkSecondary,
              ),
            ],
          ),
          if (review.comment != null && review.comment!.isNotEmpty) ...[
            SizedBox(height: 8.h),
            AppText(
              text: review.comment!,
              fontSize: 12.sp,
              color: colors.inkSecondary,
              height: 1.4,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFadedReviewCard(
    BuildContext context,
    ReviewModel review,
    int totalCount,
  ) {
    final colors = PlaySpotColors.of(context);
    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      child: Stack(
        children: [
          _buildReviewCard(context, review),
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16.r),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    colors.canvas.withValues(alpha: 0.1),
                    colors.canvas.withValues(alpha: 0.85),
                    colors.canvas,
                  ],
                  stops: const [0.0, 0.5, 1.0],
                ),
              ),
              child: Center(
                child: Padding(
                  padding: EdgeInsets.only(top: 16.h),
                  child: AppButton(
                    content: ButtonContent(
                      label: "${AppStrings.seeReviews.tr()} ($totalCount)",
                    ),
                    buttonConfig: ButtonConfig(
                      backgroundColor: colors.surface,
                      borderColor: colors.accent,
                      borderRadius: 12.r,
                      width: 200.w,
                      height: 42.h,
                      textStyle: TextStyle(
                        color: colors.accent,
                        fontSize: 13.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    behavior: ButtonBehavior.tap(
                      isEnabled: true,
                      onTap: () {
                        final cubit = context.read<LoungeDetailsCubit>();
                        final loungeName = cubit.state.lounge?.name ?? "";
                        context.pushNamed(
                          RouterKeys.allReviews,
                          extra: {
                            'reviews': cubit.state.reviews,
                            'loungeName': loungeName,
                          },
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRatingSummaryHeader(
    BuildContext context,
    double avgRating,
    int totalCount,
  ) {
    final colors = PlaySpotColors.of(context);
    return Container(
      margin: EdgeInsets.only(bottom: 16.h, top: 12.h),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: colors.warning.withValues(alpha: 0.25)),
        boxShadow: colors.cardShadow,
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            decoration: BoxDecoration(
              color: colors.warning.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14.r),
              border: Border.all(
                color: colors.warning.withValues(alpha: 0.3),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppText(
                  text: avgRating.toStringAsFixed(1),
                  fontSize: 22.sp,
                  fontWeight: FontWeight.bold,
                  color: colors.warning,
                ),
                SizedBox(height: 2.h),
                RatingDisplayWidget(
                  rating: avgRating,
                  starSize: 10.sp,
                  spacing: 2.w,
                ),
              ],
            ),
          ),
          SizedBox(width: 16.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  text: AppStrings.reviews.tr(),
                  fontSize: 16.sp,
                  fontWeight: FontWeight.bold,
                  color: colors.ink,
                ),
                SizedBox(height: 4.h),
                AppText(
                  text: AppStrings.basedOnUserReviews.tr(
                    args: [totalCount.toString()],
                  ),
                  fontSize: 12.sp,
                  color: colors.inkSecondary,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
