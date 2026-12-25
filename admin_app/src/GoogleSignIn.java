package com.moneyday.admin;

import android.app.Activity;
import android.content.Context;
import android.os.CancellationSignal;

import androidx.credentials.Credential;
import androidx.credentials.CredentialManager;
import androidx.credentials.CredentialManagerCallback;
import androidx.credentials.CustomCredential;
import androidx.credentials.GetCredentialRequest;
import androidx.credentials.GetCredentialResponse;
import androidx.credentials.exceptions.GetCredentialException;
import androidx.credentials.exceptions.NoCredentialException;

import com.google.android.libraries.identity.googleid.GetGoogleIdOption;
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential;

/**
 * Native Google sign-in: the same account picker the main app uses, inside the
 * app, no browser hop.
 *
 * Credential Manager returns a Google ID token for the Android OAuth client
 * (604546328373-in9vgec3cioncfun6g40jd52qd65vr6r). That token is exchanged with
 * Supabase through signInWithIdToken, and the session it returns is what
 * SessionBridge hands to the panel.
 */
final class GoogleSignIn {

    /** The Android OAuth client created for this package and signing key. */
    static final String SERVER_CLIENT_ID =
            "604546328373-in9vgec3cioncfun6g40jd52qd65vr6r.apps.googleusercontent.com";

    interface Callback {
        void onToken(String idToken);
        void onFailure(String reason);
    }

    private GoogleSignIn() {}

    static void request(Activity activity, Callback callback) {
        GetGoogleIdOption option = new GetGoogleIdOption.Builder()
                .setServerClientId(SERVER_CLIENT_ID)
                .setFilterByAuthorizedAccounts(false)
                .setAutoSelectEnabled(false)
                .build();
        GetCredentialRequest request = new GetCredentialRequest.Builder()
                .addCredentialOption(option)
                .build();

        CredentialManager manager = CredentialManager.create((Context) activity);
        manager.getCredentialAsync(
                activity,
                request,
                new CancellationSignal(),
                activity.getMainExecutor(),
                new CredentialManagerCallback<GetCredentialResponse, GetCredentialException>() {
                    @Override
                    public void onResult(GetCredentialResponse result) {
                        Credential credential = result.getCredential();
                        if (credential instanceof CustomCredential
                                && GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL
                                        .equals(credential.getType())) {
                            try {
                                GoogleIdTokenCredential id =
                                        GoogleIdTokenCredential.createFrom(((CustomCredential) credential).getData());
                                callback.onToken(id.getIdToken());
                            } catch (Exception e) {
                                callback.onFailure("id token unreadable: " + e.getMessage());
                            }
                        } else {
                            callback.onFailure("unexpected credential type");
                        }
                    }

                    @Override
                    public void onError(GetCredentialException e) {
                        if (e instanceof NoCredentialException) {
                            callback.onFailure("no Google account on this phone");
                        } else {
                            callback.onFailure(String.valueOf(e.getMessage()));
                        }
                    }
                });
    }
}
