# Moneyday - Flutter

A Flutter build of Moneyday that shares the web app's data layer, so the same
history opens on both and nothing is entered twice.

## What is here (batch 1)

- `lib/design/tokens.dart` - the design tokens, transcribed from the shipped
  web app's token layer (`--ml-*` / `--accent` on moneyloops.pages.dev):
  canvas, surface, ink, ring, positive/negative, accent, spacing, radii, and the
  canvas gradient layers.
- `lib/design/theme.dart` - the palette scope, the type scale (IBM Plex Sans /
  Plex Sans Arabic / JetBrains Mono) and the canvas painter.
- `lib/design/components.dart` - the design vocabulary: top bar, month bar, accent
  hero, quick tiles, goal tile, cards, rows, bars, donut, segmented filter,
  search field, chips, dock.
- `lib/data/` - models, the seven-key local cache, and the `/api/data` client.
- `lib/screens/home_screen.dart` - Home: month bar, hero, four quick tiles, goal,
  "Where it went", recent rows, budget bars.
- `lib/screens/activity_screen.dart` - Activity: month bar, search, the four-way
  filter, account chips, rows grouped by day.
- `lib/shell.dart` - the six-tab dock and the canvas. Analysis, Bills, Budget and
  Accounts are placeholders until the next batch.
- `lib/i18n/strings.dart` - English and Egyptian Arabic copy.

## Data layer

Same store as the web app, not a second one:

- local cache: `money-tracker.settings.v1`, `.entries.v1`, `.accounts.v1`,
  `.categories.v1`, `.budgets.v1`, `.goals.v1`, `.bills.v1`
- sync: `GET`/`POST https://moneyloops.pages.dev/api/data`

Until a session token is wired, the app opens on demo data and says so under the
brand.

## Run

```
flutter pub get
flutter run -d chrome --dart-define=... # or: flutter build web
```

Review switches (web): `?theme=light`, `?lang=ar`, `?screen=activity`.

## Fonts

IBM Plex Sans, IBM Plex Sans Arabic and JetBrains Mono, instanced to static
weights 400/500/600/700 from the Google Fonts variable files.

## Building the APK

One entry point, used by a person and by CI:

    bash tools/build_release.sh

It regenerates `lib/data/version.dart` from `pubspec.yaml` before building, so a
checkout can never ship a stale version string, then runs
`flutter build apk --release --split-per-abi`.

What the machine needs, because the project cannot supply it:

- Flutter SDK, and a JDK 17 or newer (the Gradle wrapper is 9.5, which refuses 11).
- Android SDK with the licences accepted; the build installs the platforms it needs.
- CMake and Ninja. One package in the tree carries native code, and without Ninja
  the build stops at the jni configureCMake step.

`android/gradle.properties` carries normal-machine memory settings. On a small
box, pass your own limits instead of editing that file:

    GRADLE_OPTS="-Dorg.gradle.jvmargs=-Xmx384m -XX:MaxMetaspaceSize=256m" \
      flutter build apk --debug

A debug APK needs no ahead-of-time compile and will build where a release will
not; a release APK is the one to ship.

## Device permissions and what they cost later

The build reads bank SMS to record entries, and schedules reminders. Both are
asked at the moment the feature is switched on, never at launch, and both
degrade to a plain sentence on screen when refused.

- `POST_NOTIFICATIONS` and `RECEIVE_BOOT_COMPLETED` for the daily reminders.
  Scheduling is inexact (`inexactAllowWhileIdle`): exact alarms need a separate
  permission on recent Android, and a nudge a few minutes late beats a nudge
  that needs another grant to exist. The system restores the schedule after a
  reboot because of the boot grant.
- `READ_SMS` for the automation page. A message that carries only a one-time
  code is dropped in `SmsInbox.readNow` before anything can store or show it.

Note for the day this stops being a sideload: Google Play restricts the SMS
permission to apps whose core function is SMS, and a personal finance app is not
one, so a Play build would need a different source for those messages. This is
recorded rather than designed around; nothing in the current code depends on it.
