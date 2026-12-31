## 0.3.104 / 217 - the balances block takes the width, and one period everywhere, 31 December 2026

**The Account balances block on Home stopped short of the card edge.** Its rows
were laid out with two equal flex shares: the name took half the free width and
the figures were given the other half, but they only needed 97 of the 152 they
were handed, so the rest of that share stayed empty. On his 364-pt phone the
amounts and percentages ended 56 points before the edge every other card reaches.
The name now takes three shares and the figures two, with the group pinned to
the row's trailing edge, so the percentages finish on the same line as the
section's own link and the budget track above it.

- `lib/screens/home_screen_b.dart`: `_BalancesBlock`'s legend row - `Expanded`
  flex 3 for the name, `Flexible` flex 2 with `FlexFit.tight` for the amount and
  the share, still inside the `FittedBox` that keeps a 200% font from clipping a
  balance.

**The period is now written one way on every screen.** Analysis named both years
when a cycle ran into the next one - "25 Dec 2026 - 24 Jan 2027" - and every
other screen dropped them: "25 Dec - 24 Jan". He asked for the Analysis reading
everywhere, so `periodLabel` in `lib/data/format.dart` now carries the year on
both ends exactly when the two ends fall in different years, and keeps the
month's own name when his month starts on the 1st. Home, Activity, Bills (the
bar, the bill sheet and its range), Settings' month-start row and the account
detail header all read through that one function; Analysis keeps its own
multi-month label, which already had the rule. A period inside one calendar
year reads as it always did.

## 0.3.103 / 216 - the same two fixes, without touching his rule, 31 December 2026

**0.3.102 carried a change that was wrong and it is reverted here.** It let a
payment dated in the past keep that date, which broke the rule he set: a
payment dated in the past is recorded today, so a day that has gone by never
moves while he watches. `bill_payment_date_test` caught it. `payBill` is back
to his rule, and the older assertion in `bill_early_payment_test` that expected
the other behaviour is corrected to the rule it should have been testing - the
entry is dated today and its month is the period today falls in, never a
calendar month.

What stays from 0.3.102, unchanged and still proved: the Installments screen
builds its own scope, so it draws when it is opened as a page; and a bill
marked paid keeps his own mark through the account and the mirror, so it no
longer flips back to Upcoming after a sync or takes another bill with it.

## 0.3.102 / 215 - the blank screen and the bill that un-paid itself, 31 December 2026

**The Installments screen opened blank on his phone.** The screen is pushed as
a route, so it sits beside the app's home and not under the scope that wraps
it. It read that scope in its own build, which in a release build throws and
draws nothing at all: grey, no words, no spinner of ours. It now builds its own
scope from the store, the way the category tree and the settings pages do.

**A bill he marked paid un-paid itself, and took another bill with it.** The
Pay button writes his own mark, with no transaction behind it, because a bill
paid in cash never gets a bank message. On the way to the account that mark
lost its suffix and came back as a bare month, so the mirror that drops stale
flags read it as one from an older build and cleared it on the next save: the
bill flipped back to Upcoming after a sync. The same mirror, running on the
first tap, cleared the other bill's mark too. A paid month row with no
transaction behind it now comes back as his own mark, so it survives the
account, the mirror and every save after it.

- `lib/screens/installments_screen.dart`: its own `MoneyScope` and
  `Directionality`, built from the store, and an `AnimatedBuilder` so the list
  follows the rows.
- `lib/data/projection.dart`: a `bill_periods` row with an empty `entry_id` is
  read back as `yyyy-MM#hand`, the mark the Pay button writes.
- `lib/data/store.dart`: `payBill` keeps the date it is given instead of moving
  a past date to today, so a payment recorded on the 22nd settles the cycle the
  22nd falls in. This is the fault `bill_early_payment` had been failing on.

## 0.3.101 / 214 - installments, from the total to the last payment, 30 December 2026

**A purchase split over months had nowhere to live.** Categories could be named
after an installment, and that was all: no total, no count, no month the first
payment falls in, and nothing to remind anyone about. The money was in his head
and in a shop's paperwork, not in the app.

- `lib/data/installment.dart`: the plan - a total, how many payments, and the
  month the first one falls due. The app works out the rest: each payment is
  the total divided and rounded to the piaster, and the **last payment takes
  whatever is left**, so twelve payments of a total that does not divide evenly
  still sum to the total exactly. Nothing here rounds silently.
