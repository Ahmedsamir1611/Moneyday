/// Reading a receipt picture.
///
/// The picture goes to /api/receipt on his own Cloudflare deployment, which
/// holds the Workers AI binding and counts the 40-a-day cap against the user the
/// token names. The app sends the Supabase access token it already signs in
/// with, so there is no second credential anywhere.
///
/// A failed read is never dressed as a success: the entry keeps what he typed,
/// and the screen says which of the three things happened - not signed in, over
/// today's cap, or a picture it could not read.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'api.dart';

/// Why a read did not produce a receipt.
enum ReceiptFailure {
  /// No session, or the server refused the token.
  notSignedIn,

  /// The day's 40 are used up.
  capped,

  /// The picture was there but nothing could be read from it, including a
  /// receipt with no total on it. A total is never guessed.
  unreadable,

  /// The account's own AI quota is spent, which is a different sentence from
  /// today's 40 being used up.
  aiQuota,

  /// The route itself failed: offline, a 5xx, a shape this build cannot read.
  unavailable,
}

/// What one attempt came back with.
class ReceiptRead {
  const ReceiptRead({
    this.ok = false,
    this.total = 0,
    this.date = '',
    this.merchant = '',
    this.confidence = '',
    this.left = -1,
    this.failure,
  });

  final bool ok;

  /// The total in the document's own currency, as a number: the route reports
  /// what the receipt says, not what an account holds.
  final double total;

  /// yyyy-mm-dd when the receipt carries a date, empty when it does not.
  final String date;
  final String merchant;

  /// "high", "medium" or "low", as the route reports it. Empty when it did not
  /// say. It is a word, not a number, and the screen shows it as one.
  final String confidence;

  /// How many reads are left today, or -1 when the route did not say.
  final int left;
  final ReceiptFailure? failure;

  static const ReceiptRead unreadable = ReceiptRead(
    failure: ReceiptFailure.unreadable,
  );
  static const ReceiptRead capped = ReceiptRead(failure: ReceiptFailure.capped);
  static const ReceiptRead notSignedIn = ReceiptRead(
    failure: ReceiptFailure.notSignedIn,
  );
  static const ReceiptRead unavailable = ReceiptRead(
    failure: ReceiptFailure.unavailable,
  );
  static const ReceiptRead aiQuota = ReceiptRead(
    failure: ReceiptFailure.aiQuota,
  );
}

/// The route, as it answers today.
const String kReceiptPath = '/api/receipt';

/// Where a read is sent: the deployment that holds the AI binding and counts
/// the day. The phone has no web session, so the token it already signed in
/// with travels instead.
Uri receiptEndpoint() => Uri.parse('$kApiOrigin$kReceiptPath');

/// The access token this device already holds, or empty when there is no
/// session. Never invented: a read with no session says "sign in" rather than
/// sending a request nobody can answer.
String receiptToken() {
  try {
    return Supabase.instance.client.auth.currentSession?.accessToken ?? '';
  } catch (_) {
    return '';
  }
}

/// Stands in for the route when a test or a capture needs an answer without a
/// network. App code never sets it.
Future<ReceiptRead> Function(Uint8List jpeg)? receiptReaderForTests;

/// One read, through the stand-in when a test set one.
Future<ReceiptRead> readReceiptNow(Uint8List jpeg) {
  final Future<ReceiptRead> Function(Uint8List)? stand = receiptReaderForTests;
  if (stand != null) return stand(jpeg);
  return readReceipt(
    endpoint: receiptEndpoint(),
    token: receiptToken(),
    jpeg: jpeg,
  );
}

/// Sends one picture and reads the answer. Never throws: every way it can fail
/// comes back as a [ReceiptRead] with a [ReceiptRead.failure] on it.
Future<ReceiptRead> readReceipt({
  required Uri endpoint,
  required String token,
  required Uint8List jpeg,
  http.Client? client,
}) async {
  if (token.isEmpty) return ReceiptRead.notSignedIn;
  if (jpeg.isEmpty) return ReceiptRead.unreadable;
  final http.Client c = client ?? http.Client();
  try {
    final http.Response r = await c.post(
      endpoint,
      headers: <String, String>{
        'authorization': 'Bearer $token',
        'content-type': 'application/json',
      },
      body: jsonEncode(<String, String>{
        'image': 'data:image/jpeg;base64,${base64Encode(jpeg)}',
      }),
    );
    if (r.statusCode == 401 || r.statusCode == 403) {
      return ReceiptRead.notSignedIn;
    }
    if (r.statusCode == 400) return ReceiptRead.unreadable;
    if (r.statusCode == 429) {
      // Two different 429s: today's 40, and the account's AI quota. Telling him
      // the wrong one would send him looking at the wrong thing.
      return utf8.decode(r.bodyBytes, allowMalformed: true).contains('ai_quota')
          ? ReceiptRead.aiQuota
          : ReceiptRead.capped;
    }
    if (r.statusCode == 502 || r.statusCode == 503) {
      return ReceiptRead.unavailable;
    }
    if (r.statusCode == 405) return ReceiptRead.unavailable;
    dynamic decoded;
    try {
      // Bytes decoded as UTF-8: a merchant name is Arabic, and a body read
      // through the response's default charset would fail on it and report a
      // working route as unavailable.
      decoded = jsonDecode(utf8.decode(r.bodyBytes, allowMalformed: true));
    } catch (_) {
      return ReceiptRead.unavailable;
    }
    if (decoded is! Map) return ReceiptRead.unavailable;
    if (decoded['ok'] == true) {
      return ReceiptRead(
        ok: true,
        total: _num(decoded['total']),
        date: decoded['date'] == null ? '' : '${decoded['date']}',
        merchant: '${decoded['merchant'] ?? ''}',
        confidence: '${decoded['confidence'] ?? ''}',
        left: decoded['left'] is num ? (decoded['left'] as num).toInt() : -1,
      );
    }
    // A refusal that names its reason. The words are the route's; the app only
    // decides which of its own three sentences fits.
    final String reason = '${decoded['reason'] ?? decoded['error'] ?? ''}'
        .toLowerCase();
    if (reason.contains('cap') ||
        reason.contains('limit') ||
        reason.contains('quota')) {
      return ReceiptRead.capped;
    }
    if (reason.contains('auth') ||
        reason.contains('token') ||
        reason.contains('session')) {
      return ReceiptRead.notSignedIn;
    }
    return ReceiptRead.unreadable;
  } catch (_) {
    return ReceiptRead.unavailable;
  } finally {
    if (client == null) c.close();
  }
}

double _num(Object? v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v.trim()) ?? 0;
  return 0;
}
