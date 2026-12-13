#!/bin/bash
# backup-partitions.sh: READ-ONLY copy of the tablet's critical partitions to the Mac.
#
# Needs root (Magisk) on the tablet. Reads /dev/block/by-name/<p> with `dd` into
# /data/local/tmp, downloads with `adb pull`, computes SHA-256, then deletes the temporary copies.
# NEVER writes to /dev/block.
#
# Usage:  scripts/backup-partitions.sh [-s ADB_SERIAL]
# Output: firmware/backup-<date>/  (git-ignored: contains IMEI, keys, calibrations!)
#
# Excluded partitions (large or restorable from the stock firmware): system vendor product
# userdata cache hidden.

set -u
ADB=(adb)
if [ "${1:-}" = "-s" ] && [ -n "${2:-}" ]; then ADB=(adb -s "$2"); fi
[ "$("${ADB[@]}" get-state 2>/dev/null)" = "device" ] || { echo "Tablet not connected/authorized."; exit 1; }
"${ADB[@]}" shell 'su -c id' 2>/dev/null | grep -q 'uid=0' || {
  echo "Root not available: open the Magisk app and grant superuser to 'Shell'."; exit 1; }

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/firmware/backup-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$OUT"
TMP=/data/local/tmp/t545-backup
EXCLUDE=' system vendor product userdata cache hidden mmcblk0 mmcblk0rpmb '

"${ADB[@]}" shell "su -c 'mkdir -p $TMP'"
parts=$("${ADB[@]}" exec-out "su -c 'ls /dev/block/by-name/'" | tr -d '\r')
for p in $parts; do
  case "$EXCLUDE" in *" $p "*) continue;; esac
  printf '%-12s ' "$p"
  "${ADB[@]}" shell "su -c 'dd if=/dev/block/by-name/$p of=$TMP/$p.img bs=1M 2>/dev/null'" \
    && "${ADB[@]}" pull "$TMP/$p.img" "$OUT/$p.img" >/dev/null 2>&1 \
    && "${ADB[@]}" shell "su -c 'rm -f $TMP/$p.img'" \
    && echo "ok ($(du -h "$OUT/$p.img" | cut -f1))" || echo "ERROR"
done
"${ADB[@]}" shell "su -c 'rm -rf $TMP'"

# Also copy the logical state of efs (files), useful if the raw image couldn't be restored.
"${ADB[@]}" shell "su -c 'tar -cf $TMP-efs.tar -C / efs'" && "${ADB[@]}" pull "$TMP-efs.tar" "$OUT/efs-files.tar" >/dev/null 2>&1
"${ADB[@]}" shell "su -c 'rm -f $TMP-efs.tar'"

(cd "$OUT" && shasum -a 256 * > SHA256SUMS)
echo
echo "== Backup in $OUT"
echo "   Copy it to a second medium too (NAS / external disk). NEVER publish it."
