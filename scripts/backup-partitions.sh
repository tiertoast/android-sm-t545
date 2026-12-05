#!/bin/bash
# backup-partitions.sh — copia in SOLA LETTURA le partizioni critiche del tablet sul Mac.
#
# Richiede root (Magisk) sul tablet. Legge /dev/block/by-name/<p> con `dd` verso
# /data/local/tmp, scarica con `adb pull`, calcola SHA-256, poi cancella le copie temporanee.
# NON scrive mai su /dev/block.
#
# Uso:   scripts/backup-partitions.sh [-s SERIALE_ADB]
# Output: firmware/backup-<data>/  (git-ignored: contiene IMEI, chiavi, calibrazioni!)
#
# Partizioni escluse (grandi o rigenerabili dal firmware stock): system vendor product
# userdata cache hidden.

set -u
ADB=(adb)
if [ "${1:-}" = "-s" ] && [ -n "${2:-}" ]; then ADB=(adb -s "$2"); fi
[ "$("${ADB[@]}" get-state 2>/dev/null)" = "device" ] || { echo "Tablet non connesso/autorizzato."; exit 1; }
"${ADB[@]}" shell 'su -c id' 2>/dev/null | grep -q 'uid=0' || {
  echo "Root non disponibile: apri l'app Magisk e concedi i permessi superuser a 'Shell'."; exit 1; }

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
    && echo "ok ($(du -h "$OUT/$p.img" | cut -f1))" || echo "ERRORE"
done
"${ADB[@]}" shell "su -c 'rm -rf $TMP'"

# Copia anche lo stato logico di efs (file), utile se l'immagine raw non fosse ripristinabile.
"${ADB[@]}" shell "su -c 'tar -cf $TMP-efs.tar -C / efs'" && "${ADB[@]}" pull "$TMP-efs.tar" "$OUT/efs-files.tar" >/dev/null 2>&1
"${ADB[@]}" shell "su -c 'rm -f $TMP-efs.tar'"

(cd "$OUT" && shasum -a 256 * > SHA256SUMS)
echo
echo "== Backup in $OUT"
echo "   Copialo anche su un secondo supporto (NAS / disco esterno). NON pubblicarlo."
