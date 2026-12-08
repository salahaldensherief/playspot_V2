import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:playspot/core/services/supabase_storage_service.dart';

void main() {
  test(
    'in-memory picked PNG uploads as binary to the canonical private path',
    () async {
      final bytes = Uint8List.fromList([137, 80, 78, 71]);
      var calls = 0;
      final client = SupabaseClient(
        'http://127.0.0.1:56821',
        'synthetic-public-key',
        httpClient: MockClient((r) async {
          calls++;
          expect(
            r.url.path,
            '/storage/v1/object/payment-proofs/user/booking/receipt.png',
          );
          expect(
            r.headers['Content-Type'],
            startsWith('multipart/form-data; boundary='),
          );
          expect(latin1.decode(r.bodyBytes), contains(latin1.decode(bytes)));
          expect(
            latin1.decode(r.bodyBytes).toLowerCase(),
            contains('content-type: image/png'),
          );
          return http.Response(
            jsonEncode({'Key': 'payment-proofs/user/booking/receipt.png'}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(client.dispose);
      final result = await SupabaseStorageServiceImpl(client)
          .uploadPaymentProof(
            userId: 'user',
            bookingId: 'booking',
            file: XFile.fromData(
              bytes,
              name: 'synthetic.png',
              mimeType: 'image/png',
            ),
          );
      expect(result, 'user/booking/receipt.png');
      expect(calls, 1);
    },
  );
  test('oversized picked proof is rejected before any upload', () async {
    var calls = 0;
    final client = SupabaseClient(
      'http://127.0.0.1:56821',
      'synthetic-public-key',
      httpClient: MockClient((r) async {
        calls++;
        return http.Response('{}', 500);
      }),
    );
    addTearDown(client.dispose);
    final result = await SupabaseStorageServiceImpl(client).uploadPaymentProof(
      userId: 'user',
      bookingId: 'booking',
      file: XFile.fromData(Uint8List(5 * 1024 * 1024 + 1), name: 'large.png'),
    );
    expect(result, isNull);
    expect(calls, 0);
  });

  test(
    'native Android-style file uses the same binary upload contract',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'playspot-proof-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final file = File('${directory.path}/picked.jpg');
      final bytes = Uint8List.fromList([255, 216, 255, 224]);
      await file.writeAsBytes(bytes);
      final client = SupabaseClient(
        'http://127.0.0.1:56821',
        'synthetic-public-key',
        httpClient: MockClient((request) async {
          expect(
            request.url.path,
            '/storage/v1/object/payment-proofs/user/booking/receipt.jpg',
          );
          expect(
            latin1.decode(request.bodyBytes),
            contains(latin1.decode(bytes)),
          );
          expect(
            latin1.decode(request.bodyBytes).toLowerCase(),
            contains('content-type: image/jpeg'),
          );
          return http.Response(
            '{"Key":"payment-proofs/user/booking/receipt.jpg"}',
            200,
          );
        }),
      );
      addTearDown(client.dispose);
      expect(
        await SupabaseStorageServiceImpl(client).uploadPaymentProof(
          userId: 'user',
          bookingId: 'booking',
          file: XFile(file.path),
        ),
        'user/booking/receipt.jpg',
      );
    },
  );

  test(
    'missing, empty and unsupported files make no storage request',
    () async {
      var calls = 0;
      final client = SupabaseClient(
        'http://127.0.0.1:56821',
        'synthetic-public-key',
        httpClient: MockClient((_) async {
          calls++;
          return http.Response('{}', 500);
        }),
      );
      addTearDown(client.dispose);
      final storage = SupabaseStorageServiceImpl(client);
      for (final file in [
        XFile('missing-synthetic-proof.png'),
        XFile.fromData(Uint8List(0), mimeType: 'image/png'),
        XFile.fromData(Uint8List(2), mimeType: 'text/html'),
      ]) {
        expect(
          await storage.uploadPaymentProof(
            userId: 'user',
            bookingId: 'booking',
            file: file,
          ),
          isNull,
        );
      }
      expect(calls, 0);
    },
  );

  test(
    'permission failure returns no success; safe retry keeps booking path',
    () async {
      var calls = 0;
      final paths = <String>[];
      final client = SupabaseClient(
        'http://127.0.0.1:56821',
        'synthetic-public-key',
        httpClient: MockClient((request) async {
          paths.add(request.url.path);
          calls++;
          return calls == 1
              ? http.Response(
                  '{"statusCode":403,"error":"Unauthorized","message":"Denied"}',
                  403,
                )
              : http.Response(
                  '{"Key":"payment-proofs/user/booking/receipt.png"}',
                  200,
                );
        }),
      );
      addTearDown(client.dispose);
      final storage = SupabaseStorageServiceImpl(client);
      final file = XFile.fromData(
        Uint8List.fromList([137, 80, 78, 71]),
        mimeType: 'image/png',
      );
      expect(
        await storage.uploadPaymentProof(
          userId: 'user',
          bookingId: 'booking',
          file: file,
        ),
        isNull,
      );
      expect(
        await storage.uploadPaymentProof(
          userId: 'user',
          bookingId: 'booking',
          file: file,
        ),
        'user/booking/receipt.png',
      );
      expect(paths.toSet().length, 1);
    },
  );
}
