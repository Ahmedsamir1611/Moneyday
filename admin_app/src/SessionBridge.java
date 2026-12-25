package com.moneyday.admin;

import android.webkit.WebView;

/**
 * Carries a Supabase session from the app into the panel's own storage.
 *
 * The panel is supabase-js v2, which keeps its session in localStorage under
 * "sb-<project-ref>-auth-token". It reads that key on load, so a session
 * written before the first read means the panel never shows a sign-in screen.
 *
 * The value is the object supabase-js itself stores: access_token,
 * refresh_token, expires_at, expires_in, token_type and user. supabase-js
 * refreshes it from refresh_token on its own, so a long session in the panel
 * does not drop him out.
 *
 * NOT YET WIRED: nothing produces the session yet. Native Google sign-in
 * (Credential Manager, ID token) and the exchange through
 * supabase.auth.signInWithIdToken are the missing half, and they need the
 * Android OAuth client to be allowed in the Supabase project first. Until then
 * this class does nothing and the panel would show its own sign-in screen,
 * which a WebView cannot complete because Google blocks OAuth in WebViews.
 * That is why no APK is built from this yet.
 */
final class SessionBridge {

    static final String PROJECT_REF = "kgzwyfjllqduttngwheh";
    static final String STORAGE_KEY = "sb-" + PROJECT_REF + "-auth-token";

    private static String pendingSessionJson;

    private SessionBridge() {}

    /** Called once a session exists, before or after the page has loaded. */
    static void setPendingSession(String sessionJson) {
        pendingSessionJson = sessionJson;
    }

    static boolean handOverIfPending(WebView web, String url) {
        if (pendingSessionJson == null) return false;
        if (url == null || !url.contains("moneyday-admin.pages.dev")) return false;
        final String js = "try{localStorage.setItem('" + STORAGE_KEY + "',"
                + jsString(pendingSessionJson) + ");}catch(e){}";
        web.evaluateJavascript(js, null);
        pendingSessionJson = null;
        return true;
    }

    private static String jsString(String raw) {
        return "'" + raw.replace("\\", "\\\\").replace("'", "\\'")
                .replace("\n", "").replace("\r", "") + "'";
    }
}
