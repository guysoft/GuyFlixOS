#!/usr/bin/env bash
# Run the shipped ARM64 services on loopback, without booting or mounting.
set -euo pipefail
image=$(realpath "$1")
source "$(dirname "$0")/../src/config"
tmp=$(mktemp -d)
cleanup() {
    if [[ -n ${proxy:-} ]]; then kill "$proxy" 2>/dev/null || true; fi
    if [[ -n ${client:-} ]]; then kill "$client" 2>/dev/null || true; fi
    wait || true
    if [[ $1 != 0 ]]; then sed '/temporary password/d' "$tmp"/*.log >&2 || true; fi
    rm -rf "$tmp"
}
trap 'cleanup $?' EXIT
cd "$tmp"
offset=$(sfdisk -J "$image" | python3 -c 'import json,sys; t=json.load(sys.stdin)["partitiontable"]; print(t["sectorsize"]*t["partitions"][0]["start"])')
mcopy -i "$image@@$offset" ::custompios.tgz .
tar -xzf custompios.tgz
test "$(cat .cache/hostname)" = guyflix
export HOME="$tmp"
export XDG_CONFIG_HOME="$tmp/.config" XDG_DATA_HOME="$tmp/.local/share" XDG_CACHE_HOME="$tmp/.cache"
sed -i "s|/var/media/downloads|$tmp/data|g; s/Port=8081/Port=18081/" .config/qBittorrent/qBittorrent.conf
qemu-aarch64 .config/qbittorrent-nox --confirm-legal-notice >client.log 2>&1 &
client=$!
cd .config/traefik
sed -i "s|/storage|$tmp|g; s/:8081/:18081/g" routes/*.yml
./certificate >"$tmp/cert.log" 2>&1
qemu-aarch64 ./traefik --entrypoints.web.address=127.0.0.1:18080 \
    --entrypoints.secure.address=127.0.0.1:18443 --entrypoints.secure.http.tls=true \
    --providers.file.directory="$PWD/routes" --global.checknewversion=false >"$tmp/proxy.log" 2>&1 &
proxy=$!
for addr in http:18080 https:18443; do
    url="${addr%:*}://guyflix.local"
    opts=(-ksS --noproxy '*' --connect-to "guyflix.local::127.0.0.1:${addr#*:}" -H "Referer: $url/")
    curl "${opts[@]}" -f --retry 20 --retry-delay 1 --retry-connrefused "$url/" -o /dev/null
    curl "${opts[@]}" -f -c "$tmp/cookies" -d 'username=admin&password=raspberry' "$url/api/v2/auth/login"
    grep -q 'SID' "$tmp/cookies"
    curl "${opts[@]}" -fb "$tmp/cookies" "$url/api/v2/search/plugins" |
        python3 -c 'import json,os,sys
expected = set(os.environ["QBITTORRENT_SEARCH_ENGINES"].split())
enabled = {p["name"] for p in json.load(sys.stdin) if p["enabled"]}
assert enabled == expected, (enabled, expected)'
    curl "${opts[@]}" -fb "$tmp/cookies" "$url/api/v2/app/preferences" |
        python3 -c 'import json,sys; p=json.load(sys.stdin); assert p["save_path"].rstrip("/").endswith("/GuyFlixOS/downloads") and p["temp_path_enabled"]'
    echo "Verified $url"
done
