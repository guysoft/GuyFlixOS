GuyFlixOS 0.1.0 release checklist
=================================

* Choose a green two-board Actions run and record the run URL and both
  revisions. Verify each artifact against its own SHA256SUMS before combining
  them. Publish a single SHA256SUMS covering the two compressed files.
* Test the Pi 5 image with the boot UUID override. Record that override,
  the tested image hash and hardware results in the RC status issue.
  Distinguish built, web-tested and hardware-tested for each board.
* Lead with the user-visible changes and inline contributor credits. Include
  the base OS, Kodi, qBittorrent and Traefik versions, per-board links,
  checksums, known issues and a short test request.
* Promote the verified artifacts to RC, then stable v0.1.0 without rebuilding.
  Verify public links and hashes before announcing. If an image changes,
  issue another RC. Use the raw image digest for Imager extract_sha256.
