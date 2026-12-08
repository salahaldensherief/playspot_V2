import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/features/lounge_details/data/models/room_model.dart';
import '../../lounge_details_cubit.dart';

class RoomControllerSelector extends StatelessWidget {
  final RoomModel room;
  final int count;
  const RoomControllerSelector({
    super.key,
    required this.room,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(
                text: AppStrings.extraControllers.tr(),
                fontSize: 12.sp,
                color: colors.ink,
                fontWeight: FontWeight.bold,
              ),
              AppText(
                text:
                    "+${room.extraControllerPrice.toInt()} ${AppStrings.egp.tr()}/${AppStrings.hourUnit.tr()}",
                fontSize: 10.sp,
                color: colors.warning,
              ),
            ],
          ),
        ),
        SizedBox(width: 8.w),
        Row(
          children: [
            _buildStepButton(
              colors,
              Icons.remove,
              count > 0
                  ? () => context
                        .read<LoungeDetailsCubit>()
                        .updateRoomExtraControllers(room.id, -1)
                  : null,
            ),
            8.horizontalSpace,
            AppText(
              text: count.toString(),
              fontSize: 14.sp,
              fontWeight: FontWeight.bold,
              color: colors.ink,
            ),
            8.horizontalSpace,
            _buildStepButton(
              colors,
              Icons.add,
              count < 4
                  ? () => context
                        .read<LoungeDetailsCubit>()
                        .updateRoomExtraControllers(room.id, 1)
                  : null,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStepButton(
    PlaySpotColors colors,
    IconData icon,
    VoidCallback? onTap,
  ) {
    final enabled = onTap != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        child: Center(
          child: Container(
            padding: EdgeInsets.all(6.w),
            decoration: BoxDecoration(
              border: Border.all(color: colors.border),
              shape: BoxShape.circle,
              color: enabled ? colors.surfaceSubtle : Colors.transparent,
            ),
            child: Icon(
              icon,
              size: 15.sp,
              color: enabled ? colors.ink : colors.inkMuted,
            ),
          ),
        ),
      ),
    );
  }
}
