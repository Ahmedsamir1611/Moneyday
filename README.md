# Moneyday — durable copy

Snapshot of the live Moneyday web app (Cloudflare Pages project `moneyloops`).

- `site/` — the exact directory that is deployed: static app files plus `functions/` (Pages Functions, file-based routing under `functions/api/`).
- `backups/` — files that used to sit inside `site/functions/api/` and were therefore deployed as live routes (`/api/chat.pre_lang`, `/api/chat.pre_tree`). Moved here 2026-12-14; they are no longer part of the deploy.

Snapshot taken 2026-12-14 05:01 EET from `/tmp/ml/site`.

Deploy (no build step; Functions upload inside the same command):
    cd site
    CLOUDFLARE_ACCOUNT_ID=<account> CLOUDFLARE_API_TOKEN=<token> \
      npx --yes wrangler pages deploy . --project-name moneyloops --branch main --commit-dirty=true

Bindings/env set on the Pages project (not in the repo): KV `ACC`, Durable Object `STORE`, Workers AI `AI`, vars `MAIL_FROM`, `MAIL_NAME`, `BREVO_KEY`, `RESEND_KEY`, `APP_URL`.
