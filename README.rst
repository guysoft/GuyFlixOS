GuyFlixOS
=========

GuyFlixOS combines LibreELEC, Kodi and qBittorrent on a Raspberry Pi 4 or 5.
Download from a browser and play completed files on the TV. Both applications
use the same external USB drive.

0.1.0 is in development. Boot, SD download and playback have been tested
on a Raspberry Pi 5. External drive testing is pending.

Getting started
---------------

1. Flash the image for your Pi model to an SD card. Connect Ethernet and HDMI.
2. Connect one writable USB drive (ext4, exFAT, NTFS or FAT32). Existing
   files are kept. For multiple drives, edit ``guyflix.txt`` on the SD boot
   partition before startup and set ``MEDIA_UUID=`` to the filesystem UUID.
3. Boot and let LibreELEC resize storage and reboot. Its boot partition is
   mounted at ``/flash``. The hostname is ``guyflix``.
4. Open ``https://guyflix.local/`` (or ``http://guyflix.local/``).
   Sign in as ``admin`` with password ``raspberry``. Traefik generates a
   self-signed certificate on the device, so browsers warn on first use.
5. In Kodi, open Videos → Files → Downloads. Movies and TV Shows have
   separate folders for category-based automatic torrent management.
   Kodi's web remote is at ``http://guyflix.local:8080/`` with user
   ``kodi`` and password ``raspberry``. Change both passwords after setup.

The qBittorrent Search tab includes EZTV, LimeTorrents, The Pirate Bay,
Solid Torrents, TorLock, TorrentProject and torrents-csv. These are installed
from a verified snapshot of the `qBittorrent search plugins
<https://github.com/qbittorrent/search-plugins/tree/d5350d35efee633656ccfe05f87e2614fa0e0e16>`_
at build time. Change ``QBITTORRENT_SEARCH_ENGINES`` in ``src/config`` to
select engines for a custom image.

With ``MEDIA_UUID=auto``, the first unambiguous USB filesystem is remembered
in ``/storage/.config/media.uuid``. A missing, ambiguous or read-only drive
leaves qBittorrent offline; Kodi still runs. Set a new UUID to switch drives.
Files live under ``GuyFlixOS/`` on that drive, with ``incomplete/`` outside
Kodi's sources. To supply your own TLS certificate replace ``server.key``
and ``server.crt`` under ``/storage/.config/traefik/`` and reboot.

Building
--------

On Linux use bash, git, Python 3 with PyYAML and GitPython, curl, fdisk,
mtools, gzip, tar and xz. The web test also uses OpenSSL and qemu-aarch64.
From this repository, with the LibreELEC branch of CustomPiOS alongside it::

    export CUSTOM_PI_OS_PATH="$(realpath ../CustomPiOS/src)"
    src/build_dist libreelec_rpi5
    bash testing/web.sh src/workspace/*-rpi5-aarch64.img
    bash src/package-image libreelec_rpi5

Use ``libreelec_rpi4`` for Pi 4. Images are in ``src/workspace/`` and
compressed artifacts, hashes and build inputs in ``src/workspace/package/``.
The upstream changes are tracked in `CustomPiOS #287
<https://github.com/guysoft/CustomPiOS/pull/287>`_.

Pi 5 hardware test
------------------

For a smoke test without a media drive, prepare a separate SD-only copy::

    bash testing/prepare-pirig.sh src/workspace/*-rpi5-aarch64.img --sd-only

Flash the resulting ``-sd-test.img``. It disables USB selection and puts
both applications' media under ``/storage/GuyFlixOS/``. Use a small test
file. For key-only SSH access on this test copy, set ``RIG_SSH_PUBLIC_KEY``
to the path of a public ``.pub`` file when preparing the image.

From a Linux machine with ffmpeg, Node.js, jq and curl on the same LAN,
run a complete test with a fresh 30-second clip::

    bash testing/sd-smoke.sh guyflix.local

Set ``RIG_CLI`` to the absolute path to the rig CLI to capture HDMI evidence.
Each run leaves one small test clip and torrent on the Pi.

With a locally seeded single-file video torrent, verify the download and
Kodi playback over the LAN using curl and jq::

    bash testing/sd-playback.sh "$PI_IP" clip.torrent clip.mp4

USB test
~~~~~~~~

Keep the PiFlasher USB device connected. Use ``lsblk -o NAME,MODEL,SERIAL,FSTYPE,UUID,MOUNTPOINTS``
on the flasher to identify the **extra test drive**. Prepare a separate copy::

    bash testing/prepare-pirig.sh src/workspace/*-rpi5-aarch64.img "$TEST_UUID"

Flash only the resulting ``-pirig.img`` on the rig. Check Kodi on HDMI,
both web logins, and playback of a local test torrent. Disconnect the media
drive, confirm downloads stop, then reconnect and check recovery. Verify
that PiFlasher stayed unmounted throughout and still boots afterwards.
