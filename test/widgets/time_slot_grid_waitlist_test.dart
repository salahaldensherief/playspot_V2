import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/widgets/buttons/app_button.dart';
import 'package:playspot/features/booking/presentation/booking_cubit.dart';
import 'package:playspot/features/booking/presentation/booking_state.dart';
import 'package:playspot/features/booking/presentation/widgets/time_slot_grid.dart';
import 'package:playspot/features/home/data/models/lounge_model.dart';
import '../support/mock_booking_cubit.dart';

void main() {
  setUpAll(() {
    registerFallbackValue(const TimeOfDay(hour: 18, minute: 0));
  });

  Widget buildHarness({
    required BookingCubit cubit,
    required LoungeModel lounge,
  }) {
    return ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, _) => MaterialApp(
        home: Scaffold(
          body: BlocProvider<BookingCubit>.value(
            value: cubit,
            child: SingleChildScrollView(child: TimeSlotGrid(lounge: lounge)),
          ),
        ),
      ),
    );
  }

  testWidgets('confirming waitlist dialog invokes cubit.joinWaitlist', (
    tester,
  ) async {
    final now = DateTime.now();
    final date = DateTime(now.year, now.month, now.day + 1);
    const bookedSlot = TimeOfDay(hour: 18, minute: 0);

    final cubit = MockBookingCubit();
    when(() => cubit.state).thenReturn(
      BookingState(
        status: BookingStatus.success,
        selectedDate: date,
        bookedTimeSlots: const [bookedSlot],
      ),
    );
    when(() => cubit.stream).thenAnswer((_) => const Stream.empty());
    when(
      () => cubit.activeWaitlistRequest(any()),
    ).thenAnswer((_) async => (true, null));
    when(
      () => cubit.joinWaitlist(any()),
    ).thenAnswer((_) async => 'waitlistJoined');

    final lounge = LoungeModel(
      id: 'l-1',
      name: 'Synthetic',
      imageUrl: '',
      rating: 0,
      distance: 0,
      pricePerHour: 90,
      isOpen: true,
      openingTime: '18:00',
      closingTime: '20:00',
    );

    await tester.pumpWidget(buildHarness(cubit: cubit, lounge: lounge));
    await tester.pumpAndSettle();

    final slotFinder = find.byKey(
      ValueKey('${date.year}-${date.month}-${date.day}_18:0'),
    );
    expect(slotFinder, findsOneWidget);

    await tester.tap(slotFinder);
    await tester.pumpAndSettle();

    final confirmButton = find.descendant(
      of: find.byType(Dialog),
      matching: find.widgetWithText(AppButton, AppStrings.waitlistNotify),
    );
    expect(confirmButton, findsOneWidget);

    await tester.tap(confirmButton);
    await tester.pumpAndSettle();

    verify(() => cubit.joinWaitlist(bookedSlot)).called(1);
  });

  testWidgets('confirming waitlist dialog invokes cubit.cancelWaitlist', (
    tester,
  ) async {
    final now = DateTime.now();
    final date = DateTime(now.year, now.month, now.day + 1);
    const bookedSlot = TimeOfDay(hour: 18, minute: 0);

    final cubit = MockBookingCubit();
    when(() => cubit.state).thenReturn(
      BookingState(
        status: BookingStatus.success,
        selectedDate: date,
        bookedTimeSlots: const [bookedSlot],
      ),
    );
    when(() => cubit.stream).thenAnswer((_) => const Stream.empty());
    when(
      () => cubit.activeWaitlistRequest(any()),
    ).thenAnswer((_) async => (true, 'wl-42'));
    when(
      () => cubit.cancelWaitlist('wl-42'),
    ).thenAnswer((_) async => 'waitlistCancelled');

    final lounge = LoungeModel(
      id: 'l-1',
      name: 'Synthetic',
      imageUrl: '',
      rating: 0,
      distance: 0,
      pricePerHour: 90,
      isOpen: true,
      openingTime: '18:00',
      closingTime: '20:00',
    );

    await tester.pumpWidget(buildHarness(cubit: cubit, lounge: lounge));
    await tester.pumpAndSettle();

    final slotFinder = find.byKey(
      ValueKey('${date.year}-${date.month}-${date.day}_18:0'),
    );
    await tester.tap(slotFinder);
    await tester.pumpAndSettle();

    final confirmButton = find.descendant(
      of: find.byType(Dialog),
      matching: find.widgetWithText(AppButton, AppStrings.waitlistCancel),
    );
    expect(confirmButton, findsOneWidget);

    await tester.tap(confirmButton);
    await tester.pumpAndSettle();

    verify(() => cubit.cancelWaitlist('wl-42')).called(1);
  });
}
