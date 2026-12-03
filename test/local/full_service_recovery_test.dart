import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

// Explicit synthetic full-service acceptance. No hosted defaults or resets.
void main() {
  final directory = Platform.environment['PLAYSPOT_FULL_STACK_PRIVATE'];
  test(
    'restored Auth Storage Realtime and canonical receipt remain connected',
    () async {
      Future<dynamic> load(String name) async => jsonDecode(
        (await File(
          '$directory/$name',
        ).readAsString()).replaceFirst('\uFEFF', ''),
      );
      final config = await load('status.json') as Map<String, dynamic>;
      final accounts = await load('lab-accounts.json') as List<dynamic>;
      final uri = Uri.parse(config['API_URL'] as String);
      expect(uri.scheme, 'http');
      expect(uri.host, '127.0.0.1');
      expect([57021, 57121], contains(uri.port));
      final customer = SupabaseClient(
        uri.toString(),
        config['ANON_KEY'] as String,
      );
      final cashier = SupabaseClient(
        uri.toString(),
        config['ANON_KEY'] as String,
      );
      addTearDown(customer.dispose);
      addTearDown(cashier.dispose);
      for (final entry in {'customer': customer, 'cashier': cashier}.entries) {
        final account = accounts.firstWhere((a) => a['persona'] == entry.key);
        final auth = await entry.value.auth.signInWithPassword(
          email: account['email'] as String,
          password: account['password'] as String,
        );
        expect(auth.user?.id, account['id']);
      }
      const room = 'c1000000-0000-4000-8000-000000000003';
      tz_data.initializeTimeZones();
      // Existing hold RPC accepts Cairo wall-clock timestamps without a zone.
      final instant = tz.TZDateTime.now(tz.getLocation('Africa/Cairo')).add(
        Duration(
          hours: int.parse(
            Platform.environment['PLAYSPOT_RECOVERY_SLOT_HOURS'] ?? '6',
          ),
        ),
      );
      final start = DateTime(
        instant.year,
        instant.month,
        instant.day,
        instant.hour,
        instant.minute,
      );
      final hold = await customer.rpc(
        'acquire_booking_hold',
        params: {
          'p_room_ids': [room],
          'p_start_at': start.toIso8601String(),
          'p_end_at': start.add(const Duration(hours: 1)).toIso8601String(),
          'p_hold_minutes': 10,
        },
      );
      final requests = [
        {'room_id': room, 'play_mode': 'single', 'extra_controllers': 0},
      ];
      final quoteParams = {
        'p_hold_token': hold['hold_token'],
        'p_room_requests': requests,
        'p_extra_items': [],
        'p_voucher_code': null,
      };
      final quote = await customer.rpc(
        'quote_my_booking_checkout',
        params: quoteParams,
      );
      expect(quote['final_total'], 70);
      final created = await customer.rpc(
        'create_my_booking_checkout',
        params: {
          ...quoteParams,
          'p_payment_method': 'cash',
          'p_sender_wallet_phone': null,
          'p_receipt_url': null,
        },
      );
      final booking = created['primary_booking_id'] as String;
      // Actual authenticated Storage upload/download, not metadata-only recovery.
      final object = '${customer.auth.currentUser!.id}/$booking/receipt.png';
      final bytes = Uint8List.fromList(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aF9sAAAAASUVORK5CYII=',
        ),
      );
      await customer.storage
          .from('payment-proofs')
          .uploadBinary(
            object,
            bytes,
            fileOptions: const FileOptions(contentType: 'image/png'),
          );
      final downloaded = await customer.storage
          .from('payment-proofs')
          .download(object);
      expect(downloaded, orderedEquals(bytes));
      // ignore: avoid_print
      print('Authenticated Storage upload/download verified');
      final before = await customer
          .from('bookings')
          .select('payment_status')
          .eq('id', booking)
          .single();
      expect(
        before['payment_status'],
        'unpaid',
        reason: 'A proof file is not verified collection',
      );
      final started = Completer<void>();
      final completed = Completer<void>();
      final subscribed = Completer<void>();
      final channel = cashier
          .channel('full-recovery-$booking')
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'bookings',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'id',
              value: booking,
            ),
            callback: (event) {
              // ignore: avoid_print
              print('Realtime status event: ${event.newRecord['status']}');
              if (event.newRecord['status'] == 'in_progress' &&
                  !started.isCompleted) {
                started.complete();
              }
              if (event.newRecord['status'] == 'completed' &&
                  !completed.isCompleted) {
                completed.complete();
              }
            },
          );
      addTearDown(() => cashier.removeChannel(channel));
      channel.subscribe((status, error) {
        if (subscribed.isCompleted) return;
        if (status == RealtimeSubscribeStatus.subscribed) subscribed.complete();
        if (status == RealtimeSubscribeStatus.channelError ||
            status == RealtimeSubscribeStatus.timedOut) {
          subscribed.completeError(
            StateError('Local Realtime subscription failed'),
          );
        }
      });
      await subscribed.future.timeout(const Duration(seconds: 20));
      // ignore: avoid_print
      print('Realtime subscription joined');
      await cashier.rpc(
        'start_booking_session',
        params: {'p_booking_id': booking},
      );
      await started.future.timeout(const Duration(seconds: 20));
      final end = await cashier.rpc(
        'complete_booking_session',
        params: {
          'p_booking_id': booking,
          'p_action_by': cashier.auth.currentUser!.id,
        },
      );
      expect(end['payment_status'], 'unpaid');
      await completed.future.timeout(const Duration(seconds: 20));
      final suffix = DateTime.now().microsecondsSinceEpoch
          .toRadixString(16)
          .padLeft(12, '0');
      final params = {
        'p_booking_id': booking,
        'p_shift_id': 'd1000000-0000-4000-8000-000000000001',
        'p_amount_minor': null,
        'p_operation_id':
            'aabbccdd-0000-4000-8000-${suffix.substring(suffix.length - 12)}',
      };
      final receipt = await cashier.rpc(
        'checkout_booking_cash_atomic',
        params: params,
      );
      final retry = await cashier.rpc(
        'checkout_booking_cash_atomic',
        params: params,
      );
      expect(receipt['collected_minor'], 7000);
      expect(retry['replayed'], true);
      expect(retry['movement_id'], receipt['movement_id']);
    },
    skip: directory == null
        ? 'Explicit new full-stack synthetic environment required'
        : false,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
