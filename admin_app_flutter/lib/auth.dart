/// The admin gate: Google sign-in, then the one question that decides what the
/// app is - is this account an admin. Nothing else is shown to anyone else.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_admin.dart';

/// The project's Google web client. The phone's own Android client (package
/// com.moneyday.admin plus its signing SHA-1) is what authorises the picker;
/// this id is only the audience the ID token is issued for, and it is the one
/// already on the project's authorized-client list.
const String kGoogleClientId =
    '604546328373-c10i7aunlm5ttd6q59ugm9s8vnessbjo.apps.googleusercontent.com';

enum GatePhase {
  /// Before the first answer: the app is reading whether a session is there.
  boot,

  /// No session. The sign-in screen.
  signedOut,

  /// Signing in, or asking the server whether this account is an admin.
  busy,

  /// Signed in, and the server says this account is not an admin.
  notAdmin,

  /// Signed in as an admin.
  admin,

  /// The check itself failed (offline, or the server refused). Not a refusal
  /// of the person: the screen says so and offers to try again.
  failed,
}

class AdminGate extends ChangeNotifier {
  AdminGate({bool start = true}) {
    if (start) unawaited(_start());
  }

  /// A gate frozen at a phase, for captures. It never touches the network.
  AdminGate.capture(GatePhase phase, {this.ar = false, this.busyButton = false})
      : _frozen = true {
    this.phase = phase;
  }

  /// Capture only: draws the Google button in its waiting state.
  bool busyButton = false;

  bool _frozen = false;

  GatePhase phase = GatePhase.boot;
  String email = '';
  String error = '';
  bool ar = false;

  SupabaseClient get _client => Supabase.instance.client;

  /// False in a capture or a test, where no project has been started. The gate
  /// then has no session to find and shows the sign-in screen, which is the
  /// truth: nothing is signed in.
  bool get _projectUp {
    try {
      _client;
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _start() async {
    if (!_projectUp) {
      phase = GatePhase.signedOut;
      notifyListeners();
      return;
    }
    final Session? session = _client.auth.currentSession;
    if (session == null) {
      phase = GatePhase.signedOut;
      notifyListeners();
      return;
    }
    await _decide(session);
  }

  /// Google's own picker, then the ID token goes to the project's auth server.
  /// The phone uses the native picker; a browser has to leave for Google and
  /// come back through the redirect allowlist.
  Future<void> signIn() async {
    if (_frozen) return;
    error = '';
    phase = GatePhase.busy;
    notifyListeners();
    try {
      if (kIsWeb) {
        await _client.auth.signInWithOAuth(
          OAuthProvider.google,
          redirectTo: webAuthRedirect,
        );
        // The page is leaving for Google; there is no result to draw yet.
        phase = GatePhase.signedOut;
        notifyListeners();
        return;
      }
      await _startGoogle();
      final GoogleSignInAccount account =
          await GoogleSignIn.instance.authenticate();
      final String? idToken = account.authentication.idToken;
      if (idToken == null) {
        _fail('Google did not return a token. Try again.');
        return;
      }
      String? accessToken;
      try {
        final GoogleSignInClientAuthorization granted =
            await account.authorizationClient.authorizationForScopes(
                  const <String>['email', 'profile'],
                ) ??
                await account.authorizationClient
                    .authorizeScopes(const <String>['email', 'profile']);
        accessToken = granted.accessToken;
      } catch (_) {
        accessToken = null;
      }
      final AuthResponse answer = await _client.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
        accessToken: accessToken,
      );
      final Session? session = answer.session;
      if (session == null) {
        _fail('The session did not open. Try again.');
        return;
      }
      await _decide(session);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        phase = GatePhase.signedOut;
        notifyListeners();
      } else {
        _fail('Google refused the sign-in. Try again.');
      }
    } catch (e) {
      _fail('Could not reach the server. Check the connection and try again.');
    }
  }

  /// One initialise per launch; the plugin refuses a second one, and the gate
  /// can be opened again after a failure.
  static bool _googleStarted = false;
  Future<void> _startGoogle() async {
    if (_googleStarted) return;
    if (kIsWeb) {
      await GoogleSignIn.instance.initialize(clientId: kGoogleClientId);
    } else {
      await GoogleSignIn.instance.initialize(serverClientId: kGoogleClientId);
    }
    _googleStarted = true;
  }

  /// The question the whole app turns on, asked of the server: is this account
  /// an admin. The answer is never guessed from the email or cached locally.
  Future<void> _decide(Session session) async {
    phase = GatePhase.busy;
    notifyListeners();
    try {
      final Map<String, dynamic>? row = await _client
          .from('profiles')
          .select('is_admin, lang, disabled')
          .eq('id', session.user.id)
          .maybeSingle();
      email = session.user.email ?? '';
      ar = (row?['lang'] as String?) == 'ar';
      if (row == null) {
        _fail('This account has no profile on the server.');
        return;
      }
      if (row['disabled'] == true) {
        phase = GatePhase.notAdmin;
        error = ar
            ? 'الحساب ده متوقف.'
            : 'This account is disabled.';
        notifyListeners();
        return;
      }
      phase = (row['is_admin'] == true) ? GatePhase.admin : GatePhase.notAdmin;
      notifyListeners();
    } catch (e) {
      _fail(ar
          ? 'مش قادر أتأكد من صلاحية الحساب. جرّب تاني.'
          : 'Could not check this account. Try again.');
    }
  }

  void _fail(String message) {
    error = message;
    phase = GatePhase.failed;
    notifyListeners();
  }

  Future<void> retry() async {
    if (_frozen) return;
    final Session? session = _client.auth.currentSession;
    if (session == null) {
      phase = GatePhase.signedOut;
      notifyListeners();
      return;
    }
    await _decide(session);
  }

  Future<void> signOut() async {
    if (_frozen) return;
    try {
      await _client.auth.signOut();
    } catch (_) {}
    try {
      if (!kIsWeb) await GoogleSignIn.instance.signOut();
    } catch (_) {}
    email = '';
    error = '';
    phase = GatePhase.signedOut;
    notifyListeners();
  }
}
