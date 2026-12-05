#!/bin/bash
# make-ap-nopersist.sh — ricava dall'archivio firmware Samsung un AP tar SENZA persist e userdata.
#
# Serve per il flash Magisk (Fase 1 di docs/flash-plan.md): l'AP stock contiene persist.img
# e lo sovrascriverebbe, cancellando le calibrazioni prima che se ne possa fare il backup.
# Lavora solo su file locali; non tocca il tablet.
#
# Uso:  scripts/make-ap-nopersist.sh [firmware.zip]   (default: unico .zip in firmware/)
# Esce: firmware/patched/AP_nopersist.tar

set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ZIP="${1:-$(ls "$ROOT"/firmware/*.zip | head -1)}"
OUT="$ROOT/firmware/patched/AP_nopersist.tar"
mkdir -p "$(dirname "$OUT")"

AP=$(unzip -Z1 "$ZIP" | grep '^AP_')
echo "AP sorgente: $AP"
# bsdtar legge l'archivio da stdin (@-) e lo riscrive escludendo le voci indicate.
unzip -p "$ZIP" "$AP" | bsdtar -cf "$OUT" --format=ustar \
  --exclude 'persist.img*' --exclude 'userdata.img*' @-

echo "Contenuto di $OUT:"
bsdtar -tvf "$OUT" | awk '{print $5, $NF}'
if bsdtar -tf "$OUT" | grep -qE '^(persist|userdata)\.img'; then echo "ERRORE: esclusione fallita"; exit 1; fi
shasum -a 256 "$OUT"
