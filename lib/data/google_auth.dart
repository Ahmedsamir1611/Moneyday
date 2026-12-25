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

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show PlatformException;

import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'api.dart';
import 'auth_supabase.dart';
import 'store.dart';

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
  if (kIsWeb) {
    // A browser is not an app: Google Identity Services runs in the page, it
    // wants the client id itself, and the plugin refuses a server client id
    // there outright ("serverClientId is not supported on Web"). The Android
    // path below is untouched - it is the one his phone signs in with.
    await GoogleSignIn.instance.initialize(clientId: kGoogleClientId);
  } else {
    await GoogleSignIn.instance.initialize(serverClientId: kGoogleClientId);
  }
  _started = true;
}

/// Where Supabase sends the browser back to. It has to be a URL the project's
/// Auth redirect allowlist carries, and it has to be this app's own page: the
/// session arrives on it.
const String kWebAuthRedirect = 'https://moneyday-app.pages.dev/';

/// True once the browser has left for Google. The page is navigating away, so
/// there is no result to show and no error to draw.
const String kRedirecting = 'redirect';

/// Show Google's own account picker and turn what comes back into a session.
Future<SignInResult> supabaseSignInWithGoogle() async {
  // On the web the plugin's `authenticate()` throws: "authenticate is not
  // supported on the web. Instead, use renderButton to create a sign-in
  // widget." The browser path is therefore the account's own OAuth redirect,
  // which is the chain the project's Google client already authorises
  // (Supabase's /auth/v1/callback is on its redirect list). The phone keeps
  // its native picker below, unchanged.
  if (kIsWeb) {
    try {
      await Supabase.instance.client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: kWebAuthRedirect,
      );
      return const SignInResult(message: kRedirecting);
    } catch (e) {
      return const SignInResult(message: 'failed');
    }
  }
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
  } on PlatformException catch (e) {
    // Google's own refusal, with its own code. Code 10 is DEVELOPER_ERROR: the
    // signing certificate this build carries is not registered against the
    // package name in the Google Cloud project. Calling that "offline" sent us
    // looking at the network while the answer was a fingerprint.
    return SignInResult(
      message: e.code == '10' ? 'googlekey' : 'failed: ${e.code}',
    );
  } catch (e) {
    return SignInResult(message: 'offline', unreachable: true);
  }
}

/// Takes the session the OAuth redirect left on the page and makes it the
/// app's session. Web only: the phone never comes back through a URL.
///
/// Returns true when a session was adopted, which means the caller should stop
/// showing the gate - the store has already told every screen it is signed in.
Future<bool> adoptWebOAuthSession(MoneyStore store) async {
  if (!kIsWeb) return false;
  try {
    final Session? session = Supabase.instance.client.auth.currentSession;
    if (session == null) return false;
    if (!store.atGate) return false;
    store.accountToken = session.accessToken;
    store.accountEmail = session.user.email ?? '';
    store.accountVerified = (session.user.email ?? '').isNotEmpty;
    await store.enterAccount();
    await store.rememberSession();
    return true;
  } catch (_) {
    return false;
  }
}
