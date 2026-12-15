/// What the email badge is allowed to say.
enum VerifyState {
  /// No address entered yet.
  none,

  /// An address is entered and a code was asked for, but nothing confirmed.
  codeSent,

  /// A code for this address came back confirmed.
  verified,

  /// The check could not be made. This is not a failure of his code, and it
  /// must never be shown as verified.
  unreachable,
}

/// The one interface the Profile screen is built against. The sending side is
/// being arranged separately, so this says what the screen needs and nothing
/// more: ask for a code, submit a code, read back whether an address is
/// verified. There is no fake success path in here.
abstract class EmailVerifier {
  Future<VerifyState> requestCode(String address);
  Future<VerifyState> submitCode(String address, String code);
  Future<VerifyState> status(String address);
}

/// Until the sending side exists, every call reports that it cannot reach it.
class UnreachableVerifier implements EmailVerifier {
  const UnreachableVerifier();

  @override
  Future<VerifyState> requestCode(String address) async => VerifyState.unreachable;

  @override
  Future<VerifyState> submitCode(String address, String code) async => VerifyState.unreachable;

  @override
  Future<VerifyState> status(String address) async => VerifyState.unreachable;
}
