# Moneyday, the Flutter rebuild

Newest first. One entry per build that reached Ahmed's phone, with the engine
commit it was built from, the version string in the app, and what changed in
plain language.

The branch is `engine`. It is where this rebuild lives: every build below was
cut from a commit on it. The web app in production is a different line and is
not touched by anything here.

Version strings did not always move with a build. Where the string repeated,
the entry says how the build could be told apart on the phone.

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
