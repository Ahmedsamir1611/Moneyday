/// A picture belongs to its row, and its row belongs to the account.
///
/// The phone keeps a cache and nothing more: what he picked becomes a path on
/// the account the first time its row has an id, and a picture he never opened
/// on this phone is fetched once and cached under a key made from the path.
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/attachments.dart';
import 'package:moneyday/data/picture_cache.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/picture_store.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MoneyStore> _phone() async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    MoneyStore.kSession: 'account',
    MoneyStore.kToken: 'token',
    MoneyStore.kEmail: 'ahmed@example.com',
  });
  final MoneyStore s = MoneyStore();
  await s.load();
  MoneyStore.pushOverride = () async => null;
  MoneyStore.refreshOverride = () async => null;
  s.databaseMode = true;
  pictureUserIdOverride = () => 'user-1';
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    readPictureForTests = (String key) async =>
        Uint8List.fromList(<int>[1, 2, 3]);
  });

  tearDown(() {
    pictureUserIdOverride = null;
    uploadPictureOverride = null;
    downloadPictureOverride = null;
    deletePictureOverride = null;
    readPictureForTests = null;
  });

  test('an entry\'s picture becomes a path on the account', () async {
    final MoneyStore s = await _phone();
    await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 500));
    final List<String> paths = <String>[];
    uploadPictureOverride = (String path, Uint8List bytes) async {
      paths.add(path);
      return path;
    };
    final Entry e = Entry(
      id: 'e1',
      date: '2026-12-19',
      amount: 100,
      type: 'out',
      accountId: 'a1',
      pic: 'pLOCAL',
    );
    await s.upsertEntry(e);
    await s.sendLocalPicturesNow();

    expect(paths, contains('entries/user-1/e1.jpg'));
    final Entry saved = s.data.entries.firstWhere((Entry x) => x.id == 'e1');
    expect(saved.pic, 'entries/user-1/e1.jpg');
  });

  test('a category\'s picture takes the same path shape', () async {
    final MoneyStore s = await _phone();
    uploadPictureOverride = (String path, Uint8List bytes) async => path;
    await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 500));
    await s.setCategoryPicture(s.data.categories.first.id, 'pLOCAL');
    await s.sendLocalPicturesNow();

    final Category c = s.data.categories.first;
    expect(c.pic, 'categories/user-1/${c.id}.jpg');
  });

  test('an account\'s picture takes the same path shape', () async {
    final MoneyStore s = await _phone();
    uploadPictureOverride = (String path, Uint8List bytes) async => path;
    await s.saveAccount(
      Account(id: 'a1', name: 'Cash', opening: 500, pic: 'pLOCAL'),
    );
    await s.sendLocalPicturesNow();

    expect(s.data.accounts.first.pic, 'accounts/user-1/a1.jpg');
  });

  test('a picture already on the account is not sent again', () async {
    final MoneyStore s = await _phone();
    int sent = 0;
    uploadPictureOverride = (String path, Uint8List bytes) async {
      sent++;
      return path;
    };
    await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 500));
    await s.upsertEntry(
      Entry(
        id: 'e1',
        date: '2026-12-19',
        amount: 100,
        type: 'out',
        accountId: 'a1',
        pic: 'entries/user-1/e1.jpg',
      ),
    );
    await s.sendLocalPicturesNow();
    expect(sent, 0);
  });

  test('deleting a row deletes its picture on the account', () async {
    final MoneyStore s = await _phone();
    final List<String> gone = <String>[];
    deletePictureOverride = (String path) async => gone.add(path);
    await s.saveAccount(Account(id: 'a1', name: 'Cash', opening: 500));
    await s.upsertEntry(
      Entry(
        id: 'e1',
        date: '2026-12-19',
        amount: 100,
        type: 'out',
        accountId: 'a1',
        pic: 'entries/user-1/e1.jpg',
      ),
    );
    await s.deleteEntry('e1');
    expect(gone, <String>['entries/user-1/e1.jpg']);
  });

  test(
    'a picture on the account is fetched once and kept in memory only',
    () async {
      clearPictureCache();
      final Uint8List bytes = Uint8List.fromList(<int>[7, 7, 7]);
      int downloads = 0;
      downloadPictureOverride = (String path) async {
        downloads++;
        return bytes;
      };
      readPictureForTests = null;

      expect(await readPicture('entries/user-1/e1.jpg'), bytes);
      expect(await readPicture('entries/user-1/e1.jpg'), bytes);
      expect(downloads, 1, reason: 'the second draw reads memory');
      expect(pictureCacheLength, 1);

      // Another account, or a closed app: nothing stays.
      clearPictureCache();
      expect(pictureCacheLength, 0);
      expect(cachedPicture('entries/user-1/e1.jpg'), isNull);
    },
  );
  test(
    'a path with no account behind it draws nothing rather than failing',
    () async {
      downloadPictureOverride = (String path) async => null;
      readPictureForTests = (String key) async => null;
      expect(await readPicture('entries/user-1/e1.jpg'), isNull);
    },
  );
}