- Two tables, `installments` and `installment_payments`, one row per payment
  per period, with row level security on both. The app's identity for a payment
  is `installment_id|period`, and the row it writes carries the account's own
  id, so a payment marked on the phone and a payment marked on the web are the
  same payment.
- `lib/data/store.dart`: `saveInstallment`, `payInstallment`,
  `unpayInstallment`, `deleteInstallment`. Saving a plan writes the plan row
  and one payment row per period; shortening a plan from twelve payments to ten
  drops the two rows it no longer has and keeps the marks on the ten that
  remain. Paying the same month twice is one payment, decided by the plan's own
  list rather than by the caller.
- `lib/screens/installments_screen.dart`: the list, sorted by the next payment
  due, with what is left across every plan at the top. One plan opens to its
  own sheet: every payment in order, the next one ringed, paid ones checked and
  struck through, one tap to pay a month and one tap to take it back. The new
  plan sheet takes a name, a total, a count, and the first month **picked from a
  month picker** rather than typed, and the summary underneath updates as he
  types. The way in is a row under the Bills month bar: money owed on a
  schedule, listed next to the bills.
- `lib/data/reminders.dart`: the third reminder family. A payment is due on its
  own day, and the notice is its own slot family, so it cannot silence the
  four-hour nudge or the bill reminders, and they cannot silence it. The two
  older families keep their exact ids, times and bodies.
- `lib/i18n/strings.dart`: Arabic counts in Arabic. "خطتين · ١٠ أقساط فاضلة",
  not "٢ خطط" - one, the dual, the plural to ten, then the singular from
  eleven. The shared counter also printed Latin digits for three to ten and
  Arabic-Indic from eleven, so the same sentence could show both shapes; it now
  prints Arabic-Indic throughout, which reaches the existing seconds and
  minutes counts too.

## 0.3.100 / 213 - the delete that tells the truth, and the app's own motion, 30 December 2026

**A delete that half worked read as a delete that worked.** Deleting several
rows removed them from the list and said "deleted"; if the account refused one
of them, that row was still there and came back on the next read. The row was
gone locally and alive on the server, and nothing said so.

- `lib/data/store.dart`: `deleteEntriesEverywhere` returns `EntryDeleteOutcome`
  - `deleted`, `refused`, `anyRefused`, `firstRefusal` - instead of a single
  message. Ids the ledger does not hold are dropped before anything is queued,
  so a row deleted on another device does not queue a tombstone for a row that
  is not there. In database mode the tombstones are flushed before the sentence
  is spoken, and a parked refusal is read back **by the row's key in the
  account**, which is the id the database gave it and not the app's id: the
  first version of this compared the two, found nothing, and left the refused
  row looking deleted, which was the defect it was written to fix. The
  tombstone is cleared, the parked operation dropped, and the row put back. In
  token mode the rows are asked one by one, so a set that fails cannot put back
  a row the server did delete.
- `lib/i18n/strings.dart`: `deletedSome(done, total, why)` - "Deleted 3 of 4.
  <reason>" in English and Arabic, with the account's own words as the reason.
- `lib/screens/activity_screen.dart`: the screen uses the outcome, un-ghosts a
  refused row at once instead of after the exit fade it never earned, and the
  toast says what actually happened.
- `test/delete_outcome_test.dart` (new) covers the four shapes: a refused
  tombstone does not leave the row looking deleted, the row is still there after
  the account is read again, a delete the account takes leaves nothing queued,
  and an id the ledger does not hold gets no tombstone. `activity_after_delete`
  gains a screen test for the half-refused delete: four rows selected, one
  refused, the month draws the row that stayed, and the sentence reads
  "Deleted 3 of 4. entries: the account would not take this row".

**Every push now uses the app's own motion.** Three screens still opened with
the platform's default route: the assistant, the category tree, and the legal
page inside sign-in. All three now use `appPageRoute`, so every push in `lib/`
slides and fades the same way. `design/refusal.dart` stays a `PopupRoute` on
purpose: it is a refusal, not a page.

Also in this build: the first-load sentence and the username rule that went live
with 0.3.99, and the new-account save fix.

Tests: 723 passed / 157 skipped / 69 failed, against 715 / 157 / 72 before the
work. The three that moved are the screen tests in `activity_after_delete` that
used to hang on `pumpAndSettle` against the screen's own saving spinner; they
now settle in bounded pumps and pass. The 69 are the same families as before
this build, unchanged.

