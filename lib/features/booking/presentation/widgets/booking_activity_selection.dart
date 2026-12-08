import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/features/lounge_details/data/models/room_model.dart';
import '../booking_cubit.dart';
import '../booking_state.dart';

class BookingActivitySelection extends StatelessWidget {
  final List<RoomModel> rooms;
  final Map<String, String> roomPlayModes;
  const BookingActivitySelection({
    super.key,
    required this.rooms,
    this.roomPlayModes = const {},
  });
  @override
  Widget build(BuildContext context) {
    final colors = PlaySpotColors.of(context);
    return BlocBuilder<BookingCubit, BookingState>(
      buildWhen: (a, b) =>
          a.roomActivityIds != b.roomActivityIds ||
          a.status != b.status ||
          a.playMode != b.playMode,
      builder: (context, state) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final room in rooms.where((r) => r.activityOptions.isNotEmpty))
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppText(
                    text:
                        '${AppStrings.roomActivity.tr()} · ${room.getName(context.locale.languageCode == "ar")}',
                    fontWeight: FontWeight.w600,
                    color: colors.ink,
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: state.roomActivityIds[room.id] ?? '',
                    isExpanded: true,
                    itemHeight: null,
                    menuMaxHeight: 360,
                    dropdownColor: colors.surface,
                    style: TextStyle(color: colors.ink, fontSize: 13.5),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: colors.surfaceSubtle,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: colors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: colors.accent,
                          width: 1.4,
                        ),
                      ),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: '',
                        child: AppText(
                          text: AppStrings.normalRoomBooking.tr(),
                          color: colors.ink,
                        ),
                      ),
                      for (final a in room.activityOptions)
                        DropdownMenuItem(
                          value: a.id,
                          child: AppText(
                            text:
                                '${a.displayName} · ${_rate(room, a.singleRate, a.multiRate, state).toStringAsFixed(2)} ${AppStrings.egp.tr()}/${AppStrings.hourUnit.tr()}',
                            maxLines: 2,
                            color: colors.ink,
                          ),
                        ),
                    ],
                    onChanged: state.status == BookingStatus.loading
                        ? null
                        : (id) =>
                              context.read<BookingCubit>().selectRoomActivity(
                                room.id,
                                id == '' ? null : id,
                              ),
                  ),
                  const SizedBox(height: 6),
                  AppText(
                    text: AppStrings.activityBaseRateNote.tr(),
                    fontSize: 12,
                    color: colors.inkSecondary,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  double _rate(
    RoomModel room,
    double? single,
    double? multi,
    BookingState state,
  ) {
    final mode = rooms.length == 1
        ? state.playMode.name
        : roomPlayModes[room.id] ??
              (room.isOpenArea ? state.playMode.name : 'single');
    return (mode == 'multi' ? multi ?? single : single) ?? room.hourlyRate;
  }
}
