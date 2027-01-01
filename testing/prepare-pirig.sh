#!/usr/bin/env bash
# Make a separate, UUID-only Pi 5 test copy before flashing.
set -euo pipefail
image=${1:?Pass a Pi 5 image and the test filesystem UUID}
uuid=${2:?Specify the test filesystem UUID, never the PiFlasher UUID}
[[ -f $image && $image == *-rpi5-aarch64.img ]]
[[ $uuid =~ ^([[:xdigit:]]{4}-[[:xdigit:]]{4}|[[:xdigit:]]{16}|[[:xdigit:]]{8}-([[:xdigit:]]{4}-){3}[[:xdigit:]]{12})$ ]]
offset=$(sfdisk -J "$image" | python3 -c 'import json,sys; t=json.load(sys.stdin)["partitiontable"]; print(t["sectorsize"]*t["partitions"][0]["start"])')
dest="${image%.img}-pirig.img"
test ! -e "$dest"
tmp=$(mktemp -d "$(dirname "$image")/rig.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
cp --reflink=auto "$image" "$tmp/test.img"
echo "MEDIA_UUID=$uuid" > "$tmp/guyflix.txt"
mcopy -o -i "$tmp/test.img@@$offset" "$tmp/guyflix.txt" ::guyflix.txt
mtype -i "$tmp/test.img@@$offset" ::guyflix.txt | cmp - "$tmp/guyflix.txt"
mv "$tmp/test.img" "$dest"
echo "$dest"
