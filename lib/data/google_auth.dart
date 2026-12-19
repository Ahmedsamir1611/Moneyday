/// Signing in with Google.
///
/// The web client ID is the one Supabase's Google provider holds, and it is
/// also what Google wants as the server client ID for a native flow. The
/// Android client ID never appears here: Google matches that one by the
/// package name and the signing certificate's SHA-1.
///
/// The flow leaves the app for the browser and comes back on the redirect
/// below, so this waits for the session that arrives rather than for the
/// browser to return: a person can take a minute on the consent screen, and a
/// timeout that is too short would call a slow sign-in a failure.
library;

import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'api.dart';
import 'auth_supabase.dart';

/// The project's Google web client. Empty means the entry is not offered at
/// all, which is the state a build with no credentials must be in.
const String kGoogleClientId =
    '604546328373-c10i7aunlm5ttd6q59ugm9s8vnessbjo.apps.googleusercontent.com';

/// Where the browser sends him back. The scheme is the applicationId, so it
/// cannot collide with another app, and the host names this one purpose.
const String kGoogleRedirect = 'com.moneyday.moneyday://login-callback';

/// True when this build can offer Google at all: a client exists and the
/// account's client is up.
bool get googleReady => kGoogleClientId.isNotEmpty && supabaseAuthReady;

/// Open the consent screen and wait for the session it brings back.
Future<SignInResult> supabaseSignInWithGoogle() async {
  final GoTrueClient auth = Supabase.instance.client.auth;
  final Completer<SignInResult> done = Completer<SignInResult>();
  late StreamSubscription<AuthState> sub;
  sub = auth.onAuthStateChange.listen((AuthState state) {
    final Session? session = state.session;
    if (state.event == AuthChangeEvent.signedIn &&
        session != null &&
        !done.isCompleted) {
      done.complete(
        SignInResult(
          token: session.accessToken,
          email: session.user.email ?? '',
          // The provider vouches for the address; the account's own record is
          // still what the badge reads.
          verified: session.user.emailConfirmedAt != null,
        ),
      );
    }
  });
  Timer? guard;
  try {
    final bool opened = await auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: kGoogleRedirect,
      authScreenLaunchMode: LaunchMode.externalApplication,
    );
    if (!opened) {
      return const SignInResult(message: 'cancelled');
    }
    // Long enough for a consent screen and a second factor; short enough that
    // a closed tab does not leave the screen spinning.
    guard = Timer(const Duration(seconds: 180), () {
      if (!done.isCompleted)
        done.complete(const SignInResult(message: 'timeout'));
    });
    return await done.future;
  } catch (e) {
    return SignInResult(message: 'offline', unreachable: true);
  } finally {
    guard?.cancel();
    await sub.cancel();
  }
}
