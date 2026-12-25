# Deploying the web build

Two hosts serve this app, and they are deployed together or not at all. They
drifted once, and the drift was invisible until someone read `version.json`:
one host was three builds behind the other and nobody had noticed.

## The two hosts

| Host | What it serves | Why |
| --- | --- | --- |
| `moneyloops.pages.dev` | the landing page at `/`, the app at `/app/` | the address he shares, and the one the landing page links to |
| `moneyday-app.pages.dev` | the app at the root `/` | the project's sign-in and confirmation links point here, and this is the host the registered Google return URI uses |

Both must serve the **same build**. A deploy that touches one and not the other
is the defect this file exists to prevent.

## The rules

1. **Build twice, deploy both.** The app is built once with `--base-href /app/`
   for moneyloops and once with `--base-href /` for moneyday-app. The same
   source, the same commit, two base paths. Do not patch a base href by hand.
2. **The API lives on moneyloops only.** `kApiOrigin` in `lib/data/api.dart` is
   `https://moneyloops.pages.dev`, so the app on either host calls that origin.
   The Pages Functions in `web/functions/` are deployed with the moneyloops
   project, and their origin allowlist names both hosts.
3. **The root of moneyday-app is the app, never a redirect.** The Google return
   URI and the confirmation links land there; a redirect page would break both.
4. **`_headers` goes to both, with one difference.** The security policy is the
   same everywhere. `Access-Control-Allow-Origin` names the host that is serving
   it, never a wildcard: `https://moneyloops.pages.dev` in the moneyloops
   deployment, `https://moneyday-app.pages.dev` in the moneyday-app one.
5. **Deploy with the token, not a browser session.** `wrangler pages deploy` with
   `CLOUDFLARE_ACCOUNT_ID` set, because the token is account-scoped and wrangler
   asks the wrong question without it.

## After every deploy, prove it from outside

- `curl -s https://<host>/version.json` (or `/app/version.json`) reads the
  version just built.
- `curl -sI https://<host>/` shows the allow-origin as that host and no `*`, and
  the CSP, HSTS and frame headers are present.
- `curl -X OPTIONS https://moneyloops.pages.dev/api/data -H 'Origin: <host>'`
  answers 204 with that origin echoed, so the app on that host can reach the API.
- The app draws, not just loads: open it once and look.

## What is on each host today

`0.3.82+195` on both, deployed 25 December 2026. The app is arm64 on the phone
and the same code on the web; `app_releases` holds the phone build and never the
web one.

## One Flutter process at a time on this box

A build and any other Flutter command (an analyzer, `flutter pub get`, a second
build) running together corrupt `.dart_tool/package_config.json` under the
build: the file ends up truncated, and the failure surfaces as
`Target kernel_snapshot_program failed: Exception`, or as
`The package configuration file ... is invalid: FormatException`, or as a Gradle
daemon that disappears. None of those messages names the real cause.

It cost an hour on 25 Dec 2026, chasing memory and heap sizes that were never
the problem.

The rule: before `flutter build`, make sure nothing else Flutter is running
(`pgrep -af "flutter_tools|dartvm"`), and if the config is suspected, run
`flutter pub get` and check that the file parses:

    python3 -c "import json;json.load(open('.dart_tool/package_config.json'))"

The release build itself: `tools/build_release.sh` regenerates the version from
pubspec, runs `pub get`, then builds. On this 2 GB box use
`GRADLE_OPTS="-Dorg.gradle.daemon=false -Dorg.gradle.jvmargs=-Xmx512m -XX:MaxMetaspaceSize=256m -XX:+UseSerialGC"`
with `kotlin.incremental=false` and `android.enableJetifier=false` in
`android/gradle.properties`.