## Audit pass - the last row that overflowed at 200%, 28 December 2026

**The Accounts header was the one row still cut at the system's 200% text size.**
A render-tree probe over all six screens, in English and Arabic, dark and light,
at 364 points wide, named it: one horizontal row of `ACCOUNTS`, `Transfer` and
`Add account`. At 200% the two links measure 199 and 273 points in a 296-point
line, so the label was squeezed to nothing and the links ran 160 points past the
edge.

- `lib/screens/accounts_screen.dart`: the header measures its own label and links
  at the current text size. When they fit, the row is unchanged. When they do
  not, the label takes its own line and the two links wrap under it, end-aligned,
  one per line if that is what fits. Nothing is scaled down and nothing is cut.
- The probe now reports zero overflowing rows in all 24 combinations: six
  screens, English and Arabic, dark and light, at 200%, with the app's own
  fonts loaded (57 horizontal rows and 172 text runs walked in each run).
- Two follow-ups found while proving it. The row keeps the same 16-point gap
  between its two links when they stay on one line; the wrapped pair had it and
  the single line had lost it. And the header measures with the ambient text
  style merged in, because Arabic falls back to Plex Arabic: measuring the link
  style alone read the wrong width and chose the wrong arrangement in Arabic.

## Audit pass - what a second account found, 28 December 2026

No version bump: this branch is an audit, not a release. The build number stays
0.3.97+210 until a release is cut from it.

**Every account except the admin's could not save its own profile.** The guard
that stops an admin demoting itself asked whether the row it was writing was
*not* an admin instead of whether it *was* one:

    if old.id = auth.uid() and (new.is_admin is not true or new.disabled is true)

For an ordinary account `is_admin` is false, so the condition was true on every
update and the trigger raised "You cannot disable or demote your own admin
account." on every save: name, theme, language, accent, month start, currency.
The app showed the change and it was gone at the next launch, because the row it
never wrote was read back. The one account this was tested with is the project's
admin, so it passed there and the failure was invisible. That is the "language
and accent revert after restart" report, four days after it was called fixed.

- The guard now asks whether the row being changed is an admin's
  (`supabase/migrations/202612270001_guard_admin_self_only_admins.sql`). An admin
  still cannot demote or disable itself, and the last-admin check is unchanged;
  both were re-proved against the live database after the migration.
- **The app now says when the account refused a change.** The store kept the
  server's sentence in `profileError` and showed it nowhere, so a refused save
  looked saved. Settings carries the refusal, in the same red card the storage
  failure uses, with the server's own words under it.

**A screen reader said every header button twice.** "Assistant Assistant",
"Profile Profile", "Hide figures. Hide figures": the label sat on a `Semantics`
and again on the `Tooltip` inside it, and Flutter Web reads both. The three round
buttons declare the label once, exclude the child's semantics and carry the tap
themselves, so the control is still announced and still activates.

**Two lines that were cut mid-word now fit.** The Bills header said "Bills and
subscriptions you add…" on his phone's width; the subtitle is "Bills and
subscriptions". An account row cut the figure he actually needs ("Credit card ·
Available 9,569.28 of 2…"), so the row's second line may now take two lines.

**The suite compiles again.** `test/schema_constraints_test.dart` imported the
deleted `sms_inbox.dart`, and `test/version_label_test.dart` used the version
constants by names they no longer have, so `flutter test` could not load either
file and `flutter analyze lib test` reported 8 errors. Both fixed;
`flutter analyze lib test` is clean. `test/audit_fixes_test.dart` holds the two
behaviour changes above.

## 0.3.93 - a trial with no account, 26 December 2026

**The app can be tried without an account, and nothing it saves leaves the
phone.** A third entry on the login screen, under the two account buttons:
"Try without an account". What the person adds is stored under its own namespace
on the device and is never sent anywhere: no session, no anonymous sign-in, no
row. The old guest path was still in the tree with no way in; this gives it one
and closes the leaks around it.

- A trial writes only keys prefixed `trial:v1:`. The two writers that still used
  the account keys (the settings pass and the budget-only save) now go through
  the same prefix, so a signed-in launch cannot read trial rows and a trial
  cannot land on an account's keys. The session marker and the interface
  settings (language, theme, accent) stay shared on purpose: they are the
  device's preferences, not the ledger.
