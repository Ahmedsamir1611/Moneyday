import 'dart:convert';

import 'package:http/http.dart' as http;

/// The account side of the app, spoken exactly as the deployed server speaks
/// it. Nothing here invents a token: a session only exists after the server
/// returns one.
const String kApiOrigin = 'https://moneyloops.pages.dev';

class SignInResult {
  const SignInResult({this.token, this.email, this.username, this.verified = false, this.message, this.unreachable = false});
  final String? token;
  final String? email;
  final String? username;
  final bool verified;

  /// The server's own words on a refusal, so the screen can show them.
  final String? message;

  /// True when the request never got an answer at all.
  final bool unreachable;

  bool get ok => token != null;
}

/// What GET /api/data answered. A 200 carries the same seven keys the local
/// store uses, each as a JSON string, plus the base the server had when it
/// answered.
class DataResult {
  const DataResult({this.payload, this.message, this.unreachable = false, this.deadToken = false});
  final Map<String, dynamic>? payload;
  final String? message;
  final bool unreachable;
  final bool deadToken;

  bool get ok => payload != null;
}

class MoneyApiClient {
  const MoneyApiClient();

  Future<SignInResult> login(String identity, String password) async {
    try {
      final http.Response r = await http
          .post(
            Uri.parse('$kApiOrigin/api/auth/login'),
            headers: <String, String>{'content-type': 'application/json'},
            body: jsonEncode(<String, String>{'email': identity, 'password': password}),
          )
          .timeout(const Duration(seconds: 20));
      final dynamic body = r.body.isEmpty ? null : jsonDecode(r.body);
      final Map<String, dynamic> j = body is Map<String, dynamic> ? body : <String, dynamic>{};
      if (r.statusCode == 200 && j['token'] is String) {
        return SignInResult(
          token: j['token'] as String,
          email: j['email'] as String?,
          username: j['username'] as String?,
          verified: j['verified'] == true,
        );
      }
      final String? message = (j['error'] is String ? j['error'] as String : null) ?? (j['message'] is String ? j['message'] as String : null);
      return SignInResult(message: message ?? 'Sign-in failed (${r.statusCode}).');
    } catch (_) {
      return const SignInResult(unreachable: true);
    }
  }

  /// Reads the account's data. Read-only: nothing is written back, so a load
  /// can never change what is on the server.
  Future<DataResult> fetchData(String token) async {
    try {
      final http.Response r = await http.get(
        Uri.parse('$kApiOrigin/api/data'),
        headers: <String, String>{'authorization': 'Bearer $token', 'accept': 'application/json'},
      ).timeout(const Duration(seconds: 20));
      if (r.statusCode == 200) {
        final dynamic body = r.body.isEmpty ? null : jsonDecode(r.body);
        if (body is Map<String, dynamic> && body['data'] is Map<String, dynamic>) {
          return DataResult(payload: body);
        }
        return const DataResult(message: 'The account answered with something this build does not read.');
      }
      if (r.statusCode == 401) return const DataResult(deadToken: true, message: 'That session is no longer valid.');
      return DataResult(message: 'The account did not answer with data (${r.statusCode}).');
    } catch (_) {
      return const DataResult(unreachable: true);
    }
  }
}

/// The store still holds an instance of this from before the account side was
/// written. It stays as the place any remaining data routes will live.
class MoneyApi {
  const MoneyApi();
}
