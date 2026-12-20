/// What the cold path costs on this machine, step by step.
///
/// The tester's phone opened the app in about five seconds. These are the
/// numbers that can be measured without a device: reading the saved settings,
/// and loading the ledger with a realistic number of rows. The rest of the path
/// - process start, engine warm-up, the biometric prompt - needs the phone.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final int rows in <int>[0, 300, 1200]) {
    test('load with $rows entries', () async {
      final DateTime now = DateTime.now();
      final List<Map<String, dynamic>> entries = <Map<String, dynamic>>[
        for (int i = 0; i < rows; i++)
          <String, dynamic>{
            'id': 'e$i',
            'd': _ymd(now.subtract(Duration(days: i % 60))),
            'a': 20 + i % 300,
            't': i.isEven ? 'out' : 'in',
            'c': 'food',
            'ac': 'a1',
            'm': 'SHOP $i',
            'n': 'a note for row $i that is roughly as long as a real one',
          },
      ];
      SharedPreferences.setMockInitialValues(<String, Object>{
        MoneyStore.kSettings: jsonEncode(<String, dynamic>{
          'lang': 'ar',
          'theme': 'dark',
          'accent': 'indigo',
        }),
        MoneyStore.kAccounts: jsonEncode(<Map<String, dynamic>>[
          <String, dynamic>{'id': 'a1', 'name': 'QNB', 'kind': 'bank'},
        ]),
        MoneyStore.kCategories: jsonEncode(<Map<String, dynamic>>[
          <String, dynamic>{'id': 'food', 'en': 'Food', 'ar': 'الأكل'},
        ]),
        MoneyStore.kEntries: jsonEncode(entries),
      });
      final Stopwatch sw = Stopwatch()..start();
      final MoneyStore store = MoneyStore();
      await store.load();
      sw.stop();
      // ignore: avoid_print
      print('STARTUP load($rows rows) = ${sw.elapsedMilliseconds}ms '
          'read=${store.data.entries.length}');
      expect(store.data.entries.length, rows);
    });
  }
}
