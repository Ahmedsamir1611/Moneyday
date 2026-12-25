package com.moneyday.admin;

import java.io.BufferedReader;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;

/**
 * One call: an ID token in, a Supabase session out.
 *
 * POST /auth/v1/token?grant_type=id_token with the publishable key and
 * {provider: "google", id_token: ...}. Supabase verifies the token with Google
 * and checks its audience against the Google provider's Authorized Client IDs,
 * which is why the Android client ID had to be added there.
 *
 * The response body is the session object supabase-js stores, so it goes into
 * SessionBridge unchanged.
 */
final class SupabaseAuth {

    private static final String ENDPOINT =
            "https://kgzwyfjllqduttngwheh.supabase.co/auth/v1/token?grant_type=id_token";
    private static final String PUBLISHABLE_KEY =
            "sb_publishable_CNYNgvKBWVD7KD1OBhY4Ug_f56l9tdm";

    interface Callback {
        void onSession(String sessionJson);
        void onFailure(String reason);
    }

    private SupabaseAuth() {}

    static void exchange(final String idToken, final Callback callback) {
        new Thread(new Runnable() {
            @Override
            public void run() {
                HttpURLConnection c = null;
                try {
                    c = (HttpURLConnection) new URL(ENDPOINT).openConnection();
                    c.setRequestMethod("POST");
                    c.setRequestProperty("Content-Type", "application/json");
                    c.setRequestProperty("apikey", PUBLISHABLE_KEY);
                    c.setRequestProperty("Authorization", "Bearer " + PUBLISHABLE_KEY);
                    c.setDoOutput(true);
                    String body = "{\"provider\":\"google\",\"id_token\":\"" + idToken + "\"}";
                    OutputStream out = c.getOutputStream();
                    out.write(body.getBytes("UTF-8"));
                    out.close();

                    int code = c.getResponseCode();
                    InputStream in = code >= 400 ? c.getErrorStream() : c.getInputStream();
                    String text = read(in);
                    if (code >= 200 && code < 300 && text.contains("access_token")) {
                        callback.onSession(text);
                    } else {
                        callback.onFailure("HTTP " + code + ": " + text);
                    }
                } catch (Exception e) {
                    callback.onFailure(String.valueOf(e.getMessage()));
                } finally {
                    if (c != null) c.disconnect();
                }
            }
        }).start();
    }

    private static String read(InputStream in) throws Exception {
        if (in == null) return "";
        BufferedReader r = new BufferedReader(new InputStreamReader(in, "UTF-8"));
        StringBuilder b = new StringBuilder();
        String line;
        while ((line = r.readLine()) != null) b.append(line);
        r.close();
        return b.toString();
    }
}
