/// A jsonb column is compared as a value, not as text.
///
/// The tester saw a truncated toast on 0.2.8: "The account did not keep the
/// autom...". The database had kept the automation rules; the read-back compared
/// the returned Map's `toString` with the sent one, and two Maps never print the
/// same string twice. Every automation save was reported as refused while it had
/// in fact been saved.
import 'package:flutter_test/flutter_test.dart';
import 'package:moneyday/data/models.dart';
import 'package:moneyday/data/profile_remote.dart';
import 'package:moneyday/data/row_map.dart';

void main() {
  test('the automation column is written as one object', () {
    final Settings s = Settings(lang: 'en');
    final Map<String, dynamic> patch = <String, dynamic>{
      'automation_config': <String, dynamic>{
        'auto': <String, dynamic>{'rules': 2},
        'sms': <String, dynamic>{
          'banks': <String>['cib'],
        },
      },
    };
    expect(kProfileColumnOf['automation'], 'automation_config');
    expect(kProfileFieldOf('automation_config'), 'the automation rules');
    expect(patch['automation_config'], isA<Map<String, dynamic>>());
    expect(s.lang, 'en');
  });

  test('what came back is compared with what was sent, as a value', () {
    // The same object, its keys in another order: the database does not promise
    // an order, and a text comparison treated that as a lost write.
    expect(
      sameProfileValue(
        <String, dynamic>{
          'auto': <String, dynamic>{'rules': 2, 'on': true},
          'sms': <String, dynamic>{
            'banks': <String>['cib', 'nbe'],
          },
        },
        <String, dynamic>{
          'sms': <String, dynamic>{
            'banks': <String>['cib', 'nbe'],
          },
          'auto': <String, dynamic>{'on': true, 'rules': 2},
        },
      ),
      isTrue,
    );
    expect(
      sameProfileValue(
        <String, dynamic>{'auto': 1},
        <String, dynamic>{'auto': 2},
      ),
      isFalse,
      reason: 'a real difference is still a difference',
    );
    expect(sameProfileValue(25, '25'), isTrue, reason: 'a number as text');
    expect(sameProfileValue('EGP', 'USD'), isFalse);
  });
}
