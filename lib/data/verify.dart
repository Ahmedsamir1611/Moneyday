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

  /// The server answered and refused: the address cannot be verified this way,
  /// or the code was wrong. [VerifyResult.message] carries its own words.
  refused,
}

/// One answer from the verifier, with the server's words when it refused, so
/// the screen can show what actually happened rather than a phrasing of it.
class VerifyResult {
  const VerifyResult(
    this.state, {
    this.message = '',
    this.retryAfter = 60,
    this.expiresIn = 600,
  });
  final VerifyState state;
  final String message;

  /// Seconds before another code may be asked for, as the server said.
  final int retryAfter;

  /// How long the code stays good, as the server said.
  final int expiresIn;
}

/// The interface the screen is built against: ask for a code, submit a code,
/// read back whether an address is verified. There is no fake success path.
abstract class EmailVerifier {
  Future<VerifyResult> requestCode(String address);
  Future<VerifyResult> submitCode(String address, String code);
  Future<VerifyResult> status(String address);
}

/// Until the sending side exists, every call reports that it cannot reach it.
class UnreachableVerifier implements EmailVerifier {
  const UnreachableVerifier();

  @override
  Future<VerifyResult> requestCode(String address) async =>
      const VerifyResult(VerifyState.unreachable);

  @override
  Future<VerifyResult> submitCode(String address, String code) async =>
      const VerifyResult(VerifyState.unreachable);

  @override
  Future<VerifyResult> status(String address) async =>
      const VerifyResult(VerifyState.unreachable);
}
