package com.moneyday.admin;

import android.app.Activity;
import android.os.Bundle;
import android.view.KeyEvent;
import android.webkit.WebResourceRequest;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;

/**
 * The panel inside the app: one WebView, no address bar, no browser.
 *
 * Two rules hold this together.
 *
 * 1. The panel is never shown its own sign-in screen. The panel restores a
 *    session from localStorage on load (it calls getSession and
 *    onAuthStateChange), so the app writes the session there before the panel
 *    reads it. See SessionBridge for the key and the shape.
 *
 * 2. The back button walks the panel's own history and only leaves the app
 *    when there is nowhere left to go inside it.
 */
public class WebShellActivity extends Activity {

    static final String PANEL_URL = "https://moneyday-admin.pages.dev/";

    private WebView web;
    private boolean signedIn;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        web = new WebView(this);
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);   // the session lives here
        s.setDatabaseEnabled(true);
        s.setSupportZoom(false);
        s.setMediaPlaybackRequiresUserGesture(true);
        web.setWebViewClient(new WebViewClient() {
            @Override
            public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) {
                String host = r.getUrl().getHost();
                // The panel is the only place this app goes. Anything else is
                // handed to the system browser rather than drawn here.
                if (host != null && host.endsWith("moneyday-admin.pages.dev")) return false;
                startActivity(new android.content.Intent(
                        android.content.Intent.ACTION_VIEW, r.getUrl()));
                return true;
            }

            @Override
            public void onPageFinished(WebView v, final String url) {
                if (SessionBridge.handOverIfPending(v, url)) {
                    v.reload();
                    return;
                }
                if (signedIn) return;
                signedIn = true;
                v.evaluateJavascript(
                        "try{return localStorage.getItem('" + SessionBridge.STORAGE_KEY + "')?'y':'n'}catch(e){return 'n'}",
                        value -> {
                            if (value != null && value.contains("y")) return;
                            startSignIn();
                        });
            }
        });
        setContentView(web);
        web.loadUrl(PANEL_URL);
    }

    private void startSignIn() {
        GoogleSignIn.request(this, new GoogleSignIn.Callback() {
            @Override
            public void onToken(String idToken) {
                SupabaseAuth.exchange(idToken, new SupabaseAuth.Callback() {
                    @Override
                    public void onSession(String sessionJson) {
                        SessionBridge.setPendingSession(sessionJson);
                        runOnUiThread(() -> web.reload());
                    }

                    @Override
                    public void onFailure(String reason) {
                        // The panel will show its own sign-in; we do not
                        // pretend to be signed in.
                    }
                });
            }

            @Override
            public void onFailure(String reason) {
            }
        });
    }

    @Override
    public boolean onKeyDown(int keyCode, KeyEvent event) {
        if (keyCode == KeyEvent.KEYCODE_BACK && web != null && web.canGoBack()) {
            web.goBack();
            return true;
        }
        return super.onKeyDown(keyCode, event);
    }

    @Override
    protected void onDestroy() {
        if (web != null) web.destroy();
        super.onDestroy();
    }
}