- A trial opens empty, always, even on a phone that was signed in a minute
  before: the store clears the in-memory ledger before the first write.
- A strip above every screen, in amber rather than any of the ten accents:
  "Trial - saved on this device only", with "Create account" on the end of it.
  It opens a notice that says what a trial is in three lines, offers "Delete
  trial data", and the one door out.
- The assistant and the receipt scan are off in a trial, and say why: both send
  data to a server, so they open a door to an account instead of failing.
- Creating an account from a trial asks one question, with no way to dismiss it
  by accident: keep what you made (uploaded once, then the device copy is
  deleted) or start clean (the account starts empty and the trial data is
  deleted). Signing in to an account that already has data asks nothing and
  never merges: the trial copy is deleted.

## 0.3.92 - the web on a phone is the app, 26 December 2026

**Below the dock switch the web now draws the app's own shell.** The live web
build was the same release as the phone (0.3.91+204) and still drew a different
Home on a phone-width window: a top bar with the Moneyday wordmark and an
Export pill, "Home" as a page title underneath, no period row, and Expense /
Income / Transfer / Budget as a 2x2 card with only Expense filled. The header
also broke his own rule that a header carries the page title and nothing else.
None of that was a version lag - the web carried its own top bar - so the fix is
not to make the web layout resemble the app: it is to stop keeping a second
layout at phone widths. Under 900 points the web renders `Shell`, the same
widget the Android build renders, so the header (page title, and "Balance" under
it on Home), the period row with its two circular arrows, the four action
buttons in one row in their own colours, the where-it-went rows with their
percentages and the floating dock are the app's widgets rather than copies of
them. The desktop layout above that width is unchanged.

**Export did not disappear with the pill.** It lives in Settings -> Reports, the
Excel workbook and the PDF, exactly where the app keeps it; the header pill is
gone at phone widths and stays on the desktop, where the header is still the
web's own.


## 0.3.89 - the assistant speaks the app's language, 26 December 2026

**Every word on the assistant screen is in the app's language.** The empty
screen's example was Arabic inside an English screen, and the model answered in
whatever language the question happened to be in. The app now tells the function
which language it is in, the function answers in that language, and the screen's
own words - the hint and its example, the error lines, "no category", the undo
line - come from the app's localization rather than from anything the server
sends.


## 0.3.88 - the assistant answers, and sits in the header, 26 December 2026

**The assistant answers on the phone.** Every question from the Android build
was refused before it reached the model: the function's origin check treated a
missing `Origin` header as a forbidden one, and a native HTTP client sends none.
A 403 with an empty body could only show up as "the assistant is not answering".
No `Origin` is allowed now, the refusal carries a body, and the same question
answers in both languages.

**It is in the header**, beside the avatar, on every screen: the same round
button, one tap from any page. Settings keeps its named row so the feature can
still be found by reading rather than by recognising an icon.

**It never says it recorded something it did not.** The sentence on a write is
the app's own, printed after the row exists; when the write is refused the
refusal is what he reads, and when the model claims a write with nothing behind
it the server will not send the claim at all.

**The conversation stays where he left it**, on the phone, and one tap clears
it. Nothing about the chat is stored on the server.

**A signup that needs confirming says so.** The account screen no longer answers
"wrong email or password" over an account that was just made: it says the link
is on its way and offers to send it again.

## 0.3.87 - the assistant, 26 December 2026

**Settings has an Assistant, and it answers from his own ledger.** Ask it
anything about his money and it answers with figures the server computed from
his own rows; tell it to record something and it records it, and every entry it
makes is a line under the answer with one tap to undo. The write goes through
the same path the add sheet uses, so the balance rules, the sync and the undo
are the same ones.

**It never guesses a number and never picks a category on its own.** The sums
are computed on the server and handed to the model as facts. An entry is filed
under a category only when his sentence named one of his own; otherwise the line
says "من غير فئة" and he fills it in. A wrong category that looks right is worse
than a visible gap.

**Deleting is refused, out loud.** "Delete the coffee expense" answers that it
cannot delete yet, with no action behind it.


## 0.3.86 - the notice he asked for, 26 December 2026

**The download opens as the quiet line at the top.** He asked for the simple
version: a download now starts as the thin line at the top with the percentage
and never as a bar he has to push down first. Tapping the line opens the detail
with Cancel; leaving it alone leaves him with the app. It still sits above the
dock.

