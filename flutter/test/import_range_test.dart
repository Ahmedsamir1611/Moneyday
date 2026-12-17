/// The FROM WHEN range has to be in the question the phone is asked, or every
/// range shows him the same counts.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/sms_inbox.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the range reaches the read, and the counts follow it', () async {
    final List<int> asked = <int>[];
    final DateTime now = DateTime.now();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('moneyday/sms'), (
          MethodCall call,
        ) async {
          if (call.method == 'permission') return true;
          if (call.method == 'read') {
            final Map<dynamic, dynamic> args =
                call.arguments as Map<dynamic, dynamic>;
            final int since = (args['since'] as num).toInt();
            asked.add(since);
            // An inbox: two from CIB, one of them old, and one old Telda.
            final List<Map<String, Object>> all = <Map<String, Object>>[
              <String, Object>{
                'address': 'CIB',
                'body': 'CIB: Purchase of EGP 10.00 at X',
                'date': now.millisecondsSinceEpoch,
              },
              <String, Object>{
                'address': 'CIB',
                'body': 'CIB: Purchase of EGP 11.00 at X',
                'date': now
                    .subtract(const Duration(days: 20))
                    .millisecondsSinceEpoch,
              },
              <String, Object>{
                'address': 'Telda',
                'body': 'Telda: EGP 12.00 at Y',
                'date': now
                    .subtract(const Duration(days: 200))
                    .millisecondsSinceEpoch,
              },
            ];
            return <String, Object>{
              'messages': <Map<String, Object>>[
                for (final Map<String, Object> m in all)
                  if (since == 0 || (m['date'] as int) >= since) m,
              ],
              'scanned': all.length,
              'skippedSender': 0,
              'permission': true,
            };
          }
          return null;
        });

    await SmsInbox.refreshPermission();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final List<SmsSenderCount> week = await SmsInbox.scanSenders(
      since: today.subtract(const Duration(days: 6)),
    );
    final List<SmsSenderCount> year = await SmsInbox.scanSenders(
      since: today.subtract(const Duration(days: 364)),
    );

    expect(asked.length, 2);
    expect(asked[0], greaterThan(0), reason: 'the range is in the query');
    expect(
      asked[1],
      lessThan(asked[0]),
      reason: 'a longer range asks for more',
    );
    expect(week.map((SmsSenderCount s) => '${s.address}:${s.count}'), <String>[
      'CIB:1',
    ]);
    expect(year.map((SmsSenderCount s) => '${s.address}:${s.count}'), <String>[
      'CIB:2',
      'Telda:1',
    ]);
  });
}
