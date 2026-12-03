import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/art_core/widgets/text/price_widget.dart';
import 'package:playspot/features/lounge_details/data/models/room_model.dart';
import '../../lounge_details_cubit.dart';
import '../../lounge_details_state.dart';
import '../../room_rate_presentation.dart';
import 'room_archetype.dart';
import 'room_select_button.dart';
import 'room_theme_extension.dart';

class RoomActionArea extends StatelessWidget {
  final RoomModel room;
  final bool isAvailable;
  final bool isSelected;
  final Color themeColor;

  const RoomActionArea({
    super.key,
    required this.room,
    required this.isAvailable,
    required this.isSelected,
    required this.themeColor,
  });

  @override
  Widget build(BuildContext context) {
    if (!isAvailable) return const SizedBox.shrink();
    final colors = PlaySpotColors.of(context);
    final isDistinctTable =
        room.archetype == RoomArchetype.billiards ||
        room.archetype == RoomArchetype.pingPong ||
        room.archetype == RoomArchetype.vip;
    return BlocBuilder<LoungeDetailsCubit, LoungeDetailsState>(
      buildWhen: (prev, curr) =>
          prev.roomPlayModes[room.id] != curr.roomPlayModes[room.id] ||
          prev.roomExtraControllers[room.id] !=
              curr.roomExtraControllers[room.id] ||
          prev.selectedCategory != curr.selectedCategory ||
          prev.discoverySelectionCleared != curr.discoverySelectionCleared ||
          prev.lounge != curr.lounge,
      builder: (context, state) {
        final rate = RoomRatePresentation.fromState(room, state);
        final priceColor = rate.hasOffer
            ? colors.success
            : (isSelected || isDistinctTable ? themeColor : colors.ink);

        return Container(
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
          decoration: BoxDecoration(
            border: BorderDirectional(
              start: BorderSide(color: colors.border),
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (rate.isStartingPrice)
                AppText(
                  text: AppStrings.from.tr(),
                  fontSize: 10.sp,
                  color: colors.inkSecondary,
                ),
              if (rate.hasOffer) ...[
                AppText(
                  text: '${rate.original.toInt()} ${AppStrings.egp.tr()}',
                  style: TextStyle(
                    color: colors.inkMuted,
                    fontSize: 10.sp,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.lineThrough,
                  ),
                ),
                2.verticalSpace,
              ],
              PriceWidget(
                price: rate.effective,
                fontSize: 16.sp,
                color: priceColor,
              ),
              AppText(
                text: AppStrings.perHour.tr(),
                fontSize: 10.sp,
                color: colors.inkSecondary,
                fontWeight: FontWeight.w600,
              ),
              SizedBox(height: 8.h),
              RoomSelectButton(
                roomId: room.id,
                selected: isSelected,
                color: themeColor,
              ),
            ],
          ),
        );
      },
    );
  }
}
