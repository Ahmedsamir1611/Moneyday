# Moneyday, the Flutter rebuild

Newest first. One entry per build that reached Ahmed's phone, with the engine
commit it was built from, the version string in the app, and what changed in
plain language.

The branch is `engine`. It is where this rebuild lives: every build below was
cut from a commit on it. The web app in production is the same tree compiled for
the browser: `tools/web_build.sh` builds it and what that produces is uploaded
to moneyday-app.pages.dev. The `web` branch carries the same commits, so the
browser and the phone never drift apart.

Version strings did not always move with a build. Where the string repeated,
the entry says how the build could be told apart on the phone.

## Moneyday Admin, the shell that replaced the TWA · 25 December 2026

The Trusted Web Activity built earlier tonight installed on his phone and
closed the moment he opened it. Its manifest, signature and assetlinks all
checked out and there is no device here to read the runtime error, so it was
replaced rather than patched blind.

1.1.0 is a shell with no WebView and no TWA: it hands
https://moneyday-admin.pages.dev/ to the phone's own browser, first as a Custom
Tab (the `CustomTabsService` query is in the manifest so it can bind on Android
11+), and if that throws, as a plain ACTION_VIEW. The worst case is a browser
tab with an address bar. Source and notes are in `admin_app/`.

Icon: the Moneyday navy mark with the toggle badge he picked. Same package and
same signing key as the TWA, so it installs over it as an update.

## Moneyday Admin, the Android app · 25 December 2026

Not a build of this app: the admin panel as an installable Android app, which
he asked for tonight so the panel is not a browser tab on his phone. It is a
Trusted Web Activity, package `com.moneyday.admin`, opening
https://moneyday-admin.pages.dev/ and nothing else, downloadable at
https://moneyday-app.pages.dev/admin/.

Everything needed to rebuild it is in `admin_twa/` at the root of this repo:
the manifest the project is generated from, the assetlinks file the site must
serve, and a README with the build steps. The signing key itself is kept out of
the tree by the rule at the bottom of `.gitignore`; it is RSA 2048, alias
`moneyday-admin`, valid until 2054, and needs to be preserved somewhere
permanent because it is the app's identity. The
certificate is `35:29:C5:A6:03:FB:76:AD:73:EB:9F:26:60:8A:4B:C2:A1:53:F6:42:B3:FD:40:2F:13:B9:FD:1B:86:3D:78:41`.
Lose the key and the next build is a different app that every phone must
uninstall first.

Not proved: an install, a launch, or Google sign-in. No device here. The
signature is verified and Google's Digital Asset Links service resolves the
fingerprint, which is the part that decides whether the address bar appears.

## 0.3.81+194 · engine `HEAD` · 25 December 2026

**The update is a bottom sheet inside the app, and nothing else.** After
sign-in the app reads the panel's current release, and when it is newer than the
build on the phone it rises over whatever screen he is on: the icon, the version
and the size, three lines of what's new in his language, "your data is not
touched", a full-width Update now, and Later as plain text under it. There is no
drag handle and no close button, and it does not close on a tap outside or a
swipe - Later is the only way out. When the panel's minimum supported code is
above this build the Later line is gone and nothing else changes.

Pressing Update now turns the same sheet into the download: Downloading with the
percent and the size on the right, a progress bar under it, the line that he can
keep using the app while it downloads, and Cancel at the bottom, which stops the
download, deletes the part file and closes the sheet. Arabic mirrors the layout
right to left with Arabic-Indic digits.

A notification was built and then taken out at his direction: he wants the
prompt inside the app, not a system notification in the shade. The WorkManager
job and its channel are gone from the tree; there is no `app-updates` channel,
nothing posts to the shade, and the app asks for no new permission.

Not proved: an actual install. No device and no emulator here, so the download,
the SHA-256 check, the certificate check and the installer handoff are written
and analyse clean, and none of them has been seen working.

## 0.3.80+193 · engine `HEAD` · 24 December 2026

**The app can update itself now, from the panel.** On launch, and again when it
comes back after six hours, it reads `app_config` and the current row of
`app_releases`. If the published version code is above the one installed, it
shows a sheet with the notes in the app's language; if the installed code is
below the panel's minimum, the same sheet cannot be dismissed. Update now
downloads the APK into the app's cache with a progress bar, checks the file's
SHA-256 against the published one, checks its signing certificate against the
certificate this app is installed with, and only then hands it to Android's
installer through a FileProvider URI. Anything that fails a check is deleted
and never reaches the installer.

