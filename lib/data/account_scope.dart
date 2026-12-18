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
