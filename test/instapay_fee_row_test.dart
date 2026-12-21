/// The InstaPay fee switch is part of the account's row, not only of the
/// phone's own document: what the editor saves is what the next launch reads
/// back from the account.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/ledger.dart';
import 'package:moneyday/data/row_map.dart';

Account _account({required bool fee}) => Account(
  id: 'a1',
  name: 'QNB',
  kind: 'bank',
  currency: 'EGP',
  opening: 100,
  addInstapayFee: fee,
);

void main() {
  test('the fee switch survives the row it is written to', () {
    for (final bool fee in <bool>[true, false]) {
      final Row row = accountRow(_account(fee: fee));
      expect(row['add_instapay_fee'], fee, reason: 'written to the row');
      final Account back = accountFromRow(row);
      expect(
        back.addInstapayFee,
        fee,
        reason: 'read back from the row with the same value',
      );
    }
  });

  test('a row written before the column existed reads as off, not as null', () {
    final Row row = accountRow(_account(fee: false))..remove('add_instapay_fee');
    expect(accountFromRow(row).addInstapayFee, isFalse);
  });

  test('the rest of the account is unchanged by the new column', () {
    final Row row = accountRow(_account(fee: true));
    expect(row['name'], 'QNB');
    expect(row['kind'], 'bank');
    expect(row['currency'], 'EGP');
    final Account back = accountFromRow(row);
    expect(back.name, 'QNB');
    expect(back.kind, 'bank');
    expect(back.opening, 100);
    expect(back.currency, 'EGP');
  });
}
