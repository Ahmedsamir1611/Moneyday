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
