#!/usr/bin/env bash
# Serve build/web and run one DevTools-driven interaction.
# usage: tools/tap.sh '<json actions>' 'query'
set -u
cd "$(dirname "$0")/../build/web" || exit 1
PORT=8099
python3 -m http.server $PORT >/tmp/serve.log 2>&1 &
SRV=$!
trap 'kill $SRV 2>/dev/null' EXIT
sleep 1
cd ../.. || exit 1
node tools/walk.mjs "$1" "http://localhost:$PORT/?$2"
