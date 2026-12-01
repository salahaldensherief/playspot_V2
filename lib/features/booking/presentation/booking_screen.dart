import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/art_core/utils/extensions/spacing_extensions.dart';
import 'package:playspot/art_core/widgets/buttons/back_button_widget.dart';
import 'package:playspot/art_core/widgets/text/app_text.dart';
import 'package:playspot/features/booking/data/models/booking_params.dart';

import '../../../core/utils/booking_error_formatter.dart';
import '../../../art_core/widgets/notifications/game_hud_toast.dart';
import 'booking_cubit.dart';
import 'booking_state.dart';
import 'widgets/booking_bottom_bar.dart';
import 'widgets/booking_activity_selection.dart';
import 'widgets/booking_rooms_chips.dart';
import 'widgets/booking_session_summary.dart';
import 'widgets/duration_selector.dart';
import 'widgets/time_slot_grid.dart';

class BookingScreen extends StatefulWidget {
  final BookingDetailsParams params;

  const BookingScreen({super.key, required this.params});

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  @override
  Widget build(BuildContext context) {
    return BlocListener<BookingCubit, BookingState>(
      listenWhen: (previous, current) =>
          previous.status != current.status &&
          current.status == BookingStatus.error,
      listener: (context, state) {
        if (state.status == BookingStatus.error && state.errorMessage != null) {
          final isEnglish = context.locale.languageCode == 'en';
          final errorMsg = getBookingErrorMessage(
            state.errorMessage!,
            isEnglish,
          );
          GameHudToast.show(context, errorMsg, type: ToastType.error);
        }
      },
      child: Scaffold(
        backgroundColor: PlaySpotColors.of(context).canvas,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: const BackButtonWidget(),
          title: AppText(
            text: widget.params.rooms.length > 1
                ? AppStrings.bookRoomsCount.tr(
                    args: [widget.params.rooms.length.toString()],
                  )
                : "${AppStrings.book.tr()} ${widget.params.room.getDisplayTitle(context.locale.languageCode == 'ar')}",
            fontSize: 18.sp,
            fontWeight: FontWeight.bold,
            color: PlaySpotColors.of(context).ink,
          ),
        ),
        body: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: 16.allPadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BookingRoomsChips(rooms: widget.params.rooms),
                    BookingActivitySelection(
                      rooms: widget.params.rooms,
                      roomPlayModes: widget.params.roomPlayModes,
                    ),
                    AppText(
                      text: AppStrings.selectTime.tr(),
                      fontSize: 18.sp,
                      fontWeight: FontWeight.bold,
                      color: PlaySpotColors.of(context).ink,
                    ),
                    16.verticalSpace,
                    TimeSlotGrid(lounge: widget.params.lounge),
                    24.verticalSpace,
                    AppText(
                      text: AppStrings.duration.tr(),
                      fontSize: 18.sp,
                      fontWeight: FontWeight.bold,
                      color: PlaySpotColors.of(context).ink,
                    ),
                    16.verticalSpace,
                    const DurationSelector(),
                    32.verticalSpace,
                    BookingSessionSummary(params: widget.params),
                    32.verticalSpace,
                  ],
                ),
              ),
            ),
            BookingBottomBar(params: widget.params),
          ],
        ),
      ),
    );
  }
}
