#!/usr/bin/env bash
# Run from a Linux workstation on the same LAN as the SD-only test image.
set -euo pipefail
pi=${1:-guyflix.local}
ip=$(getent ahostsv4 "$pi" | awk 'NR==1 {print $1}')
[[ -n $ip ]]
local_ip=$(ip -j route get "$ip" | jq -er '.[0].prefsrc')
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'if [[ -n ${seed:-} ]]; then kill "$seed" 2>/dev/null || true; fi; rm -rf "$tmp"' EXIT
video="$tmp/GuyFlix-$(date +%s).mp4"
ffmpeg -loglevel error -f lavfi -i testsrc2=duration=30:size=640x360:rate=24 \
    -c:v libx264 -preset veryfast -crf 26 -movflags faststart "$video"
node "$here/webseed.cjs" "$local_ip" "$ip" "$video" "$tmp/test.torrent" &
seed=$!
for attempt in {1..50}; do
    [[ -f $tmp/test.torrent ]] && break
    kill -0 "$seed"
    sleep 0.1
done
test -s "$tmp/test.torrent"
bash "$here/sd-playback.sh" "$ip" "$tmp/test.torrent" "$video"
if [[ -n ${RIG_CLI:-} ]]; then
    "$RIG_CLI" --remote golem10 screenshot -o "${video##*/}.jpg"
fi
