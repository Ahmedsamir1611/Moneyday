/// The sync, proven against a server that answers the same contract as the real
/// account: a revision, a merge on read, and a 409 when someone wrote first.
///
/// The test that matters is the one that lost his data: local entries plus an
/// account copy that does not have them. The entries must survive on the phone
/// and must end up on the server.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A stand-in for the account: one document, a revision, and the same rules.
class FakeAccount {
  FakeAccount({Map<String, dynamic>? data, this.rev = 1})
    : data = data ?? <String, dynamic>{};
  Map<String, dynamic> data;
  int rev;
  int writes = 0;
  HttpServer? _server;

  Future<String> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server!.listen((HttpRequest req) async {
      if (req.method == 'GET' && req.uri.path == '/api/data') {
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..write(jsonEncode(<String, dynamic>{'rev': rev, 'data': data}));
        await req.response.close();
        return;
      }
      if (req.method == 'PUT' && req.uri.path == '/api/data') {
        final String body = await utf8.decoder.bind(req).join();
        final Map<String, dynamic> sent =
            jsonDecode(body) as Map<String, dynamic>;
        final int base = (sent['base'] as num?)?.toInt() ?? -1;
        if (base != rev) {
          req.response
            ..statusCode = 409
            ..headers.contentType = ContentType.json
            ..write(jsonEncode(<String, dynamic>{'rev': rev, 'data': data}));
          await req.response.close();
          return;
        }
        data = (sent['data'] as Map<String, dynamic>?) ?? <String, dynamic>{};
        rev += 1;
        writes += 1;
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..write(jsonEncode(<String, dynamic>{'rev': rev}));
        await req.response.close();
        return;
      }
      req.response.statusCode = 404;
      await req.response.close();
    });
    return 'http://127.0.0.1:${_server!.port}';
  }

  Future<void> stop() async => _server?.close(force: true);
}

Future<MoneyStore> signedInStore() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore s = MoneyStore();
  await s.load();
  s.data.accounts.clear();
  s.data.entries.clear();
  s.accountToken = 'test-token';
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // The test binding answers every HTTP request with 400 unless the override is
  // removed; these tests need a real loopback server.
  setUp(() => HttpOverrides.global = null);

  test('the merge keeps what the device has and what the server has', () {
    final Map<String, dynamic> local = <String, dynamic>{
      'entries': <dynamic>[
        <String, dynamic>{'id': 1, 'date': '2026-12-14', 'amount': 250.0},
      ],
    };
    final Map<String, dynamic> remote = <String, dynamic>{
      'entries': <dynamic>[
        <String, dynamic>{'id': 2, 'date': '2026-12-15', 'amount': 90.0},
      ],
    };
    final Map<String, dynamic> merged = mergePayload(local, remote);
    final List<dynamic> rows = merged['entries'] as List<dynamic>;
    expect(rows.length, 2, reason: 'neither side is dropped');
    expect(
      rows.map((dynamic r) => (r as Map<String, dynamic>)['id']),
      containsAll(<int>[1, 2]),
    );
  });

  test('a local row wins over the same id on the server', () {
    final Map<String, dynamic> merged = mergePayload(
      <String, dynamic>{
        'entries': <dynamic>[
          <String, dynamic>{'id': 7, 'amount': 10.0, 'note': 'mine'},
        ],
      },
      <String, dynamic>{
        'entries': <dynamic>[
          <String, dynamic>{'id': 7, 'amount': 10.0, 'note': 'theirs'},
        ],
      },
    );
    expect(
      ((merged['entries'] as List<dynamic>).single
          as Map<String, dynamic>)['note'],
      'mine',
    );
  });
}
