import 'dart:async';
import 'dart:convert';
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mocktail/mocktail.dart';
import 'package:playspot/core/error/failures.dart';
import 'package:playspot/core/services/supabase_storage_service.dart';
import 'package:playspot/features/booking/data/datasources/remote/booking_remote_data_source.dart';
import 'package:playspot/features/booking/domain/repositories/booking_repository.dart';
import 'package:playspot/features/my_bookings/presentation/booking_receipt_upload_cubit.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MockStorage extends Mock implements StorageService {}

class MockBookings extends Mock implements BookingRepository {}

void main() {
  setUpAll(() => registerFallbackValue(XFile('synthetic.png')));
  late MockStorage storage;
  late MockBookings bookings;
  late BookingReceiptUploadCubit cubit;
  String? actor;
  setUp(() {
    actor = 'user';
    storage = MockStorage();
    bookings = MockBookings();
    cubit = BookingReceiptUploadCubit(
      storage: storage,
      bookings: bookings,
      bookingId: 'existing',
      currentUserId: () => actor,
    );
    when(
      () => storage.uploadPaymentProof(
        userId: 'user',
        bookingId: 'existing',
        file: any(named: 'file'),
      ),
    ).thenAnswer((_) async => 'user/existing/receipt.png');
    when(
      () => bookings.attachBookingReceipt(
        bookingId: 'existing',
        receiptPath: 'user/existing/receipt.png',
      ),
    ).thenAnswer((_) async => const Right(null));
  });
  tearDown(() => cubit.close());
  test(
    'failed storage can retry existing booking without any checkout',
    () async {
      var attempts = 0;
      when(
        () => storage.uploadPaymentProof(
          userId: 'user',
          bookingId: 'existing',
          file: any(named: 'file'),
        ),
      ).thenAnswer(
        (_) async => ++attempts == 1 ? null : 'user/existing/receipt.png',
      );
      await cubit.upload(XFile('synthetic.png'));
      expect(cubit.state.status, ReceiptUploadStatus.failed);
      verifyZeroInteractions(bookings);
      await cubit.upload(XFile('synthetic.png'));
      expect(cubit.state.status, ReceiptUploadStatus.attached);
      verify(
        () => bookings.attachBookingReceipt(
          bookingId: 'existing',
          receiptPath: 'user/existing/receipt.png',
        ),
      ).called(1);
      verifyNoMoreInteractions(bookings);
    },
  );
  test(
    'lost attachment ACK retry repeats association, never booking/payment',
    () async {
      var attempts = 0;
      when(
        () => bookings.attachBookingReceipt(
          bookingId: 'existing',
          receiptPath: 'user/existing/receipt.png',
        ),
      ).thenAnswer(
        (_) async => ++attempts == 1
            ? const Left(NetworkFailure('Lost ACK'))
            : const Right(null),
      );
      await cubit.upload(XFile('synthetic.png'));
      expect(cubit.state.status, ReceiptUploadStatus.failed);
      await cubit.upload(XFile('synthetic.png'));
      expect(cubit.state.status, ReceiptUploadStatus.attached);
      verify(
        () => bookings.attachBookingReceipt(
          bookingId: 'existing',
          receiptPath: 'user/existing/receipt.png',
        ),
      ).called(2);
      verifyNoMoreInteractions(bookings);
    },
  );
  test(
    'duplicate taps and account change cannot attach to previous account',
    () async {
      final pending = Completer<String?>();
      when(
        () => storage.uploadPaymentProof(
          userId: 'user',
          bookingId: 'existing',
          file: any(named: 'file'),
        ),
      ).thenAnswer((_) => pending.future);
      final first = cubit.upload(XFile('synthetic.png'));
      await cubit.upload(XFile('synthetic.png'));
      actor = 'other';
      pending.complete('user/existing/receipt.png');
      await first;
      expect(cubit.state.status, ReceiptUploadStatus.failed);
      verifyZeroInteractions(bookings);
      verify(
        () => storage.uploadPaymentProof(
          userId: 'user',
          bookingId: 'existing',
          file: any(named: 'file'),
        ),
      ).called(1);
    },
  );
  test('permission denial is not attachment success', () async {
    when(
      () => bookings.attachBookingReceipt(
        bookingId: 'existing',
        receiptPath: 'user/existing/receipt.png',
      ),
    ).thenAnswer((_) async => const Left(AuthFailure('Denied')));
    await cubit.upload(XFile('synthetic.png'));
    expect(cubit.state.status, ReceiptUploadStatus.failed);
  });
  test('canonical attachment response must match booking AND path', () async {
    for (final response in [
      {
        'success': true,
        'booking_id': 'existing',
        'receipt_url': 'user/existing/receipt.png',
      },
      {
        'success': false,
        'booking_id': 'existing',
        'receipt_url': 'user/existing/receipt.png',
      },
      {
        'success': true,
        'booking_id': 'wrong',
        'receipt_url': 'user/existing/receipt.png',
      },
      {'success': true, 'booking_id': 'existing', 'receipt_url': 'wrong'},
    ]) {
      final client = SupabaseClient(
        'http://127.0.0.1:56821',
        'synthetic-public-key',
        httpClient: MockClient((request) async {
          expect(request.url.path, '/rest/v1/rpc/attach_my_booking_receipt');
          expect(jsonDecode(request.body), {
            'p_booking_id': 'existing',
            'p_receipt_url': 'user/existing/receipt.png',
          });
          return http.Response(
            jsonEncode(response),
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }),
      );
      addTearDown(client.dispose);
      final future = BookingRemoteDataSourceImpl(client).attachBookingReceipt(
        bookingId: 'existing',
        receiptPath: 'user/existing/receipt.png',
      );
      if (response['success'] == true &&
          response['booking_id'] == 'existing' &&
          response['receipt_url'] == 'user/existing/receipt.png') {
        await future;
      } else {
        await expectLater(future, throwsFormatException);
      }
    }
  });
}
