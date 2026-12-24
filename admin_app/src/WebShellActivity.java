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
            public void onPageFinished(WebView v, String url) {
                SessionBridge.handOverIfPending(v, url);
            }
        });
        setContentView(web);
        web.loadUrl(PANEL_URL);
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