**The panel can also stop the app.** Maintenance mode is a full screen with the
panel's own words, an announcement is a dismissible strip above the shell, and
the phone writes `last_seen_at`, `app_version`, `app_version_code` and `device`
to its profile row so the panel can see which build each person runs.

Not proved yet: an actual install. This box has no Android device and no
emulator, so the download, the two checks and the installer handoff are written
and analyse clean, and the install path itself has not been run once.


## 0.3.79+192 · engine `5a1ffeb` · 24 December 2026

**The browser sign-in comes back to the right address.** `kWebAuthRedirect` still pointed at
`https://moneyloops.pages.dev/app/`, which is where the web app used to live. Supabase's Google
sign-in is a full-page redirect, so the browser left this site, came back to the old one, and the
session landed there: on moneyday-app.pages.dev the button could never finish. The constant now
names `https://moneyday-app.pages.dev/`. That origin also has to be on the project's redirect
allowlist, which is a dashboard setting and not something the app can do for itself.

## 0.3.82+195 · engine `HEAD` · 25 December 2026

**Home opens on the cycle that holds today, even when the app never closed.**
The period was worked out once, at launch, and nothing recomputed it while the
process stayed alive. His phone had been in the background since before
midnight, so at 01:10 on the 25th - with a cycle that starts on the 25th - it
resumed on the cycle it launched on: 25 Nov - 24 Dec, "day 30 of 30, 0 days
left". The period is now re-derived on every resume, from today and the start
day. A month he moved to by hand stays where he put it, and opening the app
still lands on today's cycle.

New tests: a resume on a new day moves the cycle, a hand-moved month survives a
resume while a relaunch lands on today, and the new cycle is current from
00:00:00 on its first day.


---

## Audit A — engine `8c3a477` · 0.3.79+191 · 24 December 2026

**The month boundary survives the two nights the clocks move.** His period runs
from the 25th to the 24th, so the one that opens 25 March always contains the
night Egypt's clocks go forward. `periodEndOf` walked back from the next
boundary by 24 elapsed hours, and on that night 24 hours lands on the day
before: `periodEndOf('2026-03', 25)` came back as 23 April at 23:00. The header
therefore read "25 Mar - 23 Apr", the period counted 30 days instead of 31, and
Home's days-left and the daily average that come off the same number were off by
one for that fortnight. The October period had the same shape waiting on the
other side of the year.

Every date in `period.dart` is now a calendar day: the end of a period is built
as the day before the next start with the calendar rolling the month, and every
count between two days goes through UTC, where a day is a day. The one night a
year whose midnight the clocks skip still returns 01:00 on the right date,
because 00:00 does not exist there and every caller prints or compares the date.

New test: `period_dst_test` walks 2024-2028, every month, five start days
(1, 2, 15, 25, 28) - 9,435 checks - asserting the length the calendar gives, that
day *n* is the date the calendar gives, and that the date maps back to day *n*.

**Every other date in the app is a calendar day too.** The same mistake the month
boundary had was in four more places, and each one is a date he reads:

- A credit card's due date. The window is added as elapsed hours, so a charge on
  1 October with the 55-day card came back due 23 November at 23:00 instead of
  24 November: the Activity row and the card screen named a due date a day early
  for every charge whose window crossed the night the clocks went back. The days
  are added to the day of the month now and the calendar rolls the month.
- The forecast's run-out date, and the two day counts beside it. `daysToEnd` and
  `daysShort` were subtracted in elapsed hours, so a 31-day month read as 30
  across the clock change. They go through a new `calendarDaysBetween`, and the
  run-out date is built from the calendar.
- Activity's "Yesterday" header. A day was taken off the clock rather than the
  calendar, so on the night the clocks go forward the header named the wrong day.
- The calendar strip's last day on Home, for the same reason.
- Analysis's week labels on the three-month range. Each bucket was stepped seven
  times 24 hours from the first day, so after the clock change a bucket started a
  day early and the label under the chart named the wrong week.

New test: `card_due_dst_test`, which pins the rule he gave (1 November on a
55-day card is due 25 December), both clock changes, every month of a year, and
the day count between two dates.

