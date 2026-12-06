import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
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

class _BookingScreenState extends State<BookingScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<BookingCubit>().refreshAvailability();
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<BookingCubit, BookingState>(
      listenWhen: (previous, current) =>
          previous.status != current.status &&
          current.status == BookingStatus.error,
      listener: (context, state) {
        final rawError = state.errorMessage;
        if (state.status == BookingStatus.error && rawError != null) {
          final isEnglish = context.locale.languageCode == 'en';
          final errorMsg = getBookingErrorMessage(rawError, isEnglish);
          GameHudToast.show(context, errorMsg, type: ToastType.error);
        }
      },
      child: Scaffold(
        backgroundColor: PlaySpotColors.of(context).canvas,
        appBar: AppBar(
          backgroundColor: PlaySpotColors.of(context).canvas,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          leading: const BackButtonWidget(),
          title: AppText(
            text: widget.params.rooms.length > 1
                ? AppStrings.bookRoomsCount.tr(
                    args: [widget.params.rooms.length.toString()],
                  )
                : "${AppStrings.book.tr()} ${widget.params.room.getDisplayTitle(context.locale.languageCode == 'ar')}",
            fontSize: 17.5.sp,
            fontWeight: FontWeight.w800,
            color: PlaySpotColors.of(context).ink,
          ),
        ),
        body: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 20.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BookingRoomsChips(rooms: widget.params.rooms),
                    BookingActivitySelection(
                      rooms: widget.params.rooms,
                      roomPlayModes: widget.params.roomPlayModes,
                    ),
                    AppText(
                      text: AppStrings.duration.tr(),
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w800,
                      color: PlaySpotColors.of(context).ink,
                    ),
                    10.verticalSpace,
                    const DurationSelector(),
                    18.verticalSpace,
                    AppText(
                      text: AppStrings.selectTime.tr(),
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w800,
                      color: PlaySpotColors.of(context).ink,
                    ),
                    10.verticalSpace,
                    TimeSlotGrid(lounge: widget.params.lounge),
                    18.verticalSpace,
                    BookingSessionSummary(params: widget.params),
                    24.verticalSpace,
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
