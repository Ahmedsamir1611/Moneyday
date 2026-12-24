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

---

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
