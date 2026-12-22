/// The notice he gets when the automation records something.
///
/// Two rules keep it worth having. It is batched: several messages read in one
/// go become one notice, never one each, because the first sweep after the
/// reader is allowed can write a hundred entries at once and a hundred notices
/// is how a permission gets turned off. And it is quiet about the past: only a
/// message that arrived a few minutes ago speaks up, so a bulk import of old
/// bank messages says nothing at all.
import 'dart:async';

import '../i18n/strings.dart';
import 'format.dart';

/// One entry the automation wrote, with the words the notice needs.
class Wrote {
  const Wrote({
    required this.merchant,
    required this.amount,
    required this.currency,
    required this.account,
    this.outgoing = true,
  });

  final String merchant;
  final double amount;
  final String currency;
  final String account;

  /// Which way the money went. A debit announced as "into HSBC" reads as money
  /// arriving, and he read it that way on his own phone.
  final bool outgoing;
}

class AutoNotice {
  AutoNotice._();

  /// Where a built notice goes. The app points this at the notifications
  /// plugin; a test points it at a list.
  static void Function(String title, String body)? sink;

  /// How long a notice waits for company. Long enough that the two messages a
  /// bank sends for one purchase, and a wallet's copy of it, land together;
  /// short enough that it still reads as happening now.
  static Duration window = const Duration(seconds: 3);

  /// How old a message may be and still speak up. Anything older came from a
  /// sweep of the inbox, not from something that just happened.
  static Duration live = const Duration(minutes: 15);

  /// The same limit for a message the phone parked because the app was not
  /// running. Its write happens when the app next opens, which may be hours
  /// later: a message that arrived overnight is still news in the morning, and
  /// saying nothing about it is how "it was recorded" went unseen.
  static Duration parked = const Duration(hours: 6);

  static final List<Wrote> _pending = <Wrote>[];
  static Timer? _timer;

  /// What is waiting to be said, for a test to look at.
  static List<Wrote> get pending => List<Wrote>.unmodifiable(_pending);

  static void queue(Wrote w, {required bool ar}) {
    _pending.add(w);
    _ar = ar;
    _timer?.cancel();
    _timer = Timer(window, flush);
  }

  static bool _ar = false;

  /// Says what is waiting, as one notice, and empties the queue.
  static void flush() {
    _timer?.cancel();
    _timer = null;
    if (_pending.isEmpty) return;
    final List<Wrote> said = List<Wrote>.of(_pending);
    _pending.clear();
    final String title = titleFor(said, _ar);
    final String body = bodyFor(said, _ar);
    sink?.call(title, body);
  }

  /// Drops what is waiting without saying it. Used when the batch turns out to
  /// be something he did not ask to be told about.
  static void clear() {
    _timer?.cancel();
    _timer = null;
    _pending.clear();
  }

  static String titleFor(List<Wrote> said, bool ar) {
    final MoneyStrings t = MoneyStrings(ar ? 'ar' : 'en');
    if (said.length == 1) {
      return t.autoWroteOne(
        said.first.merchant,
        outgoing: said.first.outgoing,
      );
    }
    return t.autoWroteMany(said.length);
  }

  static String bodyFor(List<Wrote> said, bool ar) {
    final MoneyStrings t = MoneyStrings(ar ? 'ar' : 'en');
    if (said.length == 1) {
      final Wrote w = said.first;
      return t.autoWroteInto(
        money(w.amount),
        w.currency,
        w.account,
        outgoing: w.outgoing,
      );
    }
    // Every one of them, each with the account it went into. The notice used to
    // name the first three and count the rest, which read as though the rest
    // had not been recorded: the count belongs in the title, and the body lists
    // what it covers.
    return said
        .map(
          (Wrote w) =>
              '${w.outgoing ? '-' : '+'}${w.merchant.isEmpty ? money(w.amount) : '${w.merchant} ${money(w.amount)}'}'
              ' ${w.currency} · ${w.account}',
        )
        .join('\n');
  }

  /// 1234.5 -> "1,234.50", the same way the screens print it: one formatter
  /// for the whole app.
  static String money(double v) => formatMoney(v.abs());
}
