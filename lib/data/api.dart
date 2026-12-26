import 'dart:convert';

import 'package:http/http.dart' as http;

import 'verify.dart';

/// The account side of the app, spoken exactly as the deployed server speaks
/// it. Nothing here invents a token: a session only exists after the server
/// returns one.
const String kApiOrigin = 'https://moneyloops.pages.dev';

/// Where the data routes point. Only a test sets this, so the merge and the
/// 409 retry can be exercised against a server that answers the same contract
/// without touching the real account.
String apiOriginOverride = '';

/// The host the app talks to. A preview build can point it at its own host with
/// --dart-define=API_ORIGIN=..., which is how the assistant was proved end to
/// end on a preview deployment without shipping it: the code under test and the
/// functions under test were the same deployment, and production kept the build
/// it already had.
const String kApiOriginDefine = String.fromEnvironment('API_ORIGIN');

String get apiOrigin {
  if (apiOriginOverride.isNotEmpty) return apiOriginOverride;
  if (kApiOriginDefine.isNotEmpty) return kApiOriginDefine;
  return kApiOrigin;
}

class SignInResult {
  const SignInResult({
    this.token,
    this.email,
    this.username,
    this.verified = false,
    this.message,
    this.unreachable = false,
    this.needsConfirm = false,
  });
  final String? token;
  final String? email;
  final String? username;
  final bool verified;

  /// The server's own words on a refusal, so the screen can show them.
  final String? message;

  /// True when the request never got an answer at all.
  final bool unreachable;

  /// True when the account was made but the project asks for the address to be
  /// confirmed first, so there is no session yet. It is a success with a step
  /// left, not a refusal: saying "wrong email or password" over an account that
  /// was just created is a lie the person reads as a failure.
  final bool needsConfirm;

  bool get ok => token != null;
}

/// What GET /api/auth/me answered: the account's own record, which is where
/// the verified badge comes from. [hasVerified] is false when the server's
/// record does not carry the field at all, so a build can say so instead of
/// reading a missing field as "not verified".
class MeResult {
  const MeResult({
    this.ok = false,
    this.email = '',
    this.username = '',
    this.verified = false,
    this.hasVerified = false,
    this.unreachable = false,
    this.deadToken = false,
  });
  final bool ok;
  final String email;
  final String username;
  final bool verified;
  final bool hasVerified;
  final bool unreachable;
  final bool deadToken;
}

/// What GET /api/data answered. A 200 carries the same seven keys the local
/// store uses, each as a JSON string, plus the base the server had when it
/// answered.
class DataResult {
  const DataResult({
    this.payload,
    this.message,
    this.unreachable = false,
    this.deadToken = false,
    this.rev = -1,
    this.conflict = false,
    this.conflictData,
    this.conflictRev = -1,
  });
  final Map<String, dynamic>? payload;
  final String? message;
  final bool unreachable;
  final bool deadToken;

  /// The revision this payload was read at, or the one written. -1 when the
  /// server did not say.
  final int rev;

  /// A write that lost a race: someone else wrote first. The server's copy and
  /// its revision come back with it so the caller can merge and try again.
  final bool conflict;
  final Map<String, dynamic>? conflictData;
  final int conflictRev;

  bool get ok => payload != null;
}

/// What POST /api/verify/start answered.
class ResetStart {
  const ResetStart({
    required this.ok,
    this.retryAfter = 60,
    this.expiresIn = 600,
    this.code,
    this.message,
    this.unreachable = false,
  });
  final bool ok;
  final int retryAfter;
  final int expiresIn;
  final String? code;
  final String? message;
  final bool unreachable;
}

/// What POST /api/verify/check answered. The four refusals are distinct on
/// purpose: wrong code, expired, throttled and locked each need their own line.
class ResetCheck {
  const ResetCheck({
    required this.ok,
    this.token,
    this.expiresIn = 1800,
    this.code,
    this.message,
    this.attemptsLeft = -1,
    this.retryAfter = -1,
    this.unreachable = false,
  });
  final bool ok;
  final String? token;
  final int expiresIn;
  final String? code;
  final String? message;
  final int attemptsLeft;
  final int retryAfter;
  final bool unreachable;
}

class MoneyApiClient {
  const MoneyApiClient();

