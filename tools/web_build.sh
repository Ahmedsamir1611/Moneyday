#!/usr/bin/env bash
# Builds the web app and stamps it, so a reload cannot serve an older build.
#
# The service worker is switched off on purpose: a worker is what pins a build
# on a device after a deploy, and this app is a tool he reloads, not an offline
# page. Cloudflare's headers (web/_headers) then say "ask the server" for every
# file, and version.json carries the number a person can compare with the APK.
set -eu
cd "$(dirname "$0")/.."
tools/version.sh
flutter build web --release --no-wasm-dry-run --pwa-strategy=none
V=$(awk '/^version:/{print $2; exit}' pubspec.yaml)
STAMP=$(date -u +%Y-%m-%dT%H:%M:%SZ)
printf '{"version":"%s","builtAt":"%s"}\n' "$V" "$STAMP" > build/web/version.json
python3 - "$V" <<'PY'
import io, sys
p = 'build/web/index.html'
s = io.open(p, encoding='utf-8').read()
tag = '<meta name="moneyday-version" content="%s">' % sys.argv[1]
if 'moneyday-version' not in s:
    s = s.replace('<head>', '<head>\n  ' + tag, 1)
    io.open(p, 'w', encoding='utf-8').write(s)
PY
if [ -f build/web/flutter_service_worker.js ]; then
  rm -f build/web/flutter_service_worker.js
  echo "web: removed the service worker so a reload always fetches the new build"
fi
echo "web: $V built at $STAMP into build/web"