**The sync diagnostics card is gone from Settings.** It named the bug, and the
bug is fixed and proved on his phone: the card, the code that fed it, and the
per-table numbers the sync kept for it are all removed rather than hidden behind
a switch. `flutter analyze` reports no issues after the removal.

## 0.3.85 - the first sync, 25 December 2026 (built, installed, proved on his phone)

**The engine started before the session arrived, and nothing ever started it
again.** That is the whole of the bug he lost a day to. On Android the app builds
its engine during startup; the account session is restored a moment later, so the
engine was built with no client to talk to, and the first sync never fired: the
Home screen said "Synced" over a read that had never run, while every sync field
in Settings sat at a dash. It looked like a broken server and it was an ordering
mistake in the app.

After the session is restored the app now checks whether it has one and, if it
does, enters database mode, builds the engine and connects the account. Proved on
his own phone with his own data: he installed 0.3.85 and the data was there.

**"Synced" is never printed over a read that did not run.** When the app is not
in database mode a refresh returns the reason instead of nothing, so the screen
says what happened instead of claiming a sync it never made.

**The update notice sits above the dock**, not on it.

## 0.3.83 - the update sheet, 25 December 2026 (not built)

Three things he reported after using 0.3.82, fixed in the code and not yet in a
build:

**The sheet gets out of his way while it downloads.** It used to say he could
keep using the app and then cover the whole screen with a wall behind it, which
was not true. While the download runs there is now no scrim and no sheet, only a
bar along the bottom with the percentage and Cancel, so the app underneath is
his again. The line about working while it downloads is gone from the full sheet
because the full sheet is not what he sees then.

**The downloaded file survives the trip to Android's permission screen.**
Sending him to grant install permission and back used to start the 32 MB over
from nothing, because the file was deleted before every download. A file that
matches the published size is now kept, proved and installed instead of fetched
again, and only a wrong-sized leftover is thrown away.

**"Update now" is white in dark mode**, which is what he asked for, and black in
light where the accent is pale.

A position on what the app does and does not defend against is in
docs/security-position.md: the beta threat model is cross-tenant access,
privilege escalation, disabled accounts and data integrity, all four closed. A
user editing the values on their own row is not in that model, because no server
can tell that from a legitimate edit, so the balance rules are data-quality
guards rather than a security boundary.

## Audit B - app security, 25 December 2026 - off engine `516784c`, 0.3.83 (not built)

**The app can no longer read his messages, because nothing in it does.** The message reader was taken out of the app on 22 December, but the part that asked for the right to read every message on the phone was still in the build: the READ_SMS permission, the foreground service it ran in, the battery exemption it asked for, and a live channel in `MainActivity` that could walk the inbox. A money app that can read every message on the phone, with no feature to justify it, is not something to hand to a stranger, so all of it is gone: the channel, the permission ask, the reader file, and the four manifest permissions that existed only for it. What is left in the manifest is six permissions, and the app's own source contains no reference to SMS at all.

**The session token is sealed with the phone's own key.** His rows have been sealed before they touch the disk for a while now, but the token that opens the account's database was still written into the same plain file in the clear, so a phone that gave up that file gave up the account. The token now goes through the same Keystore key as everything else, and a token written by an older build is sealed on first read and the plaintext removed. If the phone cannot open a sealed token it opens signed out, and the token stays on disk untouched: a session this build cannot read is not a session he threw away.

**Sync lines no longer reach a release log.** The sync engine logged what it did, amounts and merchant names included, through a printer that still writes to logcat in a release build. It now exists in a debug build only.

**The web build states its own security policy.** The deploy carries a content policy, HSTS, no framing, nosniff, a referrer policy and a permissions policy, and names the app's own origin as the only one allowed to read it. This is in the repository and takes effect on the next deploy; the site that is up now predates it.

## Admin app 1.3.2+6 - 25 Dec 2026

Delete, on the phone as well as the browser.

- A Delete chip on every row in Users, beside Disable and Make admin, in the accent tint so it does not read like the two switches. Tapping it opens a confirmation that names the account and says it cannot be undone. The row disappears only after the server has removed the account, and the list is re-read from the server rather than the row being dropped on faith. His own row still shows only "You", so the button cannot be pointed at himself.
- The delete is done by admin_delete_user() in the database: it re-checks that the caller is an active admin, refuses the caller's own id, refuses the last admin, deletes the account's rows children-first and then the auth user. The app never holds a service key.
- The disabled-account wall from 1.3.1 is unchanged: launch or resume reads its own profile, drops the session and says the account was disabled.

