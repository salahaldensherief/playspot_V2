// Real local Auth/API through Mobile data sources; not interactive UI E2E.
import 'dart:convert';
import 'dart:io';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:playspot/core/error/failures.dart';
import 'package:playspot/core/services/supabase_storage_service.dart';
import 'package:playspot/features/booking/data/datasources/remote/booking_remote_data_source.dart';
import 'package:playspot/features/booking/data/repositories/booking_repository_impl.dart';
import 'package:playspot/features/home/data/datasources/remote/home_remote_data_source_impl.dart';
import 'package:playspot/features/home/data/models/home_params.dart';
import 'package:playspot/features/lounge_details/data/datasources/remote/lounge_details_remote_data_source.dart';
import 'package:playspot/features/my_bookings/data/models/booking_model.dart';
import 'package:playspot/features/my_bookings/data/datasources/remote/my_bookings_remote_data_source.dart';

class _LocalTransport extends http.BaseClient {
  final inner = http.Client();
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    if (request.url.origin != 'http://127.0.0.1:56821') {
      throw StateError('Nonlocal request blocked');
    }
    request.followRedirects = false;
    return inner.send(request);
  }

  @override
  void close() {
    inner.close();
    super.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final directory = Platform.environment['PLAYSPOT_LOCAL_TEST_DIR'];
  test(
    'Mobile real activity booking and immutable agreed rate',
    () async {
      HttpOverrides.global = null;
      Future<dynamic> load(String name) async =>
          jsonDecode(await File('$directory/$name').readAsString());
      final input = await load('activity-client-input.json') as Map;
      final accounts = await load('accounts.json') as List;
      final config =
          jsonDecode(await File('.env.dev-local.json').readAsString()) as Map;
      expect(config['SUPABASE_URL'], 'http://127.0.0.1:56821');
      final transport = _LocalTransport();
      final client = SupabaseClient(
        config['SUPABASE_URL'],
        config['SUPABASE_ANON_KEY'],
        httpClient: transport,
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
      addTearDown(() async {
        await client.dispose();
        transport.close();
      });
      final account =
          accounts.singleWhere((a) => a['persona'] == 'customer') as Map;
      expect((account['email'] as String).endsWith('@example.invalid'), isTrue);
      try {
        await client.auth.signInWithPassword(
          email: account['email'],
          password: account['password'],
        );
      } catch (e) {
        fail(
          'Local synthetic Auth failed (${e.runtimeType}); credentials suppressed',
        );
      }
      expect(client.auth.currentUser?.id, input['customer']);
      final source = BookingRemoteDataSourceImpl(client);
      final repo = BookingRepositoryImpl(source);
      final phase = Platform.environment['PLAYSPOT_ACTIVITY_STAGE'] ?? 'book';
      expect(['book', 'verify-rate-change', 'read-history'], contains(phase));
      final expectedRate = phase == 'book' ? 60 : 80;
      final rooms = await LoungeDetailsRemoteDataSourceImpl(
        client,
      ).getRoomsByLoungeId(input['lounge'], categoryId: input['cards']);
      final room = rooms.singleWhere((r) => r.id == input['room']);
      expect(
        room.activityOptions
            .singleWhere((a) => a.id == input['cards'])
            .singleRate,
        expectedRate,
      );
      final lounges = await HomeRemoteDataSourceImpl(
        client,
      ).getLounges(GetLoungesParams(categoryIds: [input['cards']]));
      expect(
        lounges.singleWhere((l) => l.id == input['lounge']).pricePerHour,
        expectedRate,
      );
      final stateFile = File('$directory/activity-client-state.json');
      final Map<String, dynamic> state = await stateFile.exists()
          ? Map<String, dynamic>.from(
              jsonDecode(await stateFile.readAsString()) as Map,
            )
          : {};
      Future<void> save() => stateFile.writeAsString(jsonEncode(state));
      List<Map<String, dynamic>> requests([String? quoteId]) => [
        {
          'room_id': input['room'],
          'activity_id': input['cards'],
          'play_mode': 'single',
          'extra_controllers': 0,
          'activity_quote_id': ?quoteId,
        },
      ];
      Future<Map<String, dynamic>> quote(String hold) =>
          source.quoteBookingCheckout(
            holdToken: hold,
            roomRequests: requests(),
            extraItems: const [],
          );
      Future<Map<String, dynamic>> hold(int offset) async {
        final date = DateTime.now().add(Duration(days: offset));
        return source.acquireBookingHold(
          roomIds: [input['room']],
          startTime: DateTime(date.year, date.month, date.day, 12),
          endTime: DateTime(date.year, date.month, date.day, 13),
        );
      }

      Future<Map<String, dynamic>> confirm(String token, String quoteId) async {
        final result = await repo.createBookingCheckout(
          holdToken: token,
          roomRequests: requests(quoteId),
          extraItems: const [],
          paymentMethod: 'manual_transfer',
          senderWalletPhone: '01000000000',
        );
        return result.getOrElse(
          () => throw StateError('Canonical confirmation failed'),
        );
      }

      if (phase == 'book') {
        if (state['hold'] == null) {
          final h = await hold(4);
          expect(h['success'], isTrue);
          state['hold'] = h['hold_token'];
          await save();
        }
        if (state['quote'] == null) {
          final q = await quote(state['hold']);
          expect(q['final_total'], 60);
          expect(q['reservation_deposit']['amount'], 12);
          state['quote'] = q['activity_quote_id'];
          await save();
        }
        final receipt = await confirm(state['hold'], state['quote']);
        state['booking'] = receipt['primary_booking_id'];
        await save();
        final retry = await confirm(state['hold'], state['quote']);
        expect(retry['primary_booking_id'], state['booking']);
        expect(retry['replayed'], isTrue);
        final image = File('$directory/activity-synthetic.png');
        await image.writeAsBytes(
          base64Decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=',
          ),
        );
        final proof = await SupabaseStorageServiceImpl(client)
            .uploadPaymentProof(
              userId: input['customer'],
              bookingId: state['booking'],
              file: XFile(image.path),
            );
        expect(proof, isNotNull);
        await source.attachBookingReceipt(
          bookingId: state['booking'],
          receiptPath: proof!,
        );
        final h = await hold(5);
        expect(h['success'], isTrue);
        state['staleHold'] = h['hold_token'];
        final q = await quote(state['staleHold']);
        expect(q['final_total'], 60);
        state['staleQuote'] = q['activity_quote_id'];
        await save();
      } else if (phase == 'verify-rate-change') {
        expect(state['booking'], isNotNull);
        final stale = await repo.createBookingCheckout(
          holdToken: state['staleHold'],
          roomRequests: requests(state['staleQuote']),
          extraItems: const [],
          paymentMethod: 'manual_transfer',
          senderWalletPhone: '01000000000',
        );
        expect(stale.fold((f) => f, (_) => null), isA<PriceChangedFailure>());
        final fresh = await quote(state['staleHold']);
        expect(fresh['final_total'], 80);
        expect(fresh['reservation_deposit']['amount'], 16);
        await source.releaseBookingHold(state['staleHold']);
      }
      final row = await client
          .from('bookings')
          .select()
          .eq('id', state['booking'])
          .single();
      final booking = BookingModel.fromJson(row);
      expect(booking.totalPrice, 60);
      expect(booking.selectedActivityId, input['cards']);
      expect(booking.selectedActivityName, isNotEmpty);
      expect(booking.agreedActivityHourlyRate, 60);
      final history = await MyBookingsRemoteDataSourceImpl(
        client,
      ).getMyBookings();
      final saved = history.singleWhere((b) => b.id == state['booking']);
      expect(saved.selectedActivityId, input['cards']);
      expect(saved.agreedActivityHourlyRate, 60);
      expect(saved.totalPrice, 60);
      final report = Platform.environment['PLAYSPOT_LOCAL_TEST_REPORT'];
      if (report != null) {
        await File(report).writeAsString(
          jsonEncode({
            'environment': config['SUPABASE_URL'],
            'phase': phase,
            'booking': state['booking'],
            'originalAgreedRate': 60,
            'currentCatalogueRate': expectedRate,
            'evidence':
                'Actual Mobile Auth, discovery/room data sources, booking repository, canonical booking and customer RLS read; not interactive UI E2E',
          }),
        );
      }
    },
    skip: directory == null
        ? 'Explicit isolated local directory required'
        : false,
  );
}
