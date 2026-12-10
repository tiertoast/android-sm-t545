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

# T545_DEBUG=1: build di diagnosi (adb attivo dal boot con la sola chiave in rootdir/etc/adb_keys, log su /cache)
if [ "${T545_DEBUG:-0}" = 1 ]; then
  export T545_RELEASE=false; SUFFIX=_debug
  K="$TOP/device/samsung/gtactivexl/rootdir/etc/adb_keys"
  [ -s "$K" ] || { echo "manca $K (chiave pubblica adb del Mac)"; exit 1; }
  echo "Build di DIAGNOSI, chiavi adb ammesse:"; awk '{print "  ", $2}' "$K"
else
  export T545_RELEASE=true; SUFFIX=              # niente adb_keys/rc di debug, adb spento fino all'attivazione
fi
# Controlli prima di partire (meglio fermarsi subito che dopo ore di compilazione)
if [ -n "$BOOT" ]; then
  [ -s "$BOOT" ] || { echo "manca il boot.img: $BOOT"; exit 1; }
  [ "$(head -c 8 "$BOOT")" = "ANDROID!" ] || { echo "$BOOT non è un boot.img Android"; exit 1; }
  echo "boot.img: $BOOT ($(sha256sum "$BOOT" | cut -c1-16))"
else
  echo "ATTENZIONE: nessun boot.img, verranno prodotte solo le immagini (niente AP tar)"
fi
# Le nostre modifiche devono essere agganciate al prodotto
MK="$TOP/device/samsung/gtactivexl/lineage_gtactivexl.mk"
[ -f "$TOP/device/samsung/gtactivexl/t545-nostro.mk" ] || { echo "manca device/samsung/gtactivexl/t545-nostro.mk: estrai device-nostro.tar.gz"; exit 1; }
grep -q 't545-nostro.mk' "$MK" || { printf '\n# Modifiche nostre\n$(call inherit-product, device/samsung/gtactivexl/t545-nostro.mk)\n' >> "$MK"; echo "aggiunto t545-nostro.mk a lineage_gtactivexl.mk"; }
if grep -q 't545-pixel.mk' "$TOP/device/samsung/gtactivexl/t545-nostro.mk"; then
  for r in sounds launcher themepicker clocks; do [ -d "$TOP/vendor/pixel/$r/common" ] || { echo "manca vendor/pixel/$r: lancia pixel-los24.sh"; exit 1; }; done
  for a in DevicePersonalizationAiAiPrebuiltPixel2025 CalculatorGooglePrebuilt_85006267 PrebuiltDeskClockGoogle_76042511 CalendarGooglePrebuilt; do
    [ -s "$TOP/device/samsung/gtactivexl/prebuilt-pixel/$a.apk" ] || { echo "manca $a.apk: lancia pixel-los24.sh"; exit 1; }; done
fi
if grep -q '^TARGET_BOOTANIMATION' "$TOP/device/samsung/gtactivexl/t545-pixel.mk" 2>/dev/null; then
  BA="$TOP/device/samsung/gtactivexl/bootanimation/bootanimation.zip"
  [ -s "$BA" ] || { echo "manca $BA: estrai device-nostro.tar.gz"; exit 1; }
  python3 -c 'import sys,zipfile; z=zipfile.ZipFile(sys.argv[1]); z.read("desc.txt"); assert all(i.compress_type==0 for i in z.infolist())' "$BA" \
    || { echo "$BA non valido (serve zip senza compressione con desc.txt)"; exit 1; }
fi
N=$(grep -c 'inherit-product, device/samsung/gtactivexl/t545-nostro.mk' "$MK"); echo "Modifiche nostre agganciate: $N (deve essere 1)"
[ "$N" = 1 ] || { echo "t545-nostro.mk agganciato $N volte in $MK: lascia una sola riga inherit-product"; exit 1; }
# Densità dello schermo (dimensione di icone e testi). Quella di klarnet2009 è 240; T545_DENSITY=nnn per cambiarla.
# Il padding dell'icona lucchetto (overlay T545SystemUI, in px) va scalato con la densità.
DENSITY=${T545_DENSITY:-240}
DMK="$TOP/device/samsung/gtactivexl/device.mk"; LOCK="$TOP/device/samsung/gtactivexl/overlay-rro/T545SystemUIOverlay/res/values/dimens.xml"
sed -i -E "s/ro\.sf\.lcd_density=[0-9]+/ro.sf.lcd_density=$DENSITY/" "$DMK"
sed -i -E "s#<dimen name=\"lock_icon_padding\">[0-9]+px</dimen>#<dimen name=\"lock_icon_padding\">$(( (26 * DENSITY + 120) / 240 ))px</dimen>#" "$LOCK"
echo "Densità: $(grep -o 'ro.sf.lcd_density=[0-9]*' "$DMK"), $(grep -o 'lock_icon_padding">[0-9]*px' "$LOCK")"
grep -q "ro.sf.lcd_density=$DENSITY" "$DMK" || { echo "densità non applicata in $DMK"; exit 1; }
grep -q "lock_icon_padding\">$(( (26 * DENSITY + 120) / 240 ))px" "$LOCK" || { echo "padding lucchetto non applicato in $LOCK"; exit 1; }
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
  tar --format=ustar -cf "$OUT/T545_A17_nostra${SUFFIX}_AP.tar" boot.img system.img.ext4 vendor.img.ext4
  sha256sum "$OUT/T545_A17_nostra${SUFFIX}_AP.tar"
fi
echo "FATTO"