**The outbox goes down before the rows.** A save is a run of separate writes,
and the process can die in the middle of it. The rows were written first and the
operations that send them last, so a kill in that gap left the worst pair the app
can hold: a row on the phone the account has never heard of, with nothing left
to send it. It shows on every screen as saved and never leaves the device, which
is the shape of the rows that disappeared on him on 19-20 December. The
operations are written first now. The worst a kill can leave is an operation
whose row is not in the cache yet, and that heals itself, because the operation
carries the whole row: the next launch sends it and the pull brings it back.
New test: `outbox_lands_after_a_kill_test` pins both halves, and the recovery it
depends on was run here against the real engine with a fake remote: an operation
with no row in the cache still reached the account, and the row came back into
the ledger with its revision.

**Deleting an entry works again.** Every delete - one entry, a selection, an
account - removed the row from the account through the OLD server's endpoint,
with the Supabase access token. That endpoint answers 401 to a token it does not
know, so the delete was read as a failure and the row was put back on the screen
with "Could not read the account": a delete that had worked looked like one that
had not, and the row only went away later, on the next pull. The deletion had
already been queued on the sync engine a line earlier, which is the path that
works, so on the account's database the old call is now skipped entirely.

**A save that failed on the phone says so, on every screen.** `persist()` caught
a failed write, set a flag, and that flag was shown in exactly one place: a row
in Settings. So if the phone's own storage refused a write, the app kept taking
entries, every screen showed them as saved, and the only warning was buried
where he would never look. There is now one unmissable state: a strip above every
screen, in both languages, saying the last changes are not on the device and
offering the one button that can fix it, which is a real save rather than a
special path. It cannot fire falsely - it is set only when a write that completed
threw, never while one is still running - it stays until a save lands, and the
mark is kept on disk so a phone that failed a save and was closed still says it
when it opens. Unverified in the UI: this machine cannot build, so the release
side has to see the banner on a build before he does.

**The overdraft rule now speaks his language.** The database refuses a movement
that would take an account under zero with its own two codes, MD001 for a
balance and MD002 for a card's credit. The app treated them as bad signal: it
retried five times over thirteen minutes and then parked the row with the
database's English blob and a code on the end, on a screen that may be Arabic.
They are a final refusal and they are now read as one, and the sentence he sees
is the app's own, with the account and the money the trigger named, because it is
the same rule that refuses him before he writes.

**Two more things still asked the old server.** The app keeps talking to the
previous backend for three jobs, and it has never heard of these accounts.
- The reset on the Profile page asked it to mail a reset link, and it answered
  that it had. It has no such address, so no mail ever came: a wrong success on
  the one flow where waiting is the worst outcome. On the account's database the
  request now goes to the server that holds the account, and a failure says so.
- The verified badge was read from the old server's record endpoint, which
  answers 401 to these accounts, so the badge never moved again after sign-in. It
  comes from the account's own session now.
The third, the app lock's passcode reset, is still on the old server and is not
fixed here: it asks for a code by mail, and the account's database sends a link
unless its mail template carries the code token. That is a decision about the
template, not a line in the app, so it is written down rather than guessed at.

**The balance rule compares money the way it is written.** A balance is a running
sum of doubles, and a sum can land a hair under the figure it should be: 10.10
and 0.20 come to 10.299999999999999. The refusal compared the movement with that
raw, so spending exactly 10.30 against it was refused, in a sentence that printed
the balance as 10.30 - the app telling him he had the money and refusing to let
him spend it. Both sides are compared in whole piasters now, and one piaster past
the balance is still refused, so the rule has not been loosened, only made to
agree with what it prints. Checked here with the plain Dart SDK: a balance of
10.299999999999999 refuses 10.30 before the change and allows it after; 10.31 is
refused on both sides, and so is 0.01 against nothing. New test:
`balance_cents_test`, including the card's limit compared the same way.

**A password left the tree.** `tools/live_sync_proof.dart` carried a throwaway
account's address and password as constants, which puts them in every clone,
every bundle handed around and every screenshot of a diff. Both now come from
`MONEYDAY_PROOF_EMAIL` and `MONEYDAY_PROOF_PASSWORD`, and the script stops with
a sentence and exit 64 when they are not set instead of signing in with nothing.

**The login screen has no dead band on a desktop.** The artwork sat pinned to the
top of a slot it never filled, so on a wide screen every spare point collected in
one strip between the picture and the buttons - about 220 of them at 1600x813,
which is the empty space he refuses on any screen. The slot is the artwork's now:
it is centred and allowed to grow into it, and a short phone still scales it down
rather than crowding the two methods.

