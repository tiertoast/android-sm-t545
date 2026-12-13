#!/bin/bash
# make-ap-nopersist.sh: derives from the Samsung firmware archive an AP tar WITHOUT persist and userdata.
#
# Used for the Magisk flash (Phase 1 of docs/flash-plan.md): the stock AP contains persist.img
# and would overwrite it, erasing the calibrations before they can be backed up.
# Works on local files only; doesn't touch the tablet.
#
# Usage:  scripts/make-ap-nopersist.sh [firmware.zip]   (default: the only .zip in firmware/)
# Output: firmware/patched/AP_nopersist.tar

set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ZIP="${1:-$(ls "$ROOT"/firmware/*.zip | head -1)}"
OUT="$ROOT/firmware/patched/AP_nopersist.tar"
mkdir -p "$(dirname "$OUT")"

AP=$(unzip -Z1 "$ZIP" | grep '^AP_')
echo "Source AP: $AP"
# bsdtar reads the archive from stdin (@-) and rewrites it excluding the given entries.
unzip -p "$ZIP" "$AP" | bsdtar -cf "$OUT" --format=ustar \
  --exclude 'persist.img*' --exclude 'userdata.img*' @-

echo "Contents of $OUT:"
bsdtar -tvf "$OUT" | awk '{print $5, $NF}'
if bsdtar -tf "$OUT" | grep -qE '^(persist|userdata)\.img'; then echo "ERROR: exclusion failed"; exit 1; fi
shasum -a 256 "$OUT"
