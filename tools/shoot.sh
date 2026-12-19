#!/usr/bin/env bash
# Serve build/web and capture review shots at 390x844 @2x.
# usage: tools/shoot.sh name 'query' [name 'query' ...]
set -u
cd "$(dirname "$0")/../build/web" || exit 1
PORT=8099
python3 -m http.server $PORT >/tmp/serve.log 2>&1 &
SRV=$!
trap 'kill $SRV 2>/dev/null' EXIT
sleep 1
while [ $# -gt 0 ]; do
  NAME=$1; Q=$2; shift 2
  PROF=$(mktemp -d)
  google-chrome --headless=new --disable-gpu --no-sandbox --hide-scrollbars \
    --user-data-dir="$PROF" --window-size=364,2200 --force-device-scale-factor=2 \
    --virtual-time-budget=12000 --run-all-compositor-stages-before-draw \
    --screenshot="/downloads/$NAME.png" "http://localhost:$PORT/?$Q" >/tmp/chrome.log 2>&1
  # A capture that lands before the first frame paints is a blank page, and a
  # blank page looks exactly like a broken screen. Shoot again once when the
  # file is implausibly small: the same build and URL can render on one run and
  # come back empty on the next, which is the browser racing the paint, not the
  # app.
  SIZE=$(stat -c%s "/downloads/$NAME.png" 2>/dev/null || echo 0)
  if [ "$SIZE" -lt 60000 ]; then
    # A fresh profile: the blank run leaves something cached that makes the
    # second attempt blank too, and a new one paints.
    PROF2=$(mktemp -d)
    google-chrome --headless=new --disable-gpu --no-sandbox --hide-scrollbars \
      --user-data-dir="$PROF2" --window-size=364,2200 --force-device-scale-factor=2 \
      --virtual-time-budget=20000 --run-all-compositor-stages-before-draw \
      --screenshot="/downloads/$NAME.png" "http://localhost:$PORT/?$Q" >/tmp/chrome.log 2>&1
    rm -rf "$PROF2"
  fi
  echo "$NAME $(stat -c%s /downloads/$NAME.png 2>/dev/null || echo MISSING)"
  rm -rf "$PROF"
done
