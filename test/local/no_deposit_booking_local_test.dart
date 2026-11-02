// Actual Mobile Auth/API/repository; NOT interactive UI acceptance.
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:playspot/features/booking/data/datasources/remote/booking_remote_data_source.dart';
import 'package:playspot/features/booking/data/repositories/booking_repository_impl.dart';
import 'package:playspot/features/my_bookings/data/datasources/remote/my_bookings_remote_data_source.dart';
import 'package:playspot/features/home/data/datasources/remote/home_remote_data_source_impl.dart';
import 'package:playspot/features/home/data/models/home_params.dart';
import 'package:playspot/features/lounge_details/data/datasources/remote/lounge_details_remote_data_source.dart';
import 'package:playspot/features/lounge_details/presentation/lounge_details/lounge_details_state.dart';
import 'package:playspot/features/lounge_details/presentation/lounge_details/lounge_booking_selection.dart';
import 'package:playspot/features/lounge_details/presentation/lounge_details/room_rate_presentation.dart';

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
    'Mobile no-deposit activity confirmation/history via real local Auth',
    () async {
      HttpOverrides.global = null;
      Future<dynamic> load(String n) async =>
          jsonDecode(await File('$directory/$n').readAsString());
      final input = await load('no-deposit-client-input.json') as Map;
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
      await client.auth.signInWithPassword(
        email: account['email'],
        password: account['password'],
      );
      expect(client.auth.currentUser?.id, input['customer']);
      final source = BookingRemoteDataSourceImpl(client),
          repo = BookingRepositoryImpl(BookingRemoteDataSourceImpl(client));
      final stateFile = File('$directory/no-deposit-client-state.json');
      final state = await stateFile.exists()
          ? jsonDecode(await stateFile.readAsString()) as Map
          : <String, dynamic>{};
      final phase = Platform.environment['PLAYSPOT_ACTIVITY_STAGE'] ?? 'book';
      if (phase == 'discovery') {
        final anonymous = SupabaseClient(
          config['SUPABASE_URL'],
          config['SUPABASE_ANON_KEY'],
          httpClient: transport,
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        );
        addTearDown(anonymous.dispose);
        final guestResults = await HomeRemoteDataSourceImpl(
          anonymous,
        ).getLounges(GetLoungesParams(categoryIds: [input['cards']]));
        expect(
          guestResults
              .singleWhere((l) => l.id == input['lounge'])
              .discoveryActivityIds,
          [input['cards']],
        );
        final home = HomeRemoteDataSourceImpl(client);
        final lounge = (await home.getLounges(
          GetLoungesParams(categoryIds: [input['cards']]),
        )).singleWhere((l) => l.id == input['lounge']);
        final details = LoungeDetailsRemoteDataSourceImpl(client);
        final rooms = await details.getRoomsByLoungeId(
          lounge.id,
          categoryId: input['cards'],
        );
        final room = rooms.singleWhere((r) => r.id == input['room']);
        final selected = LoungeDetailsState(
          status: LoungeDetailsStatus.success,
          lounge: lounge,
          rooms: rooms,
          selectedRoomIds: {room.id},
          selectedDate: DateTime.now().add(const Duration(days: 12)),
          operatingStatus: await details.getLoungeOperatingStatus(lounge.id),
        );
        final params = LoungeBookingSelection(selected, lounge).params!;
        expect(params.roomActivityIds[room.id], input['cards']);
        expect(RoomRatePresentation.fromState(room, selected).effective, 60);
        final activityName = room.activityOptions
            .singleWhere((a) => a.id == input['cards'])
            .name;
        final searched = (await home.getLounges(
          GetLoungesParams(searchQuery: activityName),
        )).singleWhere((l) => l.id == lounge.id);
        expect(searched.discoveryActivityIds, [input['cards']]);
        final day = params.selectedDate;
        final hold = await source.acquireBookingHold(
          roomIds: [room.id],
          startTime: DateTime(day.year, day.month, day.day, 12),
          endTime: DateTime(day.year, day.month, day.day, 13),
        );
        final holdToken = hold['hold_token'] as String;
        try {
          final quote = await source.quoteBookingCheckout(
            holdToken: holdToken,
            roomRequests: [
              {
                'room_id': room.id,
                'activity_id': params.roomActivityIds[room.id],
                'play_mode': 'single',
                'extra_controllers': 0,
              },
            ],
            extraItems: const [],
          );
          expect(quote['final_total'], 60);
          expect(quote['reservation_deposit']['amount'], 0);
        } finally {
          await source.releaseBookingHold(holdToken);
        }
        final report = Platform.environment['PLAYSPOT_LOCAL_TEST_REPORT'];
        if (report != null) {
          await File(report).writeAsString(
            jsonEncode({
              'environment': config['SUPABASE_URL'],
              'phase': phase,
              'guestAndAuthenticatedDiscovery': true,
              'activitySelectionCarriedToCanonicalQuote': true,
              'total': 60,
              'deposit': 0,
              'holdReleased': true,
              'newBookingOrCollection': false,
              'evidence':
                  'Actual Mobile Auth/data sources and presentation selection to server quote; NOT interactive UI',
            }),
          );
        }
        return;
      }
      if (phase == 'book') {
        final date = DateTime.now().add(const Duration(days: 7));
        final hold = await source.acquireBookingHold(
          roomIds: [input['room']],
          startTime: DateTime(date.year, date.month, date.day, 12),
          endTime: DateTime(date.year, date.month, date.day, 13),
        );
        expect(hold['success'], isTrue);
        final rooms = <Map<String, dynamic>>[
          {
            'room_id': input['room'],
            'activity_id': input['cards'],
            'play_mode': 'single',
            'extra_controllers': 0,
          },
        ];
        final quote = await source.quoteBookingCheckout(
          holdToken: hold['hold_token'],
          roomRequests: rooms,
          extraItems: const [],
        );
        expect(quote['final_total'], 60);
        expect(quote['payment_after_play_allowed'], isTrue);
        expect(quote['reservation_deposit']['required'], isFalse);
        expect(quote['reservation_deposit']['amount'], 0);
        rooms.single['activity_quote_id'] = quote['activity_quote_id'];
        Future<Map<String, dynamic>> confirm() async =>
            (await repo.createBookingCheckout(
              holdToken: hold['hold_token'],
              roomRequests: rooms,
              extraItems: const [],
              paymentMethod: 'manual_transfer',
            )).getOrElse(
              () => throw StateError('Canonical confirmation failed'),
            );
        final receipt = await confirm(), retry = await confirm();
        expect(retry['primary_booking_id'], receipt['primary_booking_id']);
        expect(retry['replayed'], isTrue);
        state['booking'] = receipt['primary_booking_id'];
        await stateFile.writeAsString(jsonEncode(state));
      } else {
        expect(phase, 'history');
      }
      final saved = (await MyBookingsRemoteDataSourceImpl(
        client,
      ).getMyBookings()).singleWhere((b) => b.id == state['booking']);
      expect(saved.selectedActivityId, input['cards']);
      expect(saved.agreedActivityHourlyRate, 60);
      expect(saved.totalPrice, 60);
      final row = await client
          .from('bookings')
          .select(
            'status,payment_status,deposit_paid,pricing_snapshot,sender_wallet_phone,receipt_url',
          )
          .eq('id', state['booking'])
          .single();
      expect(row['pricing_snapshot']['payment_after_play_allowed'], isTrue);
      if (phase == 'book') {
        expect(row['payment_status'], 'unpaid');
        expect(row['deposit_paid'], isFalse);
        expect(row['sender_wallet_phone'], isNull);
        expect(row['receipt_url'], isNull);
      } else {
        expect(row['status'], 'completed');
        expect(row['payment_status'], 'paid');
      }
      final report = Platform.environment['PLAYSPOT_LOCAL_TEST_REPORT'];
      if (report != null) {
        await File(report).writeAsString(
          jsonEncode({
            'environment': config['SUPABASE_URL'],
            'phase': phase,
            'booking': state['booking'],
            'agreed': 60,
            'deposit': 0,
            'evidence':
                'Actual Mobile Auth/repository/history; not UI or bank transfer',
          }),
        );
      }
    },
    skip: directory == null ? 'Explicit isolated environment required' : false,
  );
}
