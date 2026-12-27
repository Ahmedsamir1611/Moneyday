# How the Android release APK is built

The build machine is **Codemagic**, on its free individual plan, pinned to the
macOS M2 instance. The repository stays private. The APK leaves the runner
**unsigned**; it is signed afterwards on the machine that holds the release key
(see `docs/release-signing.md`). Nothing secret is ever stored in Codemagic.

This file is the whole method. If something here stops being true, fix the file
in the same commit that changes the method.

## Why this route

GitHub Actions was the build machine until 26 December 2026. A GitHub Free
account includes **$12 of compute a month** (about 2,000 Linux minutes at
$0.006/min), reset at the start of each billing cycle; that ran out, and every
job then failed in about six seconds with no runner assigned. Paying was ruled
out, and making the repository public to use the unlimited public-repo minutes
was used twice as a stopgap and rejected as a standing method.

Building on the development box does not work and never has: it is one core and
2 GB of RAM, every command is capped at two minutes, and Dart's ahead-of-time
compile does not fit. The workflows said so in their own comments before this
file existed.

Routes checked against their own documentation, not their marketing:

| Route | Free allowance | Private repo | Verdict |
| --- | --- | --- | --- |
| **Codemagic** | 250 build minutes/month, **macOS M2 only**, personal accounts only (no free minutes on a Team); Linux and Windows are chargeable at $0.045/min, macOS M2 at $0.095/min beyond the 250 | yes | **In use.** Nothing to assemble: the macOS image already has JDK 17 (default), Android SDK with `platforms;android-37` and `build-tools;37.0.0`, NDK 25–30, CMake 3.6–4.1 and Homebrew. |
| GitLab CI | 400 compute minutes/month per top-level group | yes | Works, but needs a second home for the source and a mirror kept in sync. Not used. |
| CircleCI | 30,000 credits/month = 6,000 min on small Docker, 3,000 on medium (2 vCPU/4 GB), 1,500 on large (4 vCPU/8 GB) | yes | The free upgrade if 250 minutes a month ever runs out. Needs a Docker image with Flutter + the Android SDK. Not used yet. |
| GitHub Actions | $12/month of included compute, resets each billing cycle | yes | Still fine as an overflow route when its quota is available. Never flip the repo public for it. |

A build takes about seven minutes end to end on `mac_mini_m2` (roughly four of
them compiling), so 250 minutes is about thirty-five builds a month.

## The Codemagic application

- Application id: `6b3040b98dd8dc2cb657ebb4` (app name `Moneyday`, project type
  `flutter-app`, repository `github.com/Ahmedsamir1611/Moneyday`).
- Workflow id: `android-apk` — its display name is
  *Moneyday Android release APK (unsigned)*, defined in `codemagic.yaml` at the
  repository root.
- Branch: `engine` for normal builds, `trial-mode` for trial work. `main` is the
  old web app and has no Flutter project at its root, so a build from `main`
  finds no configuration file.

`codemagic.yaml` pins `instance_type: mac_mini_m2` on purpose: it is the only
instance type with free minutes on the individual plan. Do not change it to a
Linux instance to "make it faster" — that turns a free build into a billed one.

## The token

The API token is in Instinct's vault as the login entry **`Codemagic API token`**
(site `codemagic.io`). Copy it into a shell without ever printing it:

    tools vault write-file --key password --name "Codemagic API token" --return-channel app_chat --json
    # then, in the workspace box:
    printf 'header = "x-auth-token: %s"\nheader = "Content-Type: application/json"\n' \
      "$(cat /home/sandbox/.vault/codemagic-api-token-*/password)" > /tmp/cm.cfg
    chmod 600 /tmp/cm.cfg

Never commit the token, never echo it, never put it in a build script. Every
call below reads it from `/tmp/cm.cfg` with `curl -K`.

## Trigger a build

    curl -sS -K /tmp/cm.cfg -X POST \
      -d '{"appId":"6b3040b98dd8dc2cb657ebb4","workflowId":"android-apk","branch":"engine"}' \
      https://api.codemagic.io/builds
    # -> {"buildId":"..."}

