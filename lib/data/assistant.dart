/// The assistant's door: one request to /api/chat, and the one write it may
/// propose.
///
/// The server owns the answers and the numbers: it reads the account with the
/// caller's own token, computes every figure itself, and checks a proposed
/// entry against the account's real accounts and categories before it comes
/// back. Nothing here decides what is true about his money. This file carries
/// the sentence, and the proposal, and the app does the write through the same
/// store call the add sheet uses, so an entry the assistant made syncs and
/// undoes exactly like one he typed.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api.dart' show apiOrigin;

/// One line of the conversation. The server keeps nothing: the app sends the
/// last few turns with every request, which is why this list lives in memory
/// and nowhere else.
class AssistantTurn {
  const AssistantTurn(this.role, this.content);
  final String role; // user | assistant
  final String content;
}

/// What the assistant proposes to record. Every field has been checked against
/// the account's own rows by the server: the ids are real, the amount is a
/// positive number, the date is a real day near today.
class AssistantAction {
  const AssistantAction({
    required this.type,
    required this.accountId,
    required this.accountName,
    required this.categoryId,
    required this.categoryName,
    required this.amount,
    required this.date,
    required this.merchant,
  });

  final String type; // out | in
  final String accountId;
  final String accountName;
  final String categoryId;
  final String categoryName;
  final double amount;
  final String date; // yyyy-MM-dd
  final String merchant;

  static AssistantAction? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    if (raw['kind'] != 'create_entry') return null;
    final String accountId = raw['account_id'] is String ? raw['account_id'] as String : '';
    final String categoryId = raw['category_id'] is String ? raw['category_id'] as String : '';
    final num? amount = raw['amount'] is num ? raw['amount'] as num : null;
    // A category is not required. The server files an entry under a category
    // only when the account's own history gives one; with no history the entry
    // is still a real entry, and the line under it says "no category". Reading
    // an empty category as a broken answer is what made a sentence with an
    // amount and a merchant come back as "not recorded".
    if (accountId.isEmpty || amount == null) return null;
    return AssistantAction(
      type: raw['type'] == 'in' ? 'in' : 'out',
      accountId: accountId,
      accountName: raw['account_name'] is String ? raw['account_name'] as String : '',
      categoryId: categoryId,
      categoryName: raw['category_name'] is String ? raw['category_name'] as String : '',
      amount: amount.toDouble(),
      date: raw['date'] is String ? raw['date'] as String : '',
      merchant: raw['merchant'] is String ? raw['merchant'] as String : '',
    );
  }
}

/// One answer: what to say, and what (if anything) to record.
class AssistantAnswer {
  const AssistantAnswer({this.reply = '', this.action, this.problem = ''});
  final String reply;
  final AssistantAction? action;

  /// Why the ask did not work, as a code the screen turns into its own words:
  /// 'signedout', 'cap', 'offline' or 'failed'. Never empty when the reply is.
  final String problem;

  bool get ok => problem.isEmpty;
}

class Assistant {
  const Assistant();

  Future<AssistantAnswer> ask({
    required String token,
    required List<AssistantTurn> turns,
    required String lang,
  }) async {
    try {
      final http.Response r = await http
          .post(
            Uri.parse('$apiOrigin/api/chat'),
            headers: <String, String>{
              'authorization': 'Bearer $token',
              'content-type': 'application/json',
              'accept': 'application/json',
            },
            body: jsonEncode(<String, Object?>{
              // The app's own language, said out loud. The reply is drawn on a
              // screen that is already in one language, so the server is told
              // which one rather than left to guess from the sentence: an
              // English app with an Arabic answer in it is the bug he reported.
              'lang': lang == 'ar' ? 'ar' : 'en',
              'messages': <Map<String, String>>[
                for (final AssistantTurn t in turns)
                  <String, String>{'role': t.role, 'content': t.content},
              ],
            }),
          )
          .timeout(const Duration(seconds: 45));
      final dynamic body = r.body.isEmpty ? null : jsonDecode(r.body);
      final Map<String, dynamic> j =
          body is Map<String, dynamic> ? body : <String, dynamic>{};
      if (r.statusCode == 200) {
        return AssistantAnswer(
          reply: j['reply'] is String ? j['reply'] as String : '',
          action: AssistantAction.fromJson(j['action']),
        );
      }
      // A code, not a sentence: the words are the app's to choose, in the
      // language the app is in. A server sentence in the wrong language must
      // never reach the screen.
      if (r.statusCode == 401) return const AssistantAnswer(problem: 'signedout');
      if (r.statusCode == 429) return const AssistantAnswer(problem: 'cap');
      return const AssistantAnswer(problem: 'failed');
    } catch (_) {
      return const AssistantAnswer(problem: 'offline');
    }
  }
}