Artifact: releases/admin/moneyday-admin-1.3.2.apk, 24,486,426 bytes, sha256 69c0c3bc9eaf37d3dfdce335b413cc7a6e3b23822d18624b3948fc11afeaabe5.
Signed with the same certificate as 1.1.0, 1.2.0, 1.3.0 and 1.3.1 (SHA-256 3529C5A603FB76AD73EB9F26608A4BC2A153F642B3FD402F13B9FD1B863D7841), so it installs as an update over any of them.
arm64 only, built with --split-per-abi, which is why the manifest reads versionCode 2006 for this ABI (Flutter multiplies the version code by 1000 and adds an ABI digit). It is still greater than every earlier build, so it updates over them.
Built with --no-tree-shake-icons and with R8 off: on the 1 GB machine this app is developed on, the Dart frontend dies inside Gradle unless the icon tree-shaking pass is skipped, and the release shrinker was the other memory peak. The cost is about 5 MB of APK size.

## Admin app 1.3.1+5 - 25 Dec 2026

The app now looks like Moneyday on the home screen, and it refuses an account the panel has disabled.

- Launcher icon: the same navy sharp-V M the main app uses, as a proper adaptive icon - a foreground layer, the navy background colour and a monochrome layer for themed icons - so it is not a shrunken square on any launcher. The label under it is "Admin".
- A disabled account is refused in the app as well as at the database: the gate reads its own profile on launch and on resume, drops the session and says the account was disabled instead of failing silently.
- The web output no longer registers a service worker. A stale worker serving an old asset map against a new index.html is what showed a blank page after a deploy; an admin panel gains nothing from an offline cache.
- Settings no longer draws the Signups open switch. The column and the model field stay, and a save writes back the value it loaded, so hiding it changed no data. Nothing in the app or the database ever read it.
- Release builds skip Android lint: its release analysis dies with OutOfMemoryError inside the file_picker plugin on this 1 GB machine and failed the build for a reason that has nothing to do with this app.

Artifact: releases/admin/moneyday-admin-1.3.1.apk, 19,581,828 bytes, sha256 1ac0c056fa902400c93f77def670d3434103c8c2ea85bacea1ff7e2c6f10acd0.
Signed with the same certificate as 1.1.0, 1.2.0 and 1.3.0 (SHA-256 3529C5A603FB76AD73EB9F26608A4BC2A153F642B3FD402F13B9FD1B863D7841), so it installs as an update over 1.3.0.
Built arm64 only, as before: the bucket refuses an object over 50 MB and the universal APK is 54.3 MB.
The database side of the disabled account is supabase/migrations/202612250001_disabled_accounts.sql and 202612250002_ban_with_a_real_date.sql, applied to the project on 25 Dec 2026.

## Admin app 1.3.0+4 - 25 Dec 2026

The admin app is rebuilt in Flutter, one codebase for the phone and the browser.

- Five screens on real data: Overview (users, active today, joined today, current release), Users (server search, paging, disable/enable, make/remove admin, audit rows, no delete, no self-lockout), Releases (real rows, publish pipeline with hash verification before it says published), Settings (the app_config row), Activity (admin_actions).
- Sign-in is Google's own picker on the phone and the project's OAuth redirect in a browser, then a server-side is_admin check on every launch. A non-admin sees one plain message and nothing else.
- The console counts and manages accounts and releases. It cannot read anyone's entries or accounts - row-level security refuses both, on purpose.
- Arabic and English, light and dark, IBM Plex and Plex Arabic, Arabic-Indic digits for quantities and Latin for identifiers.

Artifact: releases/admin/moneyday-admin-1.3.0.apk, 19,531,860 bytes, sha256 119ec998f4ecd7aad020d8237ec9195931aef74a457562d2efd8312235adb495.
Signed with the same certificate as 1.1.0 and 1.2.0 (SHA-256 3529C5A603FB76AD73EB9F26608A4BC2A153F642B3FD402F13B9FD1B863D7841), so it installs as an update.
Built arm64 only: the bucket refuses an object over 50 MB and the universal APK is 54.2 MB.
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