**The deployment carries its own headers.** `web/_headers` ships with the build,
so the policy travels with the code instead of living in a dashboard nobody can
review: a Content-Security-Policy written against what this build actually loads
(its own origin, canvaskit's wasm and eval, the bundled faces, Roboto from
gstatic, the Supabase project over https and wss, accounts.google.com for the
Google client), HSTS, frame-ancestors 'none' with X-Frame-Options DENY, a
referrer policy, a permissions policy that closes the camera, the microphone,
location, payment and USB, and no caching for index.html or version.json so a
stale shell can never be served. Unverified until it is deployed: this machine
cannot build the web bundle, so the release side must load the app - Google
sign-in included - with the file in place and say what the console says.

## 0.3.78+190 · engine `d922270` · 24 December 2026

**The browser build is live, and the screens a person meets before the app are
fixed.** moneyday-app.pages.dev serves this commit, built by tools/web_build.sh
and uploaded to Cloudflare Pages. The eight captures below were read against
that deployed build, not a local render.

**Reset sends a link, and says so.** On the web the sheet went through a
cross-origin call that a browser would not make, so the flow could not work at
all. It now calls Supabase's own resetPasswordForEmail from the page, and every
word on the sheet matches what actually happens: the intro says a link is
coming, the button says "Send the link" (the phone keeps "Send the code",
because there a code is what arrives), and the confirmation names the address it
went to. A malformed address is refused before anything is sent, and a refusal
from the server is reported in the server's own words.

**Sign-in answers before it asks.** An empty email, a malformed email and an
empty password each get their own sentence instead of a request that comes back
with nothing a person can act on.

**The confirm-password eye works.** It had never been given a callback, so it
was a drawing. Both eyes are now a 44 box with a button label for a screen
reader.

**Create account stopped clipping.** The narrow layout asked for the sheet's own
maximum height as a minimum, which pushed the button off the bottom of the
screen. It takes what the content needs, and its back arrow goes to Sign in
rather than the landing.

**Terms and Privacy are links.** They are real spans in the sentence with a
44-tall target around each word, and opening one writes /legal/terms or
/legal/privacy into the address, so the browser's back button has an entry to
return to. The pages themselves hold their text to 640 and centre it, and their
back control is a 44 box with a label.

**The legal text matches the app.** The guest-mode section is gone from the
terms in both languages and the sections after it renumbered, "an Android app"
now reads Android and the web, and the privacy page no longer says entries are
kept in the clear.

**index.html is a real document.** Title, description, theme colour, Open Graph
and Twitter tags, viewport-fit=cover, a black page behind the canvas that
follows the app's stored theme, and a boot mark removed on the first frame so a
slow load is not a blank white page.

Not proved: the reset mail itself was never sent. The Supabase project's Site URL
still points elsewhere, so a mailed link would land on the wrong host; that
setting is the one thing still open.

---

## Build F — engine `1b41cb2` · 0.3.78+190 · 23 December 2026

**The locked banner stops lying.** It was raised by a signed-out first frame
reading the account's sealed ledger with no account key behind it, and nothing
cleared it when he signed in. A signed-out launch now draws nothing of an
account's copy and calls nobody locked; the account path sets the banner from
its own read, so signing in clears it in the same run; and a sealed copy that
will not open falls back to the plaintext beside it instead of reporting the
account as empty. New tests: `locked_launch` (3), and `migration_0374` follows
the new rule.

**The three account screens are one design.** Sign-in, sign-up and verify now
share the header, the spacing scale, the 56/16 fields and the ink primary
button. The back or close control keeps its 44 box at the page edge with the
brand centred on its own row under it; the fields grow from 50/52 to 56 with
radius 16 and 16 of padding; the primary is the ink fill with the label
inverted (`#FFFFFF` with a black label in dark, `#0D1430` with white in light)
and the links keep the accent.

**The guest path is gone** — no link on either screen, no `_enterGuest`, no
`store.enterGuest`, and its string with them. The verify screen keeps its
behaviour and only its shape changed: its pill buttons became the same 56/16
rectangle.

New captures: `signup_en_dark`, `otp_en_dark`, the sign-in form in both themes,
and the goldens the header moved.

---

## Build E — engine `8823e38` · 0.3.77+189 · 23 December 2026

