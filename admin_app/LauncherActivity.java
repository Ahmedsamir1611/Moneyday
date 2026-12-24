package com.moneyday.admin;

import android.app.Activity;
import android.content.ActivityNotFoundException;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;

import androidx.browser.customtabs.CustomTabsIntent;

/**
 * The whole app: hand the panel's address to a browser and get out of the way.
 *
 * First branch: a Custom Tab, when a browser that supports Custom Tabs is
 * visible (the CustomTabsService query in the manifest is what makes it
 * visible on Android 11 and up). The panel then opens with the browser's own
 * chrome, signed in, because it is the real browser.
 *
 * Second branch: if that throws - no Custom Tabs provider, nothing to bind -
 * a plain ACTION_VIEW to the same address. Any browser at all can take that.
 *
 * There is no WebView anywhere, so Google sign-in is never blocked, and no
 * Trusted Web Activity, so nothing here can fail to resolve and close.
 */
public class LauncherActivity extends Activity {

    private static final String PANEL_URL = "https://moneyday-admin.pages.dev/";

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        final Uri uri = Uri.parse(PANEL_URL);
        boolean handedOff = false;
        try {
            new CustomTabsIntent.Builder().setShowTitle(true).build().launchUrl(this, uri);
            handedOff = true;
        } catch (Throwable first) {
            handedOff = false;
        }
        if (!handedOff) {
            try {
                startActivity(new Intent(Intent.ACTION_VIEW, uri));
                handedOff = true;
            } catch (ActivityNotFoundException second) {
                handedOff = false;
            }
        }
        finish();
    }
}
