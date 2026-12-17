#!/usr/bin/env bash
# Film the app on a virtual display. This ffmpeg has no x11grab, so frames are
# grabbed from the X root window with ImageMagick and stitched afterwards.
set -u
cd "$(dirname "$0")/../build/web" || exit 1
rm -rf /tmp/mframes && mkdir -p /tmp/mframes
python3 -m http.server 8099 >/tmp/serve.log 2>&1 &
SRV=$!
Xvfb :99 -screen 0 420x900x24 >/tmp/xvfb.log 2>&1 &
XV=$!
sleep 2
DISPLAY=:99 google-chrome --no-sandbox --disable-gpu --disable-dev-shm-usage --no-first-run --no-default-browser-check --disable-sync --disable-features=PrivacySandboxSettings4,Translate --bwsi \
  --remote-debugging-port=9333 --user-data-dir=/tmp/profX2 --window-size=390,844 \
  --window-position=0,0 --hide-scrollbars --app="http://localhost:8099/?demo=1&screen=activity&monthstart=25" \
  >/tmp/chrome.log 2>&1 &
CH=$!
sleep 7
(
  i=0
  while [ $i -lt 90 ]; do
    i=$((i+1))
    DISPLAY=:99 scrot -o -z /tmp/mframes/f$(printf "%05d" $i).png 2>/dev/null
  done
) &
GRAB=$!
cd ../.. || exit 1
ACT='[{"wait":1200},{"click":[105,771]},{"wait":1300},{"click":[225,771]},{"wait":1300},{"click":[345,771]},{"wait":1300},{"click":[45,771]},{"wait":1100},{"click":[105,771]},{"wait":1100},{"longpress":[195,295]},{"wait":1200},{"click":[195,150]},{"wait":700},{"click":[345,771]},{"wait":1200}]'
TAP_ATTACH=1 timeout 35 node tools/walk.mjs "$ACT" 'http://localhost:8099/?demo=1&screen=activity&monthstart=25' >/tmp/walk.log 2>&1
wait $GRAB
kill $CH $XV $SRV 2>/dev/null
N=$(ls /tmp/mframes | wc -l)
echo "frames: $N"
ffmpeg -y -framerate 8 -pattern_type glob -i '/tmp/mframes/f*.png' \
  -c:v libx264 -preset veryfast -crf 23 -pix_fmt yuv420p -vf "scale=390:844" \
  /downloads/motion-walk.mp4 >/tmp/ffmpeg.log 2>&1
ls -la /downloads/motion-walk.mp4 2>/dev/null
