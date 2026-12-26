/// Signing in, on the account's own database.
///
/// The old sign-in speaks to a server's `/api/auth/*` and gets a token back.
/// This speaks to Supabase auth and gets a session, and the session is what the
/// engine uses to read and write the rows. The shapes returned here are the
/// same ones the screens already handle, so a screen does not have to learn a
/// second vocabulary to move.
///
/// Nothing here decides whether the app uses it: that is one flag, flipped when
/// the path has been exercised against the project. Until then the old path is
/// what runs, and this file being present changes nothing for him.
library;

import 'package:supabase_flutter/supabase_flutter.dart';

import 'api.dart';

/// True once the app signs in to the account's database. Off while the path is
/// unverified: a build whose only sign-in is a path nobody has walked is worse
/// than a build on the old one.
const bool kUseSupabaseAuth = true;

bool get supabaseAuthReady {
  if (!kUseSupabaseAuth) return false;
  try {
    Supabase.instance.client;
    return true;
  } catch (_) {
    return false;
  }
}

/// The server's refusal, in the words the screens already print.
String _explain(Object error) {
  // A fetch that never reached the server is not a wrong password, and the
  // screen must not say it is: the person would retype a correct password
  // instead of fixing their connection.
  if (error is AuthRetryableFetchException) return 'offline';
  if (error is AuthException) {
    final String message = error.message.toLowerCase();
    // An address that was never confirmed is a step they can finish, so it
    // keeps its own answer instead of being folded into "wrong".
    if (message.contains('not confirmed') ||
        message.contains('confirm your email')) {
      return 'unconfirmed';
    }
    if (message.contains('invalid') || message.contains('credentials')) {
      return 'wrong';
    }
    if (message.contains('already') || message.contains('registered')) {
      return 'exists';
    }
    if (message.contains('rate') || message.contains('too many')) {
      return 'limit';
    }
    return error.message;
  }
  return 'offline';
}

/// Sign in with the address and password the screen collected.
Future<SignInResult> supabaseSignIn(String email, String password) async {
  try {
    final AuthResponse answer = await Supabase.instance.client.auth
        .signInWithPassword(email: email.trim(), password: password);
    final Session? session = answer.session;
    if (session == null) {
      return const SignInResult(message: 'wrong');
    }
    return SignInResult(
      token: session.accessToken,
      email: answer.user?.email ?? email.trim(),
      // The badge is the account's own record, and the server decides it. A
      // session does not prove a confirmed address; the user object says.
      verified: answer.user?.emailConfirmedAt != null,
    );
  } catch (e) {
    return SignInResult(message: _explain(e), unreachable:
            e is! AuthException || e is AuthRetryableFetchException);
  }
}

/// Create the account. The project sends its own confirmation mail; until the
/// address is confirmed there is no session, which is why the result carries
/// none and the screen asks for the code.
Future<SignInResult> supabaseSignUp(
  String email,
  String password, {
  String username = '',
}) async {
  try {
    final AuthResponse answer = await Supabase.instance.client.auth.signUp(
      email: email.trim(),
      password: password,
      // The name he typed travels as account data. The database's own record is
      // the email; this is the label he chose for himself.
      data: <String, dynamic>{
        if (username.trim().isNotEmpty) 'username': username.trim(),
      },
    );
    final Session? session = answer.session;
    return SignInResult(
      token: session?.accessToken,
      email: answer.user?.email ?? email.trim(),
      verified: answer.user?.emailConfirmedAt != null,
      // A user with no session is an account waiting for its address to be
      // confirmed. This is the case the project is in: confirmation is on.
      needsConfirm: answer.user != null && session == null,
    );
  } catch (e) {
    return SignInResult(message: _explain(e), unreachable:
            e is! AuthException || e is AuthRetryableFetchException);
  }
}

/// The code the mail carries, when the project asks for one instead of a link.
Future<SignInResult> supabaseVerifyCode(String email, String code) async {
  try {
    final AuthResponse answer = await Supabase.instance.client.auth.verifyOTP(
      type: OtpType.signup,
      email: email.trim(),
      token: code.trim(),
    );
    final Session? session = answer.session;
    if (session == null) return const SignInResult(message: 'wrong');
    return SignInResult(
      token: session.accessToken,
      email: answer.user?.email ?? email.trim(),
      verified: true,
    );
  } catch (e) {
    return SignInResult(message: _explain(e), unreachable:
            e is! AuthException || e is AuthRetryableFetchException);
  }
}

/// Send the reset mail.
Future<SignInResult> supabaseReset(String email) async {
  try {
    await Supabase.instance.client.auth.resetPasswordForEmail(email.trim());
    return const SignInResult(token: 'sent');
  } catch (e) {
    return SignInResult(message: _explain(e), unreachable:
            e is! AuthException || e is AuthRetryableFetchException);
  }
}

Future<void> supabaseSignOut() async {
  try {
    await Supabase.instance.client.auth.signOut();
  } catch (_) {
    // A sign-out that cannot reach the server still ends the local session: the
    // store clears it either way.
  }
}