  Future<SignInResult> login(String identity, String password) async {
    try {
      final http.Response r = await http
          .post(
            Uri.parse('$kApiOrigin/api/auth/login'),
            headers: <String, String>{'content-type': 'application/json'},
            body: jsonEncode(<String, String>{
              'email': identity,
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 20));
      final dynamic body = r.body.isEmpty ? null : jsonDecode(r.body);
      final Map<String, dynamic> j = body is Map<String, dynamic>
          ? body
          : <String, dynamic>{};
      if (r.statusCode == 200 && j['token'] is String) {
        return SignInResult(
          token: j['token'] as String,
          email: j['email'] as String?,
          username: j['username'] as String?,
          verified: j['verified'] == true,
        );
      }
      final String? message =
          (j['error'] is String ? j['error'] as String : null) ??
          (j['message'] is String ? j['message'] as String : null);
      return SignInResult(
        message: message ?? 'Sign-in failed (${r.statusCode}).',
      );
    } catch (_) {
      return const SignInResult(unreachable: true);
    }
  }

  /// Creates an account. The server decides whether the email or the username
  /// is already taken, and its own words come back in [SignInResult.message].
  Future<SignInResult> signUp(
    String email,
    String username,
    String password,
  ) async {
    try {
      final http.Response r = await http
          .post(
            Uri.parse('$kApiOrigin/api/auth/signup'),
            headers: <String, String>{'content-type': 'application/json'},
            body: jsonEncode(<String, String>{
              'email': email,
              'username': username,
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 20));
      final dynamic body = r.body.isEmpty ? null : jsonDecode(r.body);
      final Map<String, dynamic> j = body is Map<String, dynamic>
          ? body
          : <String, dynamic>{};
      if (r.statusCode == 200 && j['token'] is String) {
        return SignInResult(
          token: j['token'] as String,
          email: j['email'] as String?,
          username: j['username'] as String?,
          verified: j['verified'] == true,
        );
      }
      final String? message =
          (j['error'] is String ? j['error'] as String : null) ??
          (j['message'] is String ? j['message'] as String : null);
      return SignInResult(
        message: message ?? 'Could not create the account (${r.statusCode}).',
      );
    } catch (_) {
      return const SignInResult(unreachable: true);
    }
  }

  /// Asks the server to send a reset link. The answer is the same whether or
  /// not that address has an account, which is the server's choice and the
  /// right one; a failure here means the mail itself could not go out.
  /// Returns null when the server took it, or a message when it did not.
  Future<String?> askReset(String email) async {
    try {
      final http.Response r = await http
          .post(
            Uri.parse('$kApiOrigin/api/auth/forgot'),
            headers: <String, String>{'content-type': 'application/json'},
            body: jsonEncode(<String, String>{'email': email}),
          )
          .timeout(const Duration(seconds: 20));
      if (r.statusCode == 200) return null;
      return 'mailfail';
    } catch (_) {
      return 'unreachable';
    }
  }

  /// Sets a new account password with the token the code handed back. This is
  /// the same endpoint the web build's reset link uses; nothing about it
  /// changes for the code path.
  Future<String?> resetPassword(String token, String password) async {
    try {
      final http.Response r = await http
          .post(
            Uri.parse('$kApiOrigin/api/auth/reset'),
            headers: <String, String>{'content-type': 'application/json'},
            body: jsonEncode(<String, String>{
              'token': token,
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 20));
      if (r.statusCode == 200) return null;
      final dynamic body = r.body.isEmpty ? null : jsonDecode(r.body);
      final Map<String, dynamic> j = body is Map<String, dynamic>
          ? body
          : <String, dynamic>{};
      return (j['error'] as String?) ?? 'resetfailed';
    } catch (_) {
      return 'unreachable';
    }
  }

  /// Asks the server to mail a six digit code for resetting the app passcode.
  /// The destination is the address on the account, never one typed on the
  /// screen; a signed-out caller is told the same thing whether or not that
  /// address has an account, which is the server's deliberate choice.
  Future<ResetStart> resetStart(String email) async {
    try {
      final http.Response r = await http
          .post(
            Uri.parse('$kApiOrigin/api/verify/start'),
            headers: <String, String>{'content-type': 'application/json'},
            body: jsonEncode(<String, String>{
              'purpose': 'reset',
              'email': email,
            }),
          )
          .timeout(const Duration(seconds: 20));
      final dynamic body = r.body.isEmpty ? null : jsonDecode(r.body);
      final Map<String, dynamic> j = body is Map<String, dynamic>
          ? body
          : <String, dynamic>{};
      if (r.statusCode == 200) {
        return ResetStart(
          ok: true,
          retryAfter: (j['retryAfter'] as num?)?.toInt() ?? 60,
          expiresIn: (j['expiresIn'] as num?)?.toInt() ?? 600,
        );
      }
      return ResetStart(
        ok: false,
        code: j['code'] as String?,
        message: j['error'] as String?,
      );
    } catch (_) {
      return const ResetStart(ok: false, unreachable: true);
    }
  }

  /// Checks a code. On success the body carries the one-time token that proves
  /// it is him; the app does not need the password for anything else.
  Future<ResetCheck> resetCheck(String email, String code) async {
    try {
      final http.Response r = await http
          .post(
            Uri.parse('$kApiOrigin/api/verify/check'),
            headers: <String, String>{'content-type': 'application/json'},
            body: jsonEncode(<String, String>{
              'purpose': 'reset',
              'email': email,
              'code': code,
            }),
          )
          .timeout(const Duration(seconds: 20));
      final dynamic body = r.body.isEmpty ? null : jsonDecode(r.body);
      final Map<String, dynamic> j = body is Map<String, dynamic>
          ? body
          : <String, dynamic>{};
      if (r.statusCode == 200 && j['token'] is String) {
        return ResetCheck(
          ok: true,
          token: j['token'] as String,
          expiresIn: (j['expiresIn'] as num?)?.toInt() ?? 1800,
        );
      }
      return ResetCheck(
        ok: false,
        code: j['code'] as String?,
        message: j['error'] as String?,
        attemptsLeft: (j['attemptsLeft'] as num?)?.toInt() ?? -1,
        retryAfter: (j['retryAfter'] as num?)?.toInt() ?? -1,
      );
    } catch (_) {
      return const ResetCheck(ok: false, unreachable: true);
    }
  }

  /// Reads the account's data. Read-only: nothing is written back, so a load
  /// can never change what is on the server.
  /// Reads the account's own record. The badge on the profile comes from here
  /// and nowhere else: the ledger's settings are his data, not the server's
  /// word about his address.
  Future<MeResult> fetchMe(String token) async {
    try {
      final http.Response r = await http
          .get(
            Uri.parse('$apiOrigin/api/auth/me'),
            headers: <String, String>{
              'authorization': 'Bearer $token',
              'accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 20));
      if (r.statusCode == 200) {
        final dynamic body = r.body.isEmpty ? null : jsonDecode(r.body);
        final Map<String, dynamic> j = body is Map<String, dynamic>
            ? body
            : <String, dynamic>{};
        return MeResult(
          ok: true,
          email: j['email'] is String ? j['email'] as String : '',
          username: j['username'] is String ? j['username'] as String : '',
          verified: j['verified'] == true,
          hasVerified: j.containsKey('verified'),
        );
      }
      if (r.statusCode == 401) return const MeResult(deadToken: true);
      return const MeResult(unreachable: true);
    } catch (_) {
      return const MeResult(unreachable: true);
    }
  }

  Future<DataResult> fetchData(String token) async {
    try {
      final http.Response r = await http
          .get(
            Uri.parse('$apiOrigin/api/data'),
            headers: <String, String>{
              'authorization': 'Bearer $token',
              'accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 20));
      if (r.statusCode == 200) {
        final dynamic body = r.body.isEmpty ? null : jsonDecode(r.body);
        if (body is Map<String, dynamic> &&
            body['data'] is Map<String, dynamic>) {
          final int rev = (body['rev'] as num?)?.toInt() ?? -1;
          return DataResult(payload: body, rev: rev);
        }
        return const DataResult(
          message:
              'The account answered with something this build does not read.',
        );
      }
      if (r.statusCode == 401)
        return const DataResult(
          deadToken: true,
          message: 'That session is no longer valid.',
        );
      return DataResult(
        message: 'The account did not answer with data (${r.statusCode}).',
      );
    } catch (_) {
      return const DataResult(unreachable: true);
    }
  }

  /// Writes the merged ledger back with the revision it was read at. A 409 is
  /// not a failure: it means another device wrote first, and the server's copy
  /// comes back so the caller can merge and put again.
  Future<DataResult> putData(
    String token, {
    required int base,
    required Map<String, dynamic> data,
  }) async {
    try {
      final http.Response r = await http
          .put(
            Uri.parse('$apiOrigin/api/data'),
            headers: <String, String>{
              'authorization': 'Bearer $token',
              'content-type': 'application/json',
              'accept': 'application/json',
            },
            body: jsonEncode(<String, dynamic>{'base': base, 'data': data}),
          )
          .timeout(const Duration(seconds: 25));
      if (r.statusCode == 200 || r.statusCode == 201) {
        final dynamic body = r.body.isEmpty ? null : jsonDecode(r.body);
        final int rev = body is Map<String, dynamic>
            ? ((body['rev'] as num?)?.toInt() ?? -1)
            : -1;
        return DataResult(
          payload: body is Map<String, dynamic> ? body : <String, dynamic>{},
          rev: rev,
        );
      }
      if (r.statusCode == 409) {
        final dynamic body = r.body.isEmpty ? null : jsonDecode(r.body);
        final Map<String, dynamic> serverData =
            body is Map<String, dynamic> && body['data'] is Map<String, dynamic>
            ? body['data'] as Map<String, dynamic>
            : <String, dynamic>{};
        final int rev = body is Map<String, dynamic>
            ? ((body['rev'] as num?)?.toInt() ?? -1)
            : -1;
        return DataResult(
          conflict: true,
          conflictData: serverData,
          conflictRev: rev,
          message: 'Another device wrote first.',
        );
      }
      if (r.statusCode == 401)
        return const DataResult(
          deadToken: true,
          message: 'That session is no longer valid.',
        );
      return DataResult(
        message: 'The account did not accept the save (${r.statusCode}).',
      );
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

/// The email verifier, spoken to the deployed server.
///
/// It uses the two verification endpoints this build has seen answer: start
/// and check. The purpose it sends is `signup`, which is the one the app is
/// doing when it shows this screen. The server is free to refuse that purpose;
/// when it does, the screen shows the server's own words rather than inventing
/// a success. Nothing here reports verified without the server saying so.
class ApiVerifier implements EmailVerifier {
  const ApiVerifier();

  Future<VerifyResult> _start(String address) async {
    try {
      final http.Response r = await http
          .post(
            Uri.parse('$kApiOrigin/api/verify/start'),
            headers: <String, String>{'content-type': 'application/json'},
            body: jsonEncode(<String, String>{
              'purpose': 'signup',
              'email': address,
            }),
          )
          .timeout(const Duration(seconds: 20));
      final dynamic body = r.body.isEmpty ? null : jsonDecode(r.body);
      final Map<String, dynamic> j = body is Map<String, dynamic>
          ? body
          : <String, dynamic>{};
      final int retry = j['retryAfter'] is num
          ? (j['retryAfter'] as num).toInt()
          : 60;
      final int expires = j['expiresIn'] is num
          ? (j['expiresIn'] as num).toInt()
          : 600;
      if (r.statusCode == 200 && j['ok'] == true) {
        return VerifyResult(
          VerifyState.codeSent,
          retryAfter: retry,
          expiresIn: expires,
        );
      }
      return VerifyResult(
        VerifyState.refused,
        message:
            (j['error'] as String?) ??
            (j['message'] as String?) ??
            'the server refused (${r.statusCode})',
        retryAfter: retry,
      );
    } catch (_) {
      return const VerifyResult(VerifyState.unreachable);
    }
  }

  @override
  Future<VerifyResult> requestCode(String address) => _start(address.trim());

  @override
  Future<VerifyResult> submitCode(String address, String code) async {
    try {
      final http.Response r = await http
          .post(
            Uri.parse('$kApiOrigin/api/verify/check'),
            headers: <String, String>{'content-type': 'application/json'},
            body: jsonEncode(<String, String>{
              'purpose': 'signup',
              'email': address.trim(),
              'code': code.trim(),
            }),
          )
          .timeout(const Duration(seconds: 20));
      final dynamic body = r.body.isEmpty ? null : jsonDecode(r.body);
      final Map<String, dynamic> j = body is Map<String, dynamic>
          ? body
          : <String, dynamic>{};
      if (r.statusCode == 200 && j['verified'] == true) {
        return const VerifyResult(VerifyState.verified);
      }
      return VerifyResult(
        VerifyState.refused,
        message:
            (j['error'] as String?) ??
            (j['message'] as String?) ??
            'the code was not accepted (${r.statusCode})',
      );
    } catch (_) {
      return const VerifyResult(VerifyState.unreachable);
    }
  }

  @override
  Future<VerifyResult> status(String address) async =>
      const VerifyResult(VerifyState.none);
}