**The legal pages set their lead-ins bold.** They were printing the markdown:
"**Your account.**" appeared on the page with its asterisks. A block now
carries a lead field and two kinds — a paragraph that opens with a lead-in, and
a bullet that does — so the generator splits "**Your account.** When you
create…" into a bold lead and the sentence, and the page draws it as one rich
text: the bold part sits inside the same wrapped paragraph in either direction,
with no asterisks anywhere. Eleven lead-ins across the two documents, and the
three bullets in "Where it is stored".

**The security section says the two things the code actually does.** A phone
that cannot use its key at the moment of a write keeps the value unsealed rather
than losing it, and seals it on the next save. The pictures sentence now names
the profile picture beside the receipt photos. Both languages.

The captures were read this time rather than the code trusted: the bold lands,
no markers, Arabic runs right to left with the same hierarchy, dark is true
black.

---

## Build D — engine `2c2faf2` · 0.3.76+188 · 23 December 2026

**The ledger on the phone is sealed.** Until now the rows on the device were
plain JSON under `moneyday.v2.*`: the cached tables, the queue of changes
waiting to go up, and the copy the first frame draws. A new Kotlin
`SecureVault` holds an AES-256-GCM key in the Android Keystore, one per
account, and `open()` never creates a key — a missing key is *locked*, never a
new key written over old rows. `LocalCache` reads the sealed copy first and the
plaintext second, writes sealed, and runs a one-time move: seal each value,
open it again, compare it row by row with what is still plaintext (the outbox
in order), and only a match deletes the plaintext. A phone that cannot seal
keeps its rows in plaintext rather than dropping them. A locked phone says so on
Home instead of looking like an empty account. `main()` switches the lock on
before the store opens.

The display cache is sealed the same way, every table and its meta, and it
writes nothing at all when the phone cannot seal, so no row of his is left in
the clear anywhere on the phone. A launch also seals a copy an earlier build
left plaintext.

The upgrade path is tested from the exact state 0.3.74 leaves behind: the rows
read back the same, no plaintext ledger, outbox or display-cache key is readable
afterwards, the outbox stays queued and goes up on the first sync, a sealed
value that cannot be opened reports locked instead of an empty account, and a
phone that cannot seal migrates nothing. New tests: `secure_ledger` (8),
`cache_lock` (6), `ledger_locked_note` (2), `secure_enabled` (1),
`migration_0374` (4).

**A new sign-in screen, and his own legal text.** The landing is the brand mark,
the wordmark, the existing subtitle, the artwork in the flow above the button
stack, then Google when it is ready, the email pill, the guest link and the
terms line. The form has the eye reveal, "Forgot password?" above the button and
"New here? Create an account" below. The artwork is drawn once, in the flow, so
it no longer double-draws in Arabic. The four legal documents are generated from
the supplied markdown with only the contact address substituted, and a tap on
either terms span opens the legal page with the palette and strings passed in.
Dark is true black `#000000` flat.

**The privacy page now says what the app does.** The paragraph that said the app
adds no encryption layer of its own was true of 0.3.74 and false of this build.
It is replaced by four paragraphs, English and Arabic in the same order: the
sealed copies; AES-256-GCM with a 256-bit per-account key made inside the
Android Keystore that never leaves it, is not derived from the passcode and is
not tied to the screen lock; a sealed copy that cannot be opened says *locked*
and pulls from the account again rather than showing an empty account; and the
two exceptions, entries added without signing in and receipt photos, which the
lock does not cover. No other wording in either document changed.

This is the first build after 0.3.74. The sealing pass carries version 0.3.75+187
inside the tree; it never shipped on its own, so 0.3.76+188 is the version that
reached the phone.

---

## Build C — engine `a097a13` · 0.1.71+72 · 19 December 2026

**Automation: the senders list, and why it was full of noise.** His Automation
screen listed about fifty senders as banks — Microsoft, Amazon, TikTok, a
courier, bare phone numbers. The check that decided "this sender is a bank"
only asked whether the address contained a letter, and every brand name does.
It now counts, per sender, how many of its messages carry a money figure, using
the same amount parser the ledger uses. A sender with none is not offered.

The list is one collapsed row — "Senders found in your messages · 15" — closed
by default, one line tall. Tapping it opens a picker: the senders that have sent
money first, everything else below, a tick per sender, and one button that adds
only the ticked ones. Nothing is pre-ticked, nothing is created until he presses
it. A row now reads "51 رسالة · مش متضاف كحساب" — the count, and that it is not
an account yet.

