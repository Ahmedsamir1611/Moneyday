/// Signing in with Google, natively.
///
/// The browser round trip cannot work with a web client: Google only accepts
/// the redirect URIs registered on that client, and the project's web client
/// has Supabase's callback on it, not this app's scheme. So the consent screen
/// is Google's own native one, the Android client (package name plus the
/// signing certificate's SHA-1) is what authorises the app, and the web client
/// ID is only the audience the ID token is issued for.
///
/// The token then goes to the account's own auth server, which is what turns
/// it into a session. Nothing is registered anywhere, so there is no
/// redirect_uri to mismatch.
library;

import 'dart:async';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'api.dart';
import 'auth_supabase.dart';

/// The project's Google web client. Empty means the entry is not offered at
/// all, which is the state a build with no credentials must be in.
const String kGoogleClientId =
    '604546328373-c10i7aunlm5ttd6q59ugm9s8vnessbjo.apps.googleusercontent.com';

/// True when this build can offer Google at all: a client exists and the
/// account's client is up.
bool get googleReady => kGoogleClientId.isNotEmpty && supabaseAuthReady;

bool _started = false;

/// One start per launch: the plugin refuses a second initialise, and the
/// screen can be opened again after a failure.
Future<void> _ensureStarted() async {
  if (_started) return;
  await GoogleSignIn.instance.initialize(serverClientId: kGoogleClientId);
  _started = true;
}

/// Show Google's own account picker and turn what comes back into a session.
Future<SignInResult> supabaseSignInWithGoogle() async {
  try {
    await _ensureStarted();
    final GoogleSignInAccount account = await GoogleSignIn.instance
        .authenticate();
    final String? idToken = account.authentication.idToken;
    if (idToken == null) return const SignInResult(message: 'failed');

    // The access token is what lets the project read the profile. The session
    // does not need it, so a refusal here is not a failed sign-in.
    String? accessToken;
    try {
      final GoogleSignInAuthorizationClient client =
          account.authorizationClient;
      final GoogleSignInClientAuthorization granted =
          await client.authorizationForScopes(const <String>[
            'email',
            'profile',
          ]) ??
          await client.authorizeScopes(const <String>['email', 'profile']);
      accessToken = granted.accessToken;
    } catch (_) {
      accessToken = null;
    }

    final AuthResponse answer = await Supabase.instance.client.auth
        .signInWithIdToken(
          provider: OAuthProvider.google,
          idToken: idToken,
          accessToken: accessToken,
        );
    final Session? session = answer.session;
    if (session == null) return const SignInResult(message: 'failed');
    return SignInResult(
      token: session.accessToken,
      email: answer.user?.email ?? account.email,
      verified: answer.user?.emailConfirmedAt != null,
    );
  } on GoogleSignInException catch (e) {
    // Closing the picker is not an error he needs to read twice: the screen
    // says it was closed, and the fields are still there.
    return SignInResult(
      message: e.code == GoogleSignInExceptionCode.canceled
          ? 'cancelled'
          : 'failed',
    );
  } catch (e) {
    return SignInResult(message: 'offline', unreachable: true);
  }
}
