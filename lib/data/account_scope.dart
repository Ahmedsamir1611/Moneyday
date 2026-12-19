/// Which account the document on this device belongs to.
///
/// The device holds one document, and until now nothing on it said whose. A
/// second account signing in on the same phone therefore inherited the first
/// account's ledger and pushed it up: أحمد made a new account and saw his own
/// data. This is the rule that stops it, kept apart from the store so it can be
/// read and tested on its own.
library;

/// The key that names the account a device document was read from. The account
/// has no id in its own record - /api/auth/me answers an email and a username -
/// so the address, lowercased, is the identity here.
const String kDocOwner = 'money-tracker.doc-owner.v1';

/// Where a document that belongs to another account is kept when a different
/// one signs in: one key per account, holding the whole document as JSON, so it
/// can be put back. Nothing is ever deleted on the way in.
const String kStashPrefix = 'money-tracker.stash.v1.';

/// What to do with the document on disk when an account signs in.
enum OwnerVerdict {
  /// Nothing on the device says whose it is: it belongs to the account signing
  /// in now. This is the first sign-in on a phone, and the upgrade from a build
  /// that never wrote an owner.
  adopt,

  /// Same account as the document: merge as it always did.
  same,

  /// A different account: the document is set aside, never merged.
  other,
}

/// [stored] is the owner recorded on the device (empty when there is none);
/// [lastAddress] is the address the device was last signed in with, used only
/// when no owner was ever written, so a build from before this rule cannot hand
/// one account's ledger to another. [account] is the account signing in now.
OwnerVerdict ownerVerdict({
  required String stored,
  required String lastAddress,
  required String account,
  bool hasDocument = false,
}) {
  final String now = account.trim().toLowerCase();
  if (now.isEmpty) return OwnerVerdict.adopt;
  final String owner = stored.trim().toLowerCase();
  if (owner.isNotEmpty) {
    return owner == now ? OwnerVerdict.same : OwnerVerdict.other;
  }
  final String last = lastAddress.trim().toLowerCase();
  if (last.isNotEmpty) {
    return last == now ? OwnerVerdict.same : OwnerVerdict.other;
  }
  // A document with nothing saying whose it is cannot be handed to whoever
  // signs in next. That is exactly the device the old build produced: it signed
  // out by removing the address and left the ledger where it was. The document
  // is set aside, not adopted, and not deleted. Only a device holding nothing is
  // adopted.
  return hasDocument ? OwnerVerdict.other : OwnerVerdict.adopt;
}

/// When the copy under [key] was written, or null when the key does not carry
/// a readable one. The key is `<prefix><address>.<stamp>`, and an address holds
/// dots, so the stamp is whatever follows the last one.
DateTime? stashStampOf(String key) {
  if (!key.startsWith(kStashPrefix)) return null;
  final int dot = key.lastIndexOf('.');
  if (dot < 0 || dot == key.length - 1) return null;
  final String stamp = key.substring(dot + 1);
  final int t = stamp.indexOf('T');
  if (t < 0) return null;
  final String day = stamp.substring(0, t);
  final String time = stamp.substring(t + 1).replaceAll('-', ':');
  return DateTime.tryParse('${day}T$time');
}

/// The copies on this phone that are past their keep, oldest first.
///
/// A copy of another account's document is the one thing on the device that
/// must not sit there forever: it is the whole ledger, in plain text, for an
/// account nobody is signed in to. Seven days is long enough to notice a
/// mistake and put it back, and short enough that a phone handed on does not
/// carry it.
List<String> stashesToDelete(
  Iterable<String> keys, {
  required DateTime now,
  Duration keep = const Duration(days: 7),
  int maxKeep = 2,
}) {
  final List<String> mine =
      <String>[
        for (final String k in keys)
          if (k.startsWith(kStashPrefix)) k,
      ]..sort((String a, String b) {
        final DateTime? ta = stashStampOf(a);
        final DateTime? tb = stashStampOf(b);
        if (ta == null || tb == null) return a.compareTo(b);
        return ta.compareTo(tb);
      });
  final List<String> out = <String>[];
  final List<String> kept = <String>[];
  for (int i = mine.length - 1; i >= 0; i--) {
    final String key = mine[i];
    final DateTime? stamp = stashStampOf(key);
    final bool old = stamp == null || now.difference(stamp) > keep;
    if (old || kept.length >= maxKeep) {
      out.add(key);
    } else {
      kept.add(key);
    }
  }
  return out;
}
