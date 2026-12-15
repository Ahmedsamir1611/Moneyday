# Moneyday — durable copy

Snapshot of the live Moneyday web app (Cloudflare Pages project `moneyloops`).

- `site/` — the exact directory that is deployed, and from 2026-12-14 12:29 EET the only
  working copy of it. Static app files plus `functions/` (Pages Functions, file-based
  routing under `functions/api/`). Deploy from here, nothing else:
  `cd site && CLOUDFLARE_API_TOKEN=... CLOUDFLARE_ACCOUNT_ID=3a2bed76483f8f6b2fc285e2195b2051 npx wrangler pages deploy . --project-name moneyloops --branch main`
- `backups/` — files that used to sit inside `site/functions/api/` and were therefore
  deployed as live routes (`/api/chat.pre_lang`, `/api/chat.pre_tree`). Moved out
  2026-12-14; they are not part of the deploy.

## What this repo is for

The eleven files under `site/functions/` are executed by Cloudflare, never served, so they
cannot be downloaded back from any deployment. The front end can be recovered by fetching
any deployment hostname; the server code and this history cannot. This repo is the only
durable copy of the server code.

## State

- `site/` tracks production deployment `2c1bc5cc` (index.html 631,490 bytes,
  md5 8bf55f9cb5dc3cc95f1dc9ccc9ead8a2), committed 2026-12-14.
- The APKs in `site/` and `site/download/` are build output and are ignored by git.
- The 24 stray files that used to ship in the deploy (pre-edit copies of index.html,
  entry.js and automation.js, a receipt test image and a bad-CSV fixture) were removed
  from production in deployment `86c551ab` and are not in this repo.

## Archive

`tar -czf moneyday-source-<date>.tar.gz -C /tmp/w1 --exclude='*.apk' --exclude='.wrangler' moneyday-site`

## Email verification by code (added 2026-12-15)

`site/functions/api/verify/[action].js` adds two routes. Both need the session token the
app already holds (`Authorization: Bearer <token>` from `/api/auth/login` or `/api/auth/signup`).
Both are POST only and answer JSON.

### POST /api/verify/start

Request: `{"email": "ahmed@example.com"}` — `email` is optional. If present it must be the
address already on the signed-in account; anything else is refused with 403 and no mail is sent.

| status | body |
| --- | --- |
| 200 | `{"ok":true,"sent":true,"verified":false,"email":"...","expiresIn":600,"retryAfter":60}` |
| 401 | `{"error":"unauthorized"}` — no or expired session |
| 403 | `{"ok":false,"verified":false,"error":"that address is not on this account","code":"address_mismatch"}` |
| 409 | `{"ok":false,"verified":false,"error":"...","code":"no_email"}` — account has no address yet |
| 429 | `{"ok":false,"error":"...","code":"throttled","retryAfter":59}` — too soon, or the hourly cap |
| 429 | `{"ok":false,"verified":false,"error":"...","code":"locked","retryAfter":900}` — address locked after wrong codes |
| 502 | `{"ok":false,"error":"the code could not be sent right now, try again","code":"send_failed"}` |

### POST /api/verify/check

Request: `{"email":"...","code":"123456"}` — `code` is required, `email` optional (same rule as start).

| status | body |
| --- | --- |
| 200 | `{"ok":true,"verified":true,"email":"...","at":1797343264568}` — badge is now true |
| 400 | `{"ok":false,"verified":false,"error":"wrong code","code":"wrong_code","attemptsLeft":4}` |
| 400 | `{"ok":false,"verified":false,"error":"enter the 6 digit code","code":"bad_format"}` |
| 410 | `{"ok":false,"verified":false,"error":"...","code":"expired"}` — no code waiting, or it timed out |
| 429 | `{"ok":false,"verified":false,"error":"...","code":"locked","retryAfter":900}` |

`/api/auth/me` already reports `verified` from the same flag (`u.ev`), so the profile badge
reads it from there.

### Rules the file enforces

- The recipient is never taken from the request. It is read from the account record behind
  the session, so the endpoint can only mail the address already on that account.
- Code: six digits from `crypto.getRandomValues`, valid 10 minutes, one use, stored as
  `sha256(code|salt)` under `vc:<sha256(account)>`. It is never logged and never returned.
- Wrong attempts bump a counter and never move the expiry or the code, so guessing cannot
  keep a code alive.
- 5 wrong codes locks the address for 15 minutes and drops the code.
- Sends: 1 per address per minute, 5 per address per hour, 3 per IP per minute, 15 per IP
  per hour. The minute slot is claimed before the send so two taps cannot both go out.
- Sending uses `env.BREVO_KEY` (Worker secret) with the sender in `env.MAIL_FROM`.
