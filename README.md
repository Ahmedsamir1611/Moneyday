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

## Open work (kept here so it survives a long night)

- [x] Link and add, walked on a build (17 Dec 03:38): the sheet opens on the waiting message, the save writes the sender and points the bank at the account, the card then reads "Into CIB" with the sender chip, and a bank that was not linked keeps its own unlinked state. Found and fixed on the way: an empty account id defeated the `??` fallback in `_linkAndAdd`, so the link wrote a sender with no account behind it.
- [ ] Link and add from a cold start (app reopened, nothing held, a new message arrives).
- [ ] Sign-in walked through the app UI against sync-test-20261216@example.com (the two-install proof so far runs the sync layer, not the screens).
- [ ] Standard Chartered, Revolut, Vodafone Cash logos, in the browser. They keep monograms until then.
- [ ] Wipe the three proof rows (SPINNEYS, SALARY, UBER) from the test account once the app-UI sign-in walk is done.
- [ ] Automation notice: seen on a phone. Written and tested here (lib/data/auto_notice.dart, one batched notice per read, silent for old messages and for held ones, on the reminders' own permission), but no phone has shown one yet.
- [x] The import section's ticked state (17 Dec 03:51): section sits below the whole banks list, so scroll past every bank card; heading counts the candidates, rows tick by default, "Untick all" present. Removed the second copy of the count that printed directly under the heading.
- [ ] Import list, duplicates: the demo candidates render SPINNEYS / UBER / AHMED received twice each as separate ticked rows, and the heading count (12) disagrees with the button ("Add 9 messages"). Either mark the repeats "Already added" or drop them, and make the heading count the same thing the button counts. Seen in w-add-0.png.
- [ ] Import commit: tap "Add N messages" and capture the result dialog (the button sits below the list, past the 4000px scroll the last run reached).
- [ ] Ignore walk on a held row.
- [x] Analysis repeats the empty-state sentence under three headings (the figures block, Where it goes, Category trends). That is what the web version does, and the standing rule is to match the web exactly, so it stays. Deliberate parity, not a defect: do not "fix" it.
- [x] The "Goes into" chip in Arabic is proved by a widget test rather than the harness (test/chip_arabic_test.dart): Arabic, right to left, the bank with no account renders the hollow circle and the page renders no plus icon at all.
- [ ] Known empty-state gap, kept on purpose: the Budget screen with no budgets is a heading, an Edit link and one line ("A budget per category carries to every month until you change it."), with no "add your first one" instruction. The web says the same one line and nothing else (checked on the live site, 17 Dec 10:32), so this is parity, not a miss. If it is ever filled in, fill it in on the web first.
- [ ] Duplicate-text check on every screen, both languages: two near-adjacent lines carrying the same words, or a count printed in a heading and again in the body. Three separate screens have done this; treat it as a pattern. Look for it deliberately on every page in the walk; assert it from the semantics tree if that turns out cheap.
- [ ] Tap harness: taps now come from Flutter's semantics tree (`tapText` in tools/tap.mjs) and land on card buttons and sheet controls (proved by a tap that removed a bank card). The held rows' Link and add / Ignore still do not respond. Tried and failed, so do not repeat: painted-coordinate clicks at 1/1.866 and 1/2 scale, a 40ms press-release gap, press-release with no gap, a 900ms long press, DOM click on the semantics node, and a sweep of clicks at y = 480..690 in steps of 20 at two x positions (every capture identical). Clicks at y=414 on the same scrolled page do work, so the boundary is somewhere between. Next idea: dispatch touch events instead of mouse events, or drive the sheet from the review hook `linkheld=1` (already wired, needs the sim to have finished before the page builds).
