#!/usr/bin/env bash
# Run against the SD-only test image and a locally seeded single-file torrent.
set -euo pipefail
ip=${1:?Pi IP}
torrent=${2:?Path to test torrent}
file=${3:?Original video file}
dir=/storage/GuyFlixOS/downloads/
name=$(basename "$file")
cookies=$(mktemp)
trap 'rm -f "$cookies"' EXIT
qbt() {
    local endpoint=$1
    shift
    curl -kfsS --noproxy '*' --resolve "guyflix.local:443:$ip" \
        -H 'Referer: https://guyflix.local/' -b "$cookies" -c "$cookies" \
        "https://guyflix.local/api/v2/$endpoint" "$@"
}
kodi() {
    curl -fsS --noproxy '*' -u kodi:raspberry -H 'Content-Type: application/json' \
        "http://$ip:8080/jsonrpc" --data "$(jq -cn --arg method "$1" --argjson params "$2" \
        '{jsonrpc:"2.0",id:1,method:$method,params:$params}')" | jq -e '.result'
}
qbt auth/login -d 'username=admin&password=raspberry'
qbt app/preferences | jq -e --arg dir "$dir" '(.save_path | rtrimstr("/")) == ($dir | rtrimstr("/"))'
kodi Files.GetSources '{"media":"video"}' | jq -e --arg dir "$dir" '.sources[] | select(.file == $dir)'
qbt torrents/add -F "torrents=@$torrent"
for attempt in {1..60}; do
    if qbt torrents/info | jq -e --arg name "$name" '.[] | select(.name == $name and .progress == 1)' >/dev/null; then
        break
    fi
    sleep 1
done
qbt torrents/info | jq -e --arg path "$dir$name" --argjson size "$(stat -c%s "$file")" \
    '.[] | select(.content_path == $path and .progress == 1 and .size == $size) | {content_path,downloaded,progress}'
kodi Files.GetDirectory "$(jq -cn --arg d "$dir" '{directory:$d,media:"video"}')" |
    jq -e --arg path "$dir$name" '.files[] | select(.file == $path)'
kodi Player.Open "$(jq -cn --arg path "$dir$name" '{item:{file:$path}}')"
for attempt in {1..12}; do
    if kodi Player.GetItem '{"playerid":1,"properties":["file"]}' |
       jq -e --arg path "$dir$name" '.item.file == $path' >/dev/null &&
       kodi Player.GetProperties '{"playerid":1,"properties":["speed","percentage"]}' |
       jq -e 'select(.speed == 1 and .percentage > 0)'; then
        exit 0
    fi
    sleep 1
done
exit 1
