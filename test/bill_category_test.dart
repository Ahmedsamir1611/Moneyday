import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/store.dart';
import 'package:moneyday/data/taxonomy.dart';

Future<MoneyStore> freshStore() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MoneyStore store = MoneyStore();
  await store.load();
  if (store.data.categories.isEmpty) {
    for (final CatSeed seed in kCategoryTree) {
      store.data.categories.add(
        Category(
          id: seed.id,
          en: seed.en,
          ar: seed.ar,
          group: seed.parent,
          icon: seed.icon,
        ),
      );
    }
  }
  return store;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'a bill payment carries the bill\'s own category, not the first one',
    () async {
      final MoneyStore store = await freshStore();
      await store.upsertBill(
        Bill(id: 'b1', name: 'Rent', amount: 3000, day: 1, categoryId: 'rent'),
      );
      final Bill bill = store.data.bills.firstWhere((Bill b) => b.id == 'b1');
      final Entry entry = (await store.payBill(
        bill,
        accountId: 'a1',
        amount: 3000,
        date: '2026-12-16',
      ))!;
      expect(entry.categoryId, 'rent', reason: 'the bill knew what it was for');
      expect(
        entry.categoryId,
        isNot('food'),
        reason: 'the old fallback filed rent under food',
      );
    },
  );

  test(
    'a bill made before bills carried a category finds one from its name',
    () async {
      final MoneyStore store = await freshStore();
      await store.upsertBill(
        Bill(id: 'b2', name: 'Internet', amount: 450, day: 18),
      );
      final Bill bill = store.data.bills.firstWhere((Bill b) => b.id == 'b2');
      final Entry entry = (await store.payBill(
        bill,
        accountId: 'a1',
        amount: 450,
        date: '2026-12-18',
      ))!;
      expect(entry.categoryId, 'internet');
    },
  );

  test(
    'a bill nothing recognises stays uncategorised rather than guessing',
    () async {
      final MoneyStore store = await freshStore();
      await store.upsertBill(Bill(id: 'b3', name: 'Zzzz', amount: 90, day: 5));
      final Bill bill = store.data.bills.firstWhere((Bill b) => b.id == 'b3');
      final Entry entry = (await store.payBill(
        bill,
        accountId: 'a1',
        amount: 90,
        date: '2026-12-05',
      ))!;
      expect(entry.categoryId, '');
    },
  );

  test(
    'a payment saved before the bill had a category takes it, once',
    () async {
      final MoneyStore store = await freshStore();
      await store.upsertBill(
        Bill(id: 'b5', name: 'Rent', amount: 3000, day: 1, categoryId: 'rent'),
      );
      store.data.entries.add(
        Entry(
          id: '1',
          date: '2026-12-16',
          amount: 3000,
          type: 'out',
          categoryId: 'food',
          accountId: 'a1',
          merchant: 'Rent',
          month: '2026-12',
          billId: 'b5',
        ),
      );
      store.adoptBillCategories();
      expect(
        store.data.entries.firstWhere((Entry e) => e.billId == 'b5').categoryId,
        'rent',
      );
      expect(store.billCategoriesAdopted, 1);
      store.adoptBillCategories();
      expect(store.billCategoriesAdopted, 0);
    },
  );

  test('the bill category survives a restart', () async {
    final MoneyStore store = await freshStore();
    await store.upsertBill(
      Bill(id: 'b4', name: 'Rent', amount: 3000, day: 1, categoryId: 'rent'),
    );
    final MoneyStore again = MoneyStore();
    await again.load();
    final Bill back = again.data.bills.firstWhere((Bill b) => b.id == 'b4');
    expect(back.categoryId, 'rent');
  });
}
