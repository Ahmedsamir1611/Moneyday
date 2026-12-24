# Moneyday Admin — the Android app

The admin panel at https://moneyday-admin.pages.dev/ as an installable Android
app. It is a Trusted Web Activity: a thin Android shell that opens the panel in
Chrome, with no browser address bar once the site proves it owns the app. It is
not a WebView and there is no second copy of the panel in here.

- Package: `com.moneyday.admin`
- Launcher name: Moneyday Admin
- Opens: `https://moneyday-admin.pages.dev/` and nothing else
- Version 1.0.0 (code 1), built 25 December 2026
- Download: https://moneyday-app.pages.dev/admin/

## The signing key

The key itself is not in this tree: `.gitignore` forbids `*.jks` and
`*.keystore` on purpose ("the release keystore and its passwords live on the
machine that signs, never in the repository"). It is kept the way the app's own
release key is kept - in this repository's Actions secrets:

- `MONEYDAY_ADMIN_KEYSTORE_BASE64` - the keystore file, base64
- `MONEYDAY_ADMIN_KEYSTORE_PASSWORD` - its store and key password
- `MONEYDAY_ADMIN_KEY_ALIAS` - `moneyday-admin`

Decode the first one to get the file back:
`base64 -d <<< "$MONEYDAY_ADMIN_KEYSTORE_BASE64" > keystore.jks`.
The key is RSA 2048, valid until 2054.

Certificate SHA-256:

```
35:29:C5:A6:03:FB:76:AD:73:EB:9F:26:60:8A:4B:C2:A1:53:F6:42:B3:FD:40:2F:13:B9:FD:1B:86:3D:78:41
```

This key is the app's identity. Lose it and the next build is a different app:
every phone has to uninstall the old one first. That is why it lives in the
repository's secrets rather than on one machine.

## The file the site must serve

`assetlinks.json` goes to
`https://moneyday-admin.pages.dev/.well-known/assetlinks.json`. It names the
package and the certificate above; Chrome reads it to decide whether the app may
open the site without the address bar. If it is missing or wrong, the app still
opens the panel, but inside a browser tab frame.

The panel's own deploy must carry this file and `/manifest.json`, or the next
deploy of that site quietly unverifies the app.

## Rebuilding

Needs Node, JDK 17 and the Android SDK (`compileSdk 36`, `build-tools 36.0.0`).

```sh
# 1. generate the Android project from twa-manifest.json
npm install @bubblewrap/core
node gen.js            # writes ./proj

# 2. build the unsigned release APK
cd proj
echo "sdk.dir=$ANDROID_HOME" > local.properties
JAVA_HOME=/path/to/jdk17 ./gradlew assembleRelease --no-daemon

# 3. align and sign with the key in this folder
cd ..
$ANDROID_HOME/build-tools/36.0.0/zipalign -p -f 4 \
  proj/app/build/outputs/apk/release/app-release-unsigned.apk aligned.apk
$ANDROID_HOME/build-tools/36.0.0/apksigner sign \
  --ks keystore.jks --ks-key-alias moneyday-admin \
  --ks-pass "pass:$(cat keystore.password.txt)" \
  --key-pass "pass:$(cat keystore.password.txt)" \
  --min-sdk-version 24 --out moneyday-admin-1.0.0.apk aligned.apk

# 4. check the certificate still matches assetlinks.json
$ANDROID_HOME/build-tools/36.0.0/apksigner verify --print-certs moneyday-admin-1.0.0.apk
```

`gen.js` serves the icon and a web manifest from a local HTTP server because the
generator fetches them; start `python3 -m http.server 8099` in a folder holding
`manifest.json` and `icons/` before running it, then point
`app/build.gradle`'s `webManifestUrl` and `fullScopeUrl` at the real site.

## What has not been proved

Nobody has installed this on a phone from here. The APK is signed, its
certificate matches the assetlinks file, and Google's Digital Asset Links
service resolves that file to this package and this fingerprint. Install, launch
and Google sign-in are untested by us; the first install also needs "allow
install from this source" in the browser or file manager it comes from.
