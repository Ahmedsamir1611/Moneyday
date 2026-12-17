/// A budget he types has to reach the account and come back the same.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/sync.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _accountCopy() => <String, dynamic>{
  'money-tracker.settings.v1': jsonEncode(<String, dynamic>{'monthStart': 25}),
  'money-tracker.accounts.v1': jsonEncode(<dynamic>[
    <dynamic>['a1', 'Cash', 'cash', 50.0, ''],
  ]),
  'money-tracker.categories.v1': jsonEncode(<dynamic>[
    <dynamic>['food', 'Food', 'الأكل', '', 'dining'],
    <dynamic>['groceries', 'Groceries', 'بقالة', 'food', 'cart'],
  ]),
  'money-tracker.entries.v1': jsonEncode(<dynamic>[]),
  'money-tracker.bills.v1': jsonEncode(<dynamic>[]),
  'money-tracker.budgets.v1': jsonEncode(<String, dynamic>{
    'groceries': 3000.0,
  }),
  'money-tracker.goals.v1': jsonEncode(<dynamic>[]),
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a budget edit reaches the payload and survives a reopen', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: 'account',
    });
    final MoneyStore s = MoneyStore();
    await s.load();
    final Map<String, dynamic> raw = _accountCopy();
    final Map<String, dynamic> decoded = decodePayload(raw);
    s.noteAccountCopy(decoded);
    s.data = MoneyStore.fromPayload(decoded);

    final double before = s.data.budgets['groceries'] ?? -1;
    await s.saveBudgets(<String, double>{'groceries': 5000});
    final double after = s.data.budgets['groceries'] ?? -1;

    final Map<String, dynamic> out = payloadForWrite(
      rawRemote: raw,
      decodedRemote: decoded,
      local: s.localPayloadForAccount(),
      newRows: s.newRows,
      categoriesChanged: s.categoriesDirty,
      settingsChanged: s.settingsChanged,
      budgetsChanged: s.budgetsDirty,
    );
    final Map<String, dynamic> written = jsonDecode(
      out['money-tracker.budgets.v1'] as String,
    ) as Map<String, dynamic>;

    // Reopen: what the app would hold after reading the account back.
    final MoneyData reopened = MoneyStore.fromPayload(decodePayload(out));
    final double afterReopen = reopened.budgets['groceries'] ?? -1;

    expect(before, 3000);
    expect(after, 5000);
    expect(written['groceries'], 5000, reason: 'the account copy carries it');
    expect(afterReopen, 5000, reason: 'and it survives a reopen');
  });

  test('a budget he erases stays erased', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      MoneyStore.kSession: 'account',
    });
    final MoneyStore s = MoneyStore();
    await s.load();
    final Map<String, dynamic> raw = _accountCopy();
    final Map<String, dynamic> decoded = decodePayload(raw);
    s.noteAccountCopy(decoded);
    s.data = MoneyStore.fromPayload(decoded);
    expect(s.data.budgets['groceries'], 3000);

    // He clears the field and saves: the category is gone from the map.
    await s.saveBudgets(<String, double>{});

    final Map<String, dynamic> out = payloadForWrite(
      rawRemote: raw,
      decodedRemote: decoded,
      local: s.localPayloadForAccount(),
      newRows: s.newRows,
      categoriesChanged: s.categoriesDirty,
      settingsChanged: s.settingsChanged,
      budgetsChanged: s.budgetsDirty,
    );
    final Map<String, dynamic> written = jsonDecode(
      out['money-tracker.budgets.v1'] as String,
    ) as Map<String, dynamic>;
    final MoneyData reopened = MoneyStore.fromPayload(decodePayload(out));

    expect(
      written.containsKey('groceries'),
      isFalse,
      reason: 'the removed budget must not be written back',
    );
    expect(
      reopened.budgets.containsKey('groceries'),
      isFalse,
      reason: 'and it must not come back on the next read',
    );
  });
}
