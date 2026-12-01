import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../art_core/app_strings.dart';
import '../../../../art_core/theme/app_colors.dart';
import '../../../../art_core/theme/play_spot_theme.dart';
import '../../../../art_core/widgets/text/app_text.dart';
import '../active_session_cubit.dart';
import '../active_session_state.dart';
import 'staff_call_bottom_sheet.dart';
import 'menu_bottom_sheet.dart';

class ActiveSessionActionBar extends StatelessWidget {
  const ActiveSessionActionBar({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return BlocBuilder<ActiveSessionCubit, ActiveSessionState>(
      buildWhen: (prev, curr) =>
          prev.staffRequestStatus != curr.staffRequestStatus,
      builder: (context, state) {
        final isStaffLoading = state.staffRequestStatus == ActionStatus.loading;
        final stackActions = MediaQuery.textScalerOf(context).scale(1) > 1.3;
        final compact = MediaQuery.sizeOf(context).width < 390 && !stackActions;

        return Flex(
          direction: stackActions ? Axis.vertical : Axis.horizontal,
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: stackActions
              ? CrossAxisAlignment.stretch
              : CrossAxisAlignment.center,
          children: [
            // Call Staff Action Card
            Flexible(
              flex: 1,
              fit: FlexFit.loose,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(16.r),
                  onTap: isStaffLoading
                      ? null
                      : () => _showStaffCallBottomSheet(context),
                  child: Container(
                    constraints: BoxConstraints(
                      minHeight: compact ? 64.h : 56.h,
                    ),
                    padding: EdgeInsetsDirectional.symmetric(
                      horizontal: compact ? 6.w : 10.w,
                      vertical: 8.h,
                    ),
                    decoration: BoxDecoration(
                      color: colors.isDark ? null : colors.surface,
                      gradient: colors.isDark
                          ? const LinearGradient(
                              colors: [Color(0xFF261D12), Color(0xFF18130D)],
                              begin: AlignmentDirectional.topStart,
                              end: AlignmentDirectional.bottomEnd,
                            )
                          : null,
                      borderRadius: BorderRadius.circular(16.r),
                      border: Border.all(
                        color: colors.warning.withValues(
                          alpha: colors.isDark ? 0.45 : 0.35,
                        ),
                        width: 1.2,
                      ),
                      boxShadow: colors.isDark
                          ? [
                              BoxShadow(
                                color: AppColors.warning.withValues(
                                  alpha: 0.08,
                                ),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ]
                          : colors.cardShadow,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: compact ? 28.w : 36.w,
                          height: compact ? 28.w : 36.w,
                          decoration: BoxDecoration(
                            color: colors.warningSoft,
                            borderRadius: BorderRadius.circular(10.r),
                            border: Border.all(
                              color: colors.warning.withValues(alpha: 0.35),
                              width: 1,
                            ),
                          ),
                          child: Center(
                            child: isStaffLoading
                                ? SizedBox(
                                    width: 16.w,
                                    height: 16.w,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: colors.warning,
                                    ),
                                  )
                                : Icon(
                                    Icons.support_agent_rounded,
                                    color: colors.warning,
                                    size: compact ? 16.sp : 20.sp,
                                  ),
                          ),
                        ),
                        SizedBox(width: compact ? 4.w : 8.w),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AppText(
                                text: AppStrings.callStaff.tr(),
                                fontSize: compact ? 11.sp : 13.sp,
                                fontWeight: FontWeight.bold,
                                color: colors.warning,
                                maxLines: compact || stackActions ? 2 : 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              SizedBox(height: 2.h),
                              Row(
                                children: [
                                  Container(
                                    width: 5.w,
                                    height: 5.w,
                                    decoration: BoxDecoration(
                                      color: colors.warning,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  SizedBox(width: 4.w),
                                  Expanded(
                                    child: AppText(
                                      text: AppStrings.helpSupport.tr(),
                                      fontSize: 10.sp,
                                      color: colors.isDark
                                          ? AppColors.warning.withValues(
                                              alpha: 0.8,
                                            )
                                          : colors.inkSecondary,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            SizedBox(
              width: stackActions ? 0 : 10.w,
              height: stackActions ? 10.h : 0,
            ),

            // Order Extras / Canteen Launcher Card
            Flexible(
              flex: 1,
              fit: FlexFit.loose,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(16.r),
                  onTap: () => _showMenuBottomSheet(context),
                  child: Container(
                    constraints: BoxConstraints(
                      minHeight: compact ? 64.h : 56.h,
                    ),
                    padding: EdgeInsetsDirectional.symmetric(
                      horizontal: compact ? 6.w : 10.w,
                      vertical: 8.h,
                    ),
                    decoration: BoxDecoration(
                      color: colors.isDark ? null : colors.surface,
                      gradient: colors.isDark
                          ? const LinearGradient(
                              colors: [Color(0xFF2D114B), Color(0xFF121B35)],
                              begin: AlignmentDirectional.topStart,
                              end: AlignmentDirectional.bottomEnd,
                            )
                          : null,
                      borderRadius: BorderRadius.circular(16.r),
                      border: Border.all(
                        color: colors.secondaryAccent.withValues(
                          alpha: colors.isDark ? 0.7 : 0.35,
                        ),
                        width: 1.2,
                      ),
                      boxShadow: colors.isDark
                          ? [
                              BoxShadow(
                                color: AppColors.neonPurple.withValues(
                                  alpha: 0.22,
                                ),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ]
                          : colors.cardShadow,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: compact ? 28.w : 36.w,
                          height: compact ? 28.w : 36.w,
                          decoration: BoxDecoration(
                            gradient: colors.primaryGradient,
                            borderRadius: BorderRadius.circular(10.r),
                            boxShadow: [
                              BoxShadow(
                                color: colors.accent.withValues(alpha: 0.28),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Center(
                            child: Icon(
                              Icons.fastfood_rounded,
                              color: Colors.white,
                              size: compact ? 16.sp : 19.sp,
                            ),
                          ),
                        ),
                        SizedBox(width: compact ? 4.w : 8.w),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AppText(
                                text: AppStrings.orderExtras.tr(),
                                fontSize: compact ? 11.sp : 13.sp,
                                fontWeight: FontWeight.bold,
                                color: colors.ink,
                                maxLines: compact || stackActions ? 2 : 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              SizedBox(height: 2.h),
                              Row(
                                children: [
                                  Icon(
                                    Icons.local_fire_department_rounded,
                                    size: 11.sp,
                                    color: colors.accent,
                                  ),
                                  SizedBox(width: 3.w),
                                  Expanded(
                                    child: AppText(
                                      text: AppStrings.canteenMenu.tr(),
                                      fontSize: 10.sp,
                                      fontWeight: FontWeight.w600,
                                      color: colors.accent,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (!compact)
                          Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 11.sp,
                            color: colors.accent.withValues(alpha: 0.8),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showStaffCallBottomSheet(BuildContext context) {
    final cubit = context.read<ActiveSessionCubit>();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StaffCallBottomSheet(
        onSubmit: (type, notes) => cubit.requestStaffAssistance(type, notes),
      ),
    );
  }

  void _showMenuBottomSheet(BuildContext context) {
    final cubit = context.read<ActiveSessionCubit>();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => MenuBottomSheet(cubit: cubit),
    );
  }
}