Check the branch first: the build compiles whatever that branch points at, so
confirm the commit and the version in `pubspec.yaml` at that commit before
starting, or the wrong commit ships silently.

## Follow it

    curl -sS -K /tmp/cm.cfg https://api.codemagic.io/builds/<buildId> \
      | jq -c '.build | {status, branch, version, artefacts, steps:[.buildActions[]?|{name,status}]}'

Statuses run `waiting` -> `preparing` -> `building` -> `finished` (or `failed`).
A failed step's log is at the `logUrl` of that step in `buildActions` — fetch it
with the same `-K /tmp/cm.cfg` and strip the HTML.

## Get the artifact to the signing machine

The artifact URL in the build object needs `x-auth-token`, so an agent without
the Codemagic token cannot fetch it. Mint a short-lived public link for that one
artifact instead:

    SEC=$(curl -sS -K /tmp/cm.cfg https://api.codemagic.io/builds/<buildId> | jq -r '.build.artefacts[0].path')
    EXP=$(python3 -c "import time;print(int(time.time())+7200)")
    curl -sS -K /tmp/cm.cfg -X POST -d "{\"expiresAt\":$EXP}" \
      "https://api.codemagic.io/artifacts/$SEC/public-url"
    # -> {"url":"https://api.codemagic.io/artifacts/.eJw...","expiresAt":"..."}

That URL needs no credentials and can be pasted to the signing agent:

    curl -sSL -o moneyday-<version>-arm64-unsigned.apk '<the public url>'

Two hours is enough; mint a fresh one if it lapses. Never mint one and leave it
lying around: anyone with the link can download the file.

## Naming, signing and publishing

- Codemagic strips `+` from artifact file names: version `0.3.97+210` arrives as
  `moneyday-0.3.97210-arm64-unsigned.apk`. The version inside the APK is
  correct (`versionName 0.3.97`, `versionCode 210`).
- Publish as `moneyday-<version>-arm64.apk` with the `+` intact, because the app
  compares the version string it reads from the package.
- Sign with alias `moneyday-release`. Before publishing, check the certificate is
  `37:A4:17:50:52:5C:75:E3:98:1E:58:48:D8:39:70:83:D0:E1:44:EA:4A:AC:27:45:FE:AE:D8:A1:B1:EE:F0:D2`
  (RSA 4096, valid to 2054). A different certificate means the build will not
  install as an update over the one on his phone.
- Verify what came back before trusting it:

      apksigner verify --print-certs moneyday-<version>-arm64-unsigned.apk   # must say "DOES NOT VERIFY" before signing
      aapt2 dump badging moneyday-<version>-arm64-unsigned.apk               # package, versionCode, versionName, native-code arm64-v8a

## What has already gone wrong

- **GNU sed vs BSD sed.** `tools/version.sh` runs `sed -i "s/.../.../" file`,
  which is GNU syntax. On macOS, BSD sed reads the script as a backup suffix and
  dies with `extra characters at the end of l command`, three seconds into the
  build. `codemagic.yaml` therefore installs `gnu-sed` with Homebrew and puts
  its `sed` first on PATH. Do not remove that step.
- **Flutter's exit code is not the check.** `flutter build apk` looks for
  `app-release.apk` and exits non-zero when AGP has named the file
  `app-release-unsigned.apk`. The workflow ignores the exit code (`|| true`) and
  then checks that an APK file actually exists, which is the real test.
- **The artifact URL is not public.** Without `x-auth-token` the build object's
  artifact URL returns 401; use the `public-url` endpoint above for handoff.
- **Same source, different bytes.** Two machines building the same commit produce
  different sha256 sums (Android release builds are not reproducible here). The
  hash identifies a file, not a source revision.
- **The public-repo window.** Opening the repository to use GitHub Actions'
  free public-repo minutes was a stopgap, and it exposes the whole repository
  (every branch and all history) for the length of the build. Do not do it.

## Never

- Never put the release keystore, its passwords, or `android/key.properties`
  into the repository or into Codemagic.
- Never make the repository public for a build.
- Never build from `main`: it is the old web app.
