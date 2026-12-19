/// The sync's wire half, against a server that answers the account's contract.
///
/// This file deliberately does not start the Flutter test binding: that binding
/// answers every HTTP request with 400, and this is the one part that needs a
/// real socket. The merge itself is covered in sync_test.dart.
import 'dart:convert';
import 'dart:io';

import 'package:moneyday/data/api.dart';
import 'package:moneyday/data/sync.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeAccount {
  FakeAccount({Map<String, dynamic>? data, this.rev = 1})
    : data = data ?? <String, dynamic>{};
  Map<String, dynamic> data;
  int rev;
  int writes = 0;

  /// The body of the last PUT, exactly as it went over the socket.
  Map<String, dynamic>? lastBody;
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
        lastBody = sent;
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

void main() {
  test(
    'read, merge, write: what the device has that the account lacks goes up',
    () async {
      final FakeAccount account = FakeAccount(
        data: <String, dynamic>{
          'accounts': jsonEncode(<dynamic>[
            <String, dynamic>{'id': 'a1', 'name': 'HSBC', 'kind': 'bank'},
          ]),
        },
      );
      apiOriginOverride = await account.start();
      const MoneyApiClient api = MoneyApiClient();

      final DataResult read = await api.fetchData('t');
      expect(read.ok, isTrue);
      final Map<String, dynamic> remote = decodePayload(
        read.payload!['data'] as Map<String, dynamic>,
      );

      // The device holds one entry the account does not have.
      final Map<String, dynamic> local = <String, dynamic>{
        'entries': <dynamic>[
          <String, dynamic>{
            'id': 41,
            'date': '2026-12-14',
            'amount': 250.0,
            'merchant': 'SPINNEYS',
          },
        ],
      };
      final Map<String, dynamic> merged = mergePayload(local, remote);
      expect(payloadDiffers(merged, remote), isTrue);

      final DataResult wrote = await api.putData(
        't',
        base: read.rev,
        data: encodePayload(merged),
      );
      expect(wrote.ok, isTrue);
      expect(account.writes, 1);
      final List<dynamic> rows = jsonDecode(
        account.data['money-tracker.entries.v1'] as String,
      ) as List<dynamic>;
      expect(rows.length, 1, reason: 'his entry reached the account');
      expect((rows.single as Map<String, dynamic>)['merchant'], 'SPINNEYS');

      apiOriginOverride = '';
      await account.stop();
    },
  );

  test(
    'the wire body carries the account\'s seven keys, each a JSON string',
    () async {
      final FakeAccount account = FakeAccount();
      apiOriginOverride = await account.start();
      const MoneyApiClient api = MoneyApiClient();

      final Map<String, dynamic> local = <String, dynamic>{
        'accounts': <dynamic>[
          <String, dynamic>{'id': 'a1', 'name': 'HSBC'},
        ],
        'entries': <dynamic>[
          <String, dynamic>{'id': 1, 'amount': 10.0},
        ],
        'categories': <dynamic>[
          <String, dynamic>{'id': 'c1', 'name': 'Food'},
        ],
        'bills': <dynamic>[],
        'budgets': <dynamic>[
          <String, dynamic>{'id': 'b1', 'amount': 500},
        ],
        'goals': <dynamic>[],
        'settings': <String, dynamic>{'currency': 'EGP'},
      };
      final DataResult wrote = await api.putData(
        't',
        base: 1,
        data: encodePayload(local),
      );
      expect(wrote.ok, isTrue);

      final Map<String, dynamic> data =
          account.lastBody!['data'] as Map<String, dynamic>;
      expect(data.length, 7, reason: 'all seven go up, empty lists included');
      expect(
        data.keys.toSet(),
        <String>{
          'money-tracker.accounts.v1',
          'money-tracker.bills.v1',
          'money-tracker.budgets.v1',
          'money-tracker.categories.v1',
          'money-tracker.entries.v1',
          'money-tracker.goals.v1',
          'money-tracker.settings.v1',
        },
        reason: 'the account keeps these exact names and drops anything else without an error',
      );
      for (final MapEntry<String, dynamic> e in data.entries) {
        expect(
          e.value,
          isA<String>(),
          reason: '${e.key} must be a string or the server drops it',
        );
      }
      // And what comes back reads as the ledger's own names again.
      final Map<String, dynamic> back = decodePayload(data);
      expect(back.keys.toSet(), <String>{
        'accounts',
        'bills',
        'budgets',
        'categories',
        'entries',
        'goals',
        'settings',
      });
      expect((back['entries'] as List<dynamic>).single, containsPair('id', 1));

      apiOriginOverride = '';
      await account.stop();
    },
  );

  test('a 409 comes back with the newer copy and the retry lands', () async {
    final FakeAccount account = FakeAccount(data: <String, dynamic>{});
    apiOriginOverride = await account.start();
    const MoneyApiClient api = MoneyApiClient();
    final DataResult read = await api.fetchData('t');

    // Another device writes after this one read the revision.
    account.data = <String, dynamic>{
      'entries': jsonEncode(<dynamic>[
        <String, dynamic>{'id': 99, 'date': '2026-12-15', 'amount': 5.0},
      ]),
    };
    account.rev = 3;

    final Map<String, dynamic> local = <String, dynamic>{
      'entries': <dynamic>[
        <String, dynamic>{'id': 1, 'date': '2026-12-14', 'amount': 10.0},
      ],
    };
    final DataResult first = await api.putData(
      't',
      base: read.rev,
      data: encodePayload(
        mergePayload(
          local,
          decodePayload(read.payload!['data'] as Map<String, dynamic>),
        ),
      ),
    );
    expect(first.conflict, isTrue);
    expect(first.conflictRev, 3);

    final Map<String, dynamic> mergedAgain = mergePayload(
      local,
      decodePayload(first.conflictData!),
    );
    final DataResult second = await api.putData(
      't',
      base: first.conflictRev,
      data: encodePayload(mergedAgain),
    );
    expect(second.ok, isTrue);
    final List<dynamic> rows = jsonDecode(
      account.data['money-tracker.entries.v1'] as String,
    ) as List<dynamic>;
    expect(rows.length, 2, reason: 'their row and his row both survive');

    apiOriginOverride = '';
    await account.stop();
  });
}
