/// Reading the account in pages.
///
/// The pull asks for rows newer than a watermark, 500 at a time, and moves the
/// watermark to the newest stamp it saw. Rows that share a stamp are the ones a
/// bulk write makes - an import writes ten in one statement, and every one of
/// them carries the same `updated_at` - so a page that ends inside such a group
/// leaves the rest of the group behind, and the watermark then skips it for
/// good. What the screens show after that is a month with part of its rows.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/ledger.dart' as ld;
import 'package:moneyday/data/remote.dart';
import 'package:moneyday/data/sync_engine.dart';

/// The database as PostgREST answers it: `updated_at > since`, ordered by it,
/// at most `limit` rows.
class _Paged implements Remote {
  _Paged(this.rows);

  final List<ld.Row> rows;
  int calls = 0;

  @override
  Future<List<ld.Row>> selectSince(String table, String sinceIso,
      {int limit = 500, String? sinceId}) async {
    calls++;
    if (table != 'entries') return <ld.Row>[];
    // A timestamp comparison, the way the database does it, not a string one.
    final DateTime since = DateTime.tryParse(sinceIso) ?? DateTime.utc(2000);
    // The pair (updated_at, id), the way the server pages it.
    bool after(ld.Row r) {
      final DateTime at = DateTime.parse('${r['updated_at']}');
      if (at.isAfter(since)) return true;
      if (at.isBefore(since)) return false;
      return sinceId != null && '${r['id']}'.compareTo(sinceId) > 0;
    }

    final List<ld.Row> matching = <ld.Row>[
      for (final ld.Row r in rows)
        if (after(r)) r,
    ]..sort((ld.Row a, ld.Row b) {
        final int byTime = DateTime.parse('${a['updated_at']}')
            .compareTo(DateTime.parse('${b['updated_at']}'));
        return byTime != 0 ? byTime : '${a['id']}'.compareTo('${b['id']}');
      });
    return matching.take(limit).toList();
  }

  @override
  Future<ld.Row?> selectOne(String table, ld.Row match) async => null;
  @override
  Future<ld.Row?> insert(String table, ld.Row row) async => row;
  @override
  Future<ld.Row?> update(String t, ld.Row m, ld.Row p, int rev) async => null;
  @override
  Future<ld.Row?> upsert(String t, ld.Row r, String c) async => r;
}

ld.Row _row(int i, String stamp) => <String, dynamic>{
  'id': 'id-$i',
  'occurred_on': '2026-12-01',
  'kind': 'out',
  'amount': 10,
  'account_id': 'a1',
  'source': 'sms',
  'rev': 1,
  'updated_at': stamp,
};

void main() {
  test('a page that ends inside one timestamp does not lose the rest', () async {
    // 600 rows, and the last 200 of them were written in one statement: the
    // same `updated_at` for all of them.
    final List<ld.Row> rows = <ld.Row>[
      for (int i = 0; i < 400; i++) _row(i, '2026-12-20T09:00:${(i ~/ 7).toString().padLeft(2, '0')}Z'),
      for (int i = 400; i < 600; i++) _row(i, '2026-12-22T10:00:00Z'),
    ];
    final _Paged server = _Paged(rows);
    final ld.Ledger ledger = ld.Ledger();
    final SyncEngine engine = SyncEngine(ledger: ledger, remote: server);
    final SyncReport rep = await engine.sync();
    print('calls=${server.calls} pulled=${rep.pulled} err=${rep.error}');
    print('visible=${ledger.visible('entries').length} '
        'table=${ledger.table('entries').length}');

    expect(
      ledger.visible('entries').length,
      600,
      reason: 'every row of the account is in the ledger, none left behind',
    );
  });
}
