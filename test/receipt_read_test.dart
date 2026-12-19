import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:moneyday/data/receipt.dart';

Uri get _endpoint => Uri.parse('https://example.test/api/receipt');

// The route answers UTF-8 with Arabic in it, so the fake answers in bytes for
// the same reason the real one does: a body built as a String would be encoded
// with the response's default charset and lose the merchant name.
http.Client _answers(int status, String body) => MockClient(
      (http.Request r) async => http.Response.bytes(
        utf8.encode(body),
        status,
        headers: <String, String>{'content-type': 'application/json'},
      ),
    );

void main() {
  final Uint8List picture = Uint8List.fromList(<int>[1, 2, 3, 4]);

  test('a read comes back with what the receipt said', () async {
    final ReceiptRead r = await readReceipt(
      endpoint: _endpoint,
      token: 'token',
      jpeg: picture,
      client: _answers(
        200,
        jsonEncode(<String, dynamic>{
          'ok': true,
          'total': 187.5,
          'date': '2026-12-18',
          'merchant': 'سوبر ماركت',
          'confidence': 'high',
          'left': 39,
        }),
      ),
    );
    expect(r.ok, isTrue);
    expect(r.total, 187.5);
    expect(r.date, '2026-12-18');
    expect(r.merchant, 'سوبر ماركت');
    expect(r.confidence, 'high');
    expect(r.left, 39);
    expect(r.failure, isNull);
  });

  test('no token is not signed in, and no request is made', () async {
    int calls = 0;
    final http.Client c = MockClient((http.Request r) async {
      calls++;
      return http.Response('{}', 200);
    });
    final ReceiptRead r = await readReceipt(
      endpoint: _endpoint,
      token: '',
      jpeg: picture,
      client: c,
    );
    expect(r.failure, ReceiptFailure.notSignedIn);
    expect(calls, 0);
  });

  test('a refused token is not signed in', () async {
    final ReceiptRead r = await readReceipt(
      endpoint: _endpoint,
      token: 't',
      jpeg: picture,
      client: _answers(401, '{"error":"unauthorized"}'),
    );
    expect(r.failure, ReceiptFailure.notSignedIn);
  });

  test('the cap is named as the cap', () async {
    final ReceiptRead r = await readReceipt(
      endpoint: _endpoint,
      token: 't',
      jpeg: picture,
      client: _answers(200, '{"ok":false,"reason":"daily cap reached"}'),
    );
    expect(r.failure, ReceiptFailure.capped);
  });

  test('a picture it could not read is not a success', () async {
    final ReceiptRead r = await readReceipt(
      endpoint: _endpoint,
      token: 't',
      jpeg: picture,
      client: _answers(200, '{"ok":false,"reason":"unreadable"}'),
    );
    expect(r.ok, isFalse);
    expect(r.failure, ReceiptFailure.unreadable);
  });

  test('the AI quota is not the daily cap', () async {
    final ReceiptRead r = await readReceipt(
      endpoint: _endpoint,
      token: 't',
      jpeg: picture,
      client: _answers(429, '{"error":"ai_quota"}'),
    );
    expect(r.failure, ReceiptFailure.aiQuota);
  });

  test('a receipt with no total is unreadable, never a guess', () async {
    final ReceiptRead r = await readReceipt(
      endpoint: _endpoint,
      token: 't',
      jpeg: picture,
      client: _answers(200, '{"ok":false,"reason":"no_total"}'),
    );
    expect(r.failure, ReceiptFailure.unreadable);
    expect(r.total, 0);
  });

  test('a body that is not json is unavailable, not a receipt', () async {
    final ReceiptRead r = await readReceipt(
      endpoint: _endpoint,
      token: 't',
      jpeg: picture,
      client: _answers(502, 'bad gateway'),
    );
    expect(r.ok, isFalse);
    expect(r.failure, ReceiptFailure.unavailable);
  });
}
