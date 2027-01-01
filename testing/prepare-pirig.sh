#!/usr/bin/env bash
# Make a separate Pi 5 test copy. SD-only smoke tests never select a USB disk.
set -euo pipefail
image=${1:?Pass a Pi 5 image and the test filesystem UUID}
uuid=${2:?Specify --sd-only or the test filesystem UUID, never the PiFlasher UUID}
[[ -f $image && $image == *-rpi5-aarch64.img ]]
[[ $uuid == --sd-only || $uuid =~ ^([[:xdigit:]]{4}-[[:xdigit:]]{4}|[[:xdigit:]]{16}|[[:xdigit:]]{8}-([[:xdigit:]]{4}-){3}[[:xdigit:]]{12})$ ]]
offset=$(sfdisk -J "$image" | python3 -c 'import json,sys; t=json.load(sys.stdin)["partitiontable"]; print(t["sectorsize"]*t["partitions"][0]["start"])')
dest="${image%.img}-pirig.img"
if [[ $uuid == --sd-only ]]; then dest="${image%.img}-sd-test.img"; fi
test ! -e "$dest"
tmp=$(mktemp -d "$(dirname "$image")/rig.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
cp --reflink=auto "$image" "$tmp/test.img"
if [[ $uuid == --sd-only ]]; then
    uuid=
    fat="$tmp/test.img@@$offset"
    root="$tmp/storage"
    units="$root/.config/system.d"
    mkdir "$root"
    mcopy -i "$fat" ::custompios.tgz - | tar -xz -C "$root"
    # Keep the udevil override, but don't run the drive selector.
    mv "$units/multi-user.target.wants/removable-media.service" "$tmp/"
    mv "$units/removable-ready.target.wants/qbittorrent.service" "$units/multi-user.target.wants/"
    sed -i '/^PartOf=removable-ready.target$/d; /^ConditionPathIsMountPoint=/d; /^BindPaths=/d' "$units/qbittorrent.service"
    sed -i 's|/var/media/downloads/GuyFlixOS|/storage/GuyFlixOS|g' \
        "$units/qbittorrent.service" "$units/qbittorrent.service.d/categories.conf" \
        "$root/.config/qBittorrent/"{qBittorrent.conf,categories.json} "$root/.kodi/userdata/sources.xml"
    if [[ -n ${RIG_SSH_PUBLIC_KEY:-} ]]; then
        [[ $RIG_SSH_PUBLIC_KEY == *.pub ]]
        grep -Eq '^(ssh-ed25519|ssh-rsa|ecdsa-sha2-[^ ]+) ' "$RIG_SSH_PUBLIC_KEY"
        ssh-keygen -lf "$RIG_SSH_PUBLIC_KEY" >/dev/null
        mkdir -m700 "$root/.ssh"
        mkdir -p "$root/.cache/services"
        install -m600 "$RIG_SSH_PUBLIC_KEY" "$root/.ssh/authorized_keys"
        echo 'SSH_ARGS="-o PasswordAuthentication=no"' > "$root/.cache/services/sshd.conf"
    fi
    tar --owner=0 --group=0 --numeric-owner -czf "$tmp/custompios.tgz" -C "$root" .
    mcopy -o -i "$fat" "$tmp/custompios.tgz" ::custompios.tgz
fi
echo "MEDIA_UUID=$uuid" > "$tmp/guyflix.txt"
mcopy -o -i "$tmp/test.img@@$offset" "$tmp/guyflix.txt" ::guyflix.txt
mtype -i "$tmp/test.img@@$offset" ::guyflix.txt | cmp - "$tmp/guyflix.txt"
mv "$tmp/test.img" "$dest"
echo "$dest"
