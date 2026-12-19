/// A second account on the same phone opened on the first one's picture.
///
/// The names were already scoped, so that account read "Add your name" - and
/// under it the first account's photo. Two reasons: the picture's key was kept
/// beside the session and cleared with the names it was not part of, and the
/// pictures themselves all lived in one folder on the phone. Both are fixed
/// here: the key goes with the account's data, and the folder is named for the
/// account whose document the phone holds.
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/account_scope.dart';
import 'package:moneyday/data/attachments.dart';
import 'package:moneyday/data/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String kA = 'user2@example.com';
const String kB = 'user1@example.com';

Future<MoneyStore> _phoneHoldingA() async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    kDocOwner: kA,
    MoneyStore.kEmail: kA,
    MoneyStore.kToken: 'token-a',
    MoneyStore.kSession: 'account',
    MoneyStore.kProfile: jsonEncode(<String, String>{
      'name': 'Ahmed',
      'phone': '01000000000',
      'avatar': 'pABC123',
    }),
  });
  final MoneyStore s = MoneyStore();
  await s.load();
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the picture folder is named for the account', () {
    test('two accounts never share a folder', () {
      expect(attachmentScopeFor(kA), isNot(attachmentScopeFor(kB)));
    });

    test(
      'a folder name is safe on the phone and does not spell the address',
      () {
        final String scope = attachmentScopeFor(kA);
        expect(scope, matches(RegExp(r'^[a-z0-9]+$')));
        expect(scope.contains('@'), isFalse);
        expect(scope.contains('ahmed'), isFalse);
      },
    );

    test('case and spaces do not make a second account', () {
      expect(attachmentScopeFor(' A@X.com '), attachmentScopeFor('a@x.com'));
    });

    test('a phone with no account keeps the phone\'s own folder', () {
      expect(attachmentScopeFor(''), 'local');
      expect(attachmentScopeFor('   '), 'local');
      setAttachmentScope('');
      expect(attachmentScope, 'local');
    });
  });

  group('a second account on the same phone', () {
    test('opens with no picture, and the first one\'s key is gone', () async {
      final MoneyStore s = await _phoneHoldingA();
      expect(s.avatarKey, 'pABC123', reason: 'his own photo, as stored');
      expect(attachmentScope, attachmentScopeFor(kA));

      s.accountEmail = kB;
      s.addressBeforeSignIn = kA;
      await s.scopeDocumentToAccount();

      expect(s.avatarKey, '', reason: 'the next account has no picture');
      expect(s.data.settings.name, '');
      expect(
        attachmentScope,
        attachmentScopeFor(kB),
        reason: 'and it reads a different folder',
      );
    });

    test('the save that follows does not write the first key back', () async {
      final MoneyStore s = await _phoneHoldingA();
      s.accountEmail = kB;
      s.addressBeforeSignIn = kA;
      await s.scopeDocumentToAccount();
      await s.setProfile(name: 'Ahmed M');
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String stored = prefs.getString(MoneyStore.kProfile) ?? '';
      expect(stored.contains('pABC123'), isFalse);
      expect(stored.contains('Ahmed M'), isTrue);
    });

    test(
      'signing out keeps his own photo, and the next account does not',
      () async {
        final MoneyStore s = await _phoneHoldingA();
        await s.signOut();
        expect(s.avatarKey, 'pABC123');
        expect(
          attachmentScope,
          attachmentScopeFor(kA),
          reason: 'the phone is still his',
        );
      },
    );
  });

  group('what the store is asked for', () {
    late List<Map<Object?, Object?>> calls;

    setUp(() {
      calls = <Map<Object?, Object?>>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('moneyday/files'), (
            MethodCall call,
          ) async {
            calls.add(<Object?, Object?>{
              'method': call.method,
              'args': call.arguments,
            });
            if (call.method == 'pickImage') {
              return <String, Object?>{
                'key': 'pNEW1',
                'w': 100,
                'h': 100,
                'bytes': 10,
              };
            }
            return null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('moneyday/files'),
            null,
          );
    });

    test('a read asks the phone for the current account\'s folder', () async {
      setAttachmentScope(attachmentScopeFor(kA));
      await readPicture('pKEY1');
      setAttachmentScope(attachmentScopeFor(kB));
      await readPicture('pKEY1');
      final List<Object?> scopes = <Object?>[
        for (final Map<Object?, Object?> c in calls)
          (c['args'] as Map<Object?, Object?>?)?['scope'],
      ];
      expect(scopes, <Object?>[attachmentScopeFor(kA), attachmentScopeFor(kB)]);
    });

    test(
      'a new picture is written into the current account\'s folder',
      () async {
        setAttachmentScope(attachmentScopeFor(kB));
        final PickedPicture got = await pickPicture();
        expect(got.key, 'pNEW1');
        expect(
          (calls.single['args'] as Map<Object?, Object?>)['scope'],
          attachmentScopeFor(kB),
        );
      },
    );

    test('a removal names the folder too', () async {
      setAttachmentScope(attachmentScopeFor(kB));
      await deletePicture('pKEY1');
      expect(calls.single['method'], 'deleteAttachment');
      expect(
        (calls.single['args'] as Map<Object?, Object?>)['scope'],
        attachmentScopeFor(kB),
      );
    });
  });
}
