#!/bin/bash
# Compila system + vendor di LineageOS 24 per SM-T545 e crea l'AP tar per Odin (boot = kernel swap preparato sul Mac).
# Uso, dentro Ubuntu in WSL:   bash build-los24.sh [percorso boot.img]
# Primo passo: chiavi di test (test-keys) per verificare che tutto compili; le chiavi nostre arrivano dopo.
set -uo pipefail

TOP=~/los24
BOOT="${1:-}"
OUT=~/t545/out; mkdir -p "$OUT"
LOG="$OUT/build-$(date +%Y%m%d-%H%M).log"
cd "$TOP"

export T545_RELEASE=true                       # niente adb_keys/rc di debug dell'autore, adb spento fino all'attivazione
export BUILD_USERNAME=t545 BUILD_HOSTNAME=t545-build
# ccache spento: in WSL dava "ccache: error: Not a directory" sui primi oggetti host; alla prima build non serve.
# Per riattivarlo: T545_CCACHE=1 bash build-los24.sh ...
if [ "${T545_CCACHE:-0}" = 1 ]; then export USE_CCACHE=1 CCACHE_EXEC=/usr/bin/ccache; else unset USE_CCACHE CCACHE_EXEC; fi
JOBS=$(( $(nproc) < 12 ? $(nproc) : 12 ))     # ~2 GB di RAM per job

echo "Log completo: $LOG"
(
  source build/envsetup.sh >/dev/null
  source vendor/lineage/vars/aosp_target_release
  lunch "lineage_gtactivexl-$aosp_target_release-userdebug"
  m installclean
  m -j"$JOBS" systemimage vendorimage
) 2>&1 | tee "$LOG" | grep -E --line-buffered '^\[ *[0-9]+% |FAILED|error:|#### '
RC=${PIPESTATUS[0]}
[ "$RC" -eq 0 ] || { echo "BUILD FALLITA (rc=$RC): mandami le ultime 60 righe di $LOG"; exit "$RC"; }

P="$TOP/out/target/product/gtactivexl"
ls -l "$P/system.img" "$P/vendor.img"
# elenco file della vendor prodotta: serve a confrontarla con la release (passo 2)
find "$P/vendor" -type f | sed "s#^$P/##" | sort > "$OUT/vendor-files.txt"

if [ -n "$BOOT" ]; then
  A="$OUT/ap"; rm -rf "$A"; mkdir -p "$A"; cd "$A"
  cp "$BOOT" boot.img
  for p in system vendor; do
    if [ "$(od -An -tx1 -N4 "$P/$p.img" | tr -d ' ')" = 3aff26ed ]; then cp "$P/$p.img" "$p.img.ext4"
    else "$TOP/out/host/linux-x86/bin/img2simg" "$P/$p.img" "$p.img.ext4"; fi
  done
  tar --format=ustar -cf "$OUT/T545_A17_nostra_AP.tar" boot.img system.img.ext4 vendor.img.ext4
  sha256sum "$OUT/T545_A17_nostra_AP.tar"
fi
echo "FATTO"
