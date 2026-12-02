import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import '../../lounge_details_cubit.dart';
import 'room_constants.dart';

class RoomSelectButton extends StatelessWidget {
  final String roomId;
  final bool selected;
  final Color color;
  const RoomSelectButton({
    super.key,
    required this.roomId,
    required this.selected,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: (selected ? 'room_selected' : 'room_select').tr(),
      child: InkWell(
        onTap: () =>
            context.read<LoungeDetailsCubit>().toggleRoomSelection(roomId),
        borderRadius: BorderRadius.circular(999),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Center(
            child: AnimatedContainer(
              duration: RoomConstants.toggleDuration,
              padding: EdgeInsets.all(8.w),
              decoration: BoxDecoration(
                color: selected ? color : colors.surfaceSubtle,
                shape: BoxShape.circle,
                border: selected ? null : Border.all(color: colors.border),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: color.withValues(alpha: 0.3),
                          blurRadius: 8,
                          spreadRadius: 1,
                        ),
                      ]
                    : null,
              ),
              child: Icon(
                selected ? Icons.check : Icons.add,
                color: selected ? Colors.white : colors.ink,
                size: 16.sp,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
