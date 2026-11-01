import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:playspot/features/lounge_details/data/datasources/remote/lounge_details_remote_data_source.dart';

void main() {
  for (final status in [403, 500]) {
    test(
      'filtered room lookup failure $status never drops the activity',
      () async {
        final requests = <http.Request>[];
        final client = SupabaseClient(
          'https://fixture.invalid',
          'fixture-key',
          httpClient: MockClient((request) async {
            requests.add(request);
            return http.Response(
              jsonEncode({'code': '42501', 'message': 'denied'}),
              status,
              headers: {'content-type': 'application/json'},
              request: request,
            );
          }),
        );
        addTearDown(client.dispose);
        await expectLater(
          LoungeDetailsRemoteDataSourceImpl(
            client,
          ).getRoomsByLoungeId('lounge', categoryId: 'game'),
          throwsA(isA<PostgrestException>()),
        );
        expect(requests, hasLength(1));
        expect(
          requests.single.url.path,
          '/rest/v1/rpc/get_lounge_booking_rooms',
        );
        expect(jsonDecode(requests.single.body), {
          'p_lounge_id': 'lounge',
          'p_activity_id': 'game',
        });
      },
    );
  }
  for (final payload in [
    <dynamic>[],
    <dynamic>[
      {'id': 'eligible-room', 'lounge_id': 'lounge'},
    ],
  ]) {
    test(
      'filtered catalog preserves its authoritative ${payload.length} results',
      () async {
        var requests = 0;
        final client = SupabaseClient(
          'https://fixture.invalid',
          'fixture-key',
          httpClient: MockClient((request) async {
            requests++;
            return http.Response(
              jsonEncode(payload),
              200,
              headers: {'content-type': 'application/json'},
              request: request,
            );
          }),
        );
        addTearDown(client.dispose);
        final rooms = await LoungeDetailsRemoteDataSourceImpl(
          client,
        ).getRoomsByLoungeId('lounge', categoryId: 'game');
        expect(rooms, hasLength(payload.length));
        if (rooms.isNotEmpty) expect(rooms.single.id, 'eligible-room');
        expect(requests, 1);
      },
    );
  }
  test(
    'malformed filtered catalog is an error, never an unfiltered fallback',
    () async {
      var requests = 0;
      final client = SupabaseClient(
        'https://fixture.invalid',
        'fixture-key',
        httpClient: MockClient((request) async {
          requests++;
          return http.Response(
            '{}',
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }),
      );
      addTearDown(client.dispose);
      await expectLater(
        LoungeDetailsRemoteDataSourceImpl(
          client,
        ).getRoomsByLoungeId('lounge', categoryId: 'game'),
        throwsFormatException,
      );
      expect(requests, 1);
    },
  );
}