**Category picker in the entry sheet** wears the same card as Categories in
Settings: a rounded tile carrying the group's icon, the name in bold, the
"N sub-categories" line under it, and the chevron on the edge that turns when
the group opens. Children are indented past the tile, so an open group reads as
a heading over its rows instead of one more row beside them. He could not tell
the two levels apart before.

**Arabic counts.** Message and category counts now follow the Arabic rule:
one, two, a few, then the singular again from eleven up. "51 رسائل" was wrong;
"51 رسالة" is right.

## Build B — engine `4b08796` · 0.1.71+72 · 19 December 2026

**Motion.** He said the app is fast but nothing moves. The root cause was not
missing animation: the app honoured the phone's "remove animations" setting, so
on a phone with that option on, every transition, sheet and count-up finished
instantly. The flag is now cleared once at the root and motion is the app's own.

Then the surfaces he named: pages slide in from the side he moved towards over
320ms; the dock's fill travels between tabs instead of jumping, and the icon it
lands on lifts and crosses to white as it arrives; the + button slides away and
returns instead of blinking out; sheets arrive at 300ms; Home's body fills in as
a staggered list; a deleted row fades and collapses before it goes, so it does
not vanish between two frames; a long press on an account answers with a haptic
before the sheet opens.

**The transition defect from his recording** — two screens drawn over each other
at 00:21 — was the page route being built with `opaque: false`. A non-opaque
route keeps the page below painted for good, so the sign-in gate, whose own
background is transparent, composited the screen underneath into itself. The
route is opaque now.

## Build A — engine `7875b92` · 0.1.71+72 · 19 December 2026

First build he confirmed working on his phone after the database cutover.

- **Add goal** now shares the right edge with Add account. The Goals header
  alone carried a 78px inset to dodge the floating button, so it stopped short
  of the margin.
- **Google sign-in** is on the button as Google's own mark, not a drawn letter.
- **The sign-in screen shows work while it works**: a spinner in the primary
  button, every field and link disabled while a request runs, the error back on
  the same screen. A second tap cannot fire a second request.
- **The old document path is gone**: the Settings copy row, the copy on launch,
  the share sheet, the `_api` fallback, the local document read and the retired
  flag. A signed-in phone reads what the last save projected; the document is
  only consulted when there is no cache at all. Guest mode still uses it as its
  ledger, and nothing on the phone was deleted.

## 0.1.71+72 · engine `473e2e0` · 19 December 2026

**Google sign-in, done natively.** The first attempt was a browser round trip,
which failed on his phone with `Error 400: redirect_uri_mismatch`: a custom
scheme is not a valid redirect for a web OAuth client, so that flow could never
complete. The app now uses Google's own account picker, takes the ID token and
exchanges it with the account's auth server. The Android OAuth client (package
name plus signing certificate) authorises the app; the web client ID is only the
audience. Nothing is registered anywhere, so there is no redirect to mismatch.
Confirmed working on his phone.

## 0.1.71+72 · engine `82af2d4` · 19 December 2026

**Supabase as the only backend.** Sign-up and sign-in moved onto the account's
own auth server, with a session that survives a force-close and a sign-out.
Proven against the live project before the flag was flipped, then on his phone.

## Earlier in the rebuild

These entries are **partial**: they are reconstructed from the commit history
and the version bumps in the app, not from a record of each delivery. Dates are
the commit dates, not necessarily the day a build reached him.

- **0.1.52** — the last build before the database cutover. Ledger reads correct
  on the web app's document, import and automation working.
- **0.1.29** — the gate for the ledger-read fix; bills' start and end dates and
  the spacing pass behind it.
- **0.1.19+20** — counters on the account detail screen, staggered Settings and
  Automation sections, row press feedback, the Activity selection bar rising into
  place, page transitions, sheet timing, staggered Home rows, the dock icon.
- **0.1.1 / 0.1.0** — the first installable builds of the rebuild, signed with
  the debug key, arm64 only.
- Before those, the rebuild itself: the screens were ported from the approved
  web design frame by frame, the model and storage moved from the web document
  to a device store, and the automation (bank messages read on the phone) was
  built. The commit history on `engine` is the detail; this entry is a summary,
  not a record of deliveries.
