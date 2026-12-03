import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:playspot/features/booking/presentation/booking_cubit.dart';
import 'package:playspot/features/booking/presentation/booking_state.dart';
import 'package:playspot/features/booking/presentation/widgets/time_slot_grid.dart';
import 'package:playspot/features/home/data/models/lounge_model.dart';
import '../support/mock_booking_cubit.dart';

void main() {
  testWidgets(
    'closing minutes retain valid late slots without overrunning closing',
    (tester) async {
      final now = DateTime.now();
      final date = DateTime(now.year, now.month, now.day + 1);
      final cubit = MockBookingCubit();
      when(() => cubit.state).thenReturn(
        BookingState(status: BookingStatus.success, selectedDate: date),
      );
      when(() => cubit.stream).thenAnswer((_) => const Stream.empty());
      final lounge = LoungeModel(
        id: 'l',
        name: 'Synthetic',
        imageUrl: '',
        rating: 0,
        distance: 0,
        pricePerHour: 90,
        isOpen: true,
        openingTime: '22:45',
        closingTime: '23:59',
      );
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, child) => MaterialApp(
            home: Scaffold(
              body: BlocProvider<BookingCubit>.value(
                value: cubit,
                child: SingleChildScrollView(
                  child: TimeSlotGrid(lounge: lounge),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final time in ['22:45', '23:0', '23:15', '23:30']) {
        expect(
          find.byKey(ValueKey('${date.year}-${date.month}-${date.day}_$time')),
          findsOneWidget,
        );
      }
      expect(
        find.byKey(ValueKey('${date.year}-${date.month}-${date.day}_23:45')),
        findsNothing,
      );
    },
  );
  for (final tomorrow in [false, true]) {
    testWidgets(
      'midnight stays on the selected business date: tomorrow=$tomorrow',
      (tester) async {
        final now = DateTime.now();
        final date = DateTime(
          now.year,
          now.month,
          now.day + (tomorrow ? 1 : 0),
        );
        final cubit = MockBookingCubit();
        when(() => cubit.state).thenReturn(
          BookingState(status: BookingStatus.success, selectedDate: date),
        );
        when(() => cubit.stream).thenAnswer((_) => const Stream.empty());
        final lounge = LoungeModel(
          id: 'l',
          name: 'Synthetic',
          imageUrl: '',
          rating: 0,
          distance: 0,
          pricePerHour: 70,
          isOpen: true,
          openingTime: '00:00',
          closingTime: '23:59',
        );
        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, child) => MaterialApp(
              home: Scaffold(
                body: BlocProvider<BookingCubit>.value(
                  value: cubit,
                  child: SingleChildScrollView(
                    child: TimeSlotGrid(lounge: lounge),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final midnight = find.byKey(
          ValueKey('${date.year}-${date.month}-${date.day}_0:0'),
        );
        expect(
          midnight,
          tomorrow ? findsOneWidget : findsNothing,
          reason:
              'A midnight-opening venue must not shift past midnight to tomorrow',
        );
      },
    );
  }
}
