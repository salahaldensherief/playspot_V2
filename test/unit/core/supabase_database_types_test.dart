import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:playspot/core/supabase/database_types.g.dart';
import 'package:playspot/core/supabase/typed_supabase_client.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('Database schema registry', () {
    test(
      'exposes core public tables and columns including migration overlays',
      () {
        expect(Database.bookings.name, 'bookings');
        expect(Database.bookings.columns, contains('transaction_reference'));
        expect(Database.bookings.columns, contains('sender_wallet_phone'));
        expect(Database.bookings.columns, contains('needs_manual_review'));
        expect(
          Database.bookings.columns,
          contains('manual_review_requested_at'),
        );
        expect(Database.bookings.columns, contains('expiry_warning_sent_at'));

        expect(Database.lounges.name, 'lounges');
        expect(Database.notifications.name, 'notifications');
        expect(Database.shifts.name, 'shifts');
        expect(Database.profiles.name, 'profiles');

        expect(Database.tableColumns['bookings'], equals(BookingsRow.columns));
        expect(
          Database.tableColumns['notifications'],
          equals(NotificationsRow.columns),
        );
      },
    );
  });

  group('Generated Postgres enums', () {
    test('round-trips DbBookingStatus and rejects unknown values', () {
      expect(
        DbBookingStatus.fromDbValue('in_progress'),
        DbBookingStatus.inProgress,
      );
      expect(DbBookingStatus.inProgress.dbValue, 'in_progress');
      expect(
        DbBookingStatus.tryFromDbValue('upcoming'),
        DbBookingStatus.upcoming,
      );
      expect(DbBookingStatus.tryFromDbValue(null), isNull);
      expect(DbBookingStatus.tryFromDbValue('not_a_status'), isNull);
      expect(
        () => DbBookingStatus.fromDbValue('not_a_status'),
        throwsFormatException,
      );
    });

    test('round-trips DbPaymentMethod, DbPaymentStatus, and DbShiftStatus', () {
      expect(
        DbPaymentMethod.fromDbValue('vodafone_cash'),
        DbPaymentMethod.vodafoneCash,
      );
      expect(DbPaymentMethod.vodafoneCash.dbValue, 'vodafone_cash');
      expect(
        DbPaymentStatus.fromDbValue('partially_paid'),
        DbPaymentStatus.partiallyPaid,
      );
      expect(DbShiftStatus.fromDbValue('open'), DbShiftStatus.open);
    });
  });

  group('Typed row models', () {
    test(
      'BookingsRow parses numbers, enums, arrays, and migration columns safely',
      () {
        final row = BookingsRow.fromJson({
          'id': 'booking-1',
          'user_id': 'user-1',
          'room_id': 'room-1',
          'lounge_id': 'lounge-1',
          'date': '2026-12-07',
          'start_time': '18:00:00',
          'end_time': '20:00:00',
          'room_price': 150,
          'addons_price': '25.5',
          'total_price': 175.5,
          'status': 'in_progress',
          'payment_status': 'paid',
          'payment_method': 'instapay',
          'is_first_booking': false,
          'is_open_time': false,
          'confirmation_status': 'confirmed',
          'deposit_required': true,
          'deposit_amount': 50,
          'deposit_paid': true,
          'pricing_rule_ids': ['rule-1', 'rule-2'],
          'needs_manual_review': false,
          'transaction_reference': 'IPN-998877',
          'created_at': '2026-12-07T16:00:00.000Z',
        });

        expect(row.id, 'booking-1');
        expect(row.roomPrice, 150.0);
        expect(row.addonsPrice, 25.5);
        expect(row.totalPrice, 175.5);
        expect(row.status, DbBookingStatus.inProgress);
        expect(row.paymentStatus, 'paid');
        expect(row.paymentMethod, 'instapay');
        expect(row.pricingRuleIds, ['rule-1', 'rule-2']);
        expect(row.transactionReference, 'IPN-998877');
        expect(row.createdAt, DateTime.parse('2026-12-07T16:00:00.000Z'));

        final serialized = row.toJson();
        expect(serialized['status'], 'in_progress');
        expect(serialized['payment_method'], 'instapay');
        expect(serialized['transaction_reference'], 'IPN-998877');
        expect(BookingsRow.fromJson(serialized), equals(row));
      },
    );

    test(
      'TypedSupabaseClient decodes single and list payloads without raw casts',
      () {
        final client = TypedSupabaseClient(
          SupabaseClient('https://example.supabase.co', 'test-anon-key'),
        );
        final notifications = client.table(Database.notifications);

        final single = notifications.decodeRow({
          'id': 'notif-1',
          'user_id': 'user-1',
          'title': 'Booking Confirmed',
          'body': 'Your room is ready.',
          'type': 'booking_confirmed',
          'is_read': false,
          'created_at': '2026-12-07T18:00:00.000Z',
        });

        expect(single, isA<NotificationsRow>());
        expect(single.id, 'notif-1');
        expect(single.type, 'booking_confirmed');
        expect(single.isRead, isFalse);

        final list = notifications.decodeRows([
          {'id': 'notif-1', 'type': 'booking_confirmed'},
          'ignored-non-map',
          {'id': 'notif-2', 'type': 'booking_reminder'},
        ]);
        expect(list.map((n) => n.id), ['notif-1', 'notif-2']);
      },
    );
  });

  group('tool/gen_supabase_types.dart --check', () {
    test(
      'passes for committed generated types and fails when stale or missing',
      () {
        final okResult = Process.runSync('dart', [
          'run',
          'tool/gen_supabase_types.dart',
          '--check',
        ], runInShell: Platform.isWindows);
        expect(
          okResult.exitCode,
          0,
          reason: 'stderr: ${okResult.stderr}\nstdout: ${okResult.stdout}',
        );

        final tempDir = Directory.systemTemp.createTempSync('gen_types_test_');
        try {
          final staleFile = File(
            '${tempDir.path}${Platform.pathSeparator}stale.dart',
          )..writeAsStringSync('// stale generated file\n');
          final staleResult = Process.runSync('dart', [
            'run',
            'tool/gen_supabase_types.dart',
            '--check',
            '--output',
            staleFile.path,
          ], runInShell: Platform.isWindows);
          expect(staleResult.exitCode, 1);

          final missingPath =
              '${tempDir.path}${Platform.pathSeparator}missing.dart';
          final missingResult = Process.runSync('dart', [
            'run',
            'tool/gen_supabase_types.dart',
            '--check',
            '--output',
            missingPath,
          ], runInShell: Platform.isWindows);
          expect(missingResult.exitCode, 1);
        } finally {
          tempDir.deleteSync(recursive: true);
        }
      },
    );

    test(
      'parses multi-column ALTER TABLE, precision/array types, and CREATE TABLE',
      () {
        final tempDir = Directory.systemTemp.createTempSync(
          'gen_types_overlay_',
        );
        try {
          final snapshotFile =
              File('${tempDir.path}${Platform.pathSeparator}snapshot.json')
                ..writeAsStringSync('''
{
  "enums": [],
  "tables": [
    {
      "name": "bookings",
      "columns": [
        {"name": "id", "data_type": "uuid", "udt_name": "uuid", "is_nullable": false, "has_default": false}
      ]
    }
  ]
}
''');
          final migrationsDir = Directory(
            '${tempDir.path}${Platform.pathSeparator}migrations',
          )..createSync();
          File(
            '${migrationsDir.path}${Platform.pathSeparator}20261208000001_overlay.sql',
          ).writeAsStringSync('''
ALTER TABLE public.bookings
  ADD COLUMN IF NOT EXISTS fee_rate numeric(10,2),
  ADD COLUMN IF NOT EXISTS multiplier numeric(8,4) NOT NULL DEFAULT 1,
  ADD COLUMN IF NOT EXISTS rule_ids uuid[] NOT NULL DEFAULT '{}'::uuid[],
  ADD COLUMN IF NOT EXISTS reviewed_at timestamp with time zone;

CREATE TABLE IF NOT EXISTS public.future_events (
  id uuid PRIMARY KEY,
  amount numeric(10,2) NOT NULL,
  tags text[] DEFAULT '{}'::text[]
);
''');
          final outFile = File(
            '${tempDir.path}${Platform.pathSeparator}generated.dart',
          );
          final genResult = Process.runSync('dart', [
            'run',
            'tool/gen_supabase_types.dart',
            '--snapshot',
            snapshotFile.path,
            '--migrations',
            migrationsDir.path,
            '--output',
            outFile.path,
          ], runInShell: Platform.isWindows);
          expect(
            genResult.exitCode,
            0,
            reason: 'stderr: ${genResult.stderr}\nstdout: ${genResult.stdout}',
          );

          final code = outFile.readAsStringSync();
          expect(code, contains('final double? feeRate;'));
          expect(code, contains('final double multiplier;'));
          expect(code, contains('final List<String> ruleIds;'));
          expect(code, contains('final DateTime? reviewedAt;'));
          expect(code, contains('class FutureEventsRow extends Equatable'));
          expect(code, contains('final double amount;'));
          expect(code, contains('final List<String>? tags;'));

          // Unparseable public CREATE TABLE must fail loudly (exit 1).
          File(
            '${migrationsDir.path}${Platform.pathSeparator}20261208000002_broken.sql',
          ).writeAsStringSync('CREATE TABLE public.broken_table ();');
          final brokenResult = Process.runSync('dart', [
            'run',
            'tool/gen_supabase_types.dart',
            '--snapshot',
            snapshotFile.path,
            '--migrations',
            migrationsDir.path,
            '--output',
            outFile.path,
          ], runInShell: Platform.isWindows);
          expect(brokenResult.exitCode, 1);
        } finally {
          tempDir.deleteSync(recursive: true);
        }
      },
    );
  });
}
