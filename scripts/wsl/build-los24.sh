#!/bin/bash
# Builds LineageOS 24 system + vendor for the SM-T545 and creates the AP tar for Odin (boot = kernel swap prepared on the Mac).
# Usage, inside Ubuntu in WSL:   bash build-los24.sh [path to boot.img]
# For now signed with test-keys; our own release keys come later.
set -uo pipefail

TOP=~/los24
BOOT="${1:-}"
OUT=~/t545/out; mkdir -p "$OUT"
LOG="$OUT/build-$(date +%Y%m%d-%H%M).log"
cd "$TOP"

# T545_DEBUG=1: diagnostic build (adb active from boot with only the key in rootdir/etc/adb_keys, logs on /cache)
if [ "${T545_DEBUG:-0}" = 1 ]; then
  export T545_RELEASE=false; SUFFIX=_debug
  K="$TOP/device/samsung/gtactivexl/rootdir/etc/adb_keys"
  [ -s "$K" ] || { echo "missing $K (public adb key of your computer)"; exit 1; }
  echo "DIAGNOSTIC build, allowed adb keys:"; awk '{print "  ", $2}' "$K"
else
  export T545_RELEASE=true; SUFFIX=              # no adb_keys/debug rc, adb off until enabled
fi
# Checks before starting (better to stop now than after hours of compiling)
if [ -n "$BOOT" ]; then
  [ -s "$BOOT" ] || { echo "missing boot.img: $BOOT"; exit 1; }
  [ "$(head -c 8 "$BOOT")" = "ANDROID!" ] || { echo "$BOOT is not an Android boot.img"; exit 1; }
  echo "boot.img: $BOOT ($(sha256sum "$BOOT" | cut -c1-16))"
else
  echo "WARNING: no boot.img, only the images will be produced (no AP tar)"
fi
# Our changes must be hooked into the product (t545-nostro.mk = "our" makefile)
MK="$TOP/device/samsung/gtactivexl/lineage_gtactivexl.mk"
[ -f "$TOP/device/samsung/gtactivexl/t545-nostro.mk" ] || { echo "missing device/samsung/gtactivexl/t545-nostro.mk: extract device-nostro.tar.gz"; exit 1; }
grep -q 't545-nostro.mk' "$MK" || { printf '\n# Our changes\n$(call inherit-product, device/samsung/gtactivexl/t545-nostro.mk)\n' >> "$MK"; echo "added t545-nostro.mk to lineage_gtactivexl.mk"; }
if grep -q 't545-pixel.mk' "$TOP/device/samsung/gtactivexl/t545-nostro.mk"; then
  for r in sounds launcher themepicker clocks; do [ -d "$TOP/vendor/pixel/$r/common" ] || { echo "missing vendor/pixel/$r: run pixel-los24.sh"; exit 1; }; done
  for a in DevicePersonalizationAiAiPrebuiltPixel2025 CalculatorGooglePrebuilt_85006267 PrebuiltDeskClockGoogle_76042511 CalendarGooglePrebuilt; do
    [ -s "$TOP/device/samsung/gtactivexl/prebuilt-pixel/$a.apk" ] || { echo "missing $a.apk: run pixel-los24.sh"; exit 1; }; done
fi
if grep -q '^TARGET_BOOTANIMATION' "$TOP/device/samsung/gtactivexl/t545-pixel.mk" 2>/dev/null; then
  BA="$TOP/device/samsung/gtactivexl/bootanimation/bootanimation.zip"
  [ -s "$BA" ] || { echo "missing $BA: extract device-nostro.tar.gz"; exit 1; }
  python3 -c 'import sys,zipfile; z=zipfile.ZipFile(sys.argv[1]); z.read("desc.txt"); assert all(i.compress_type==0 for i in z.infolist())' "$BA" \
    || { echo "$BA invalid (needs an uncompressed zip with desc.txt)"; exit 1; }
fi
N=$(grep -c 'inherit-product, device/samsung/gtactivexl/t545-nostro.mk' "$MK"); echo "Our changes hooked: $N (must be 1)"
[ "$N" = 1 ] || { echo "t545-nostro.mk hooked $N times in $MK: keep a single inherit-product line"; exit 1; }
# Screen density (size of icons and text). klarnet2009's is 240; T545_DENSITY=nnn to change it.
# The lock icon padding (T545SystemUI overlay, in px) must scale with the density.
DENSITY=${T545_DENSITY:-240}
DMK="$TOP/device/samsung/gtactivexl/device.mk"; LOCK="$TOP/device/samsung/gtactivexl/overlay-rro/T545SystemUIOverlay/res/values/dimens.xml"
sed -i -E "s/ro\.sf\.lcd_density=[0-9]+/ro.sf.lcd_density=$DENSITY/" "$DMK"
sed -i -E "s#<dimen name=\"lock_icon_padding\">[0-9]+px</dimen>#<dimen name=\"lock_icon_padding\">$(( (26 * DENSITY + 120) / 240 ))px</dimen>#" "$LOCK"
echo "Density: $(grep -o 'ro.sf.lcd_density=[0-9]*' "$DMK"), $(grep -o 'lock_icon_padding">[0-9]*px' "$LOCK")"
grep -q "ro.sf.lcd_density=$DENSITY" "$DMK" || { echo "density not applied in $DMK"; exit 1; }
grep -q "lock_icon_padding\">$(( (26 * DENSITY + 120) / 240 ))px" "$LOCK" || { echo "lock icon padding not applied in $LOCK"; exit 1; }
export BUILD_USERNAME=t545 BUILD_HOSTNAME=t545-build
# ccache off: in WSL it gave "ccache: error: Not a directory" on the first host objects.
# To turn it back on: T545_CCACHE=1 bash build-los24.sh ...
if [ "${T545_CCACHE:-0}" = 1 ]; then export USE_CCACHE=1 CCACHE_EXEC=/usr/bin/ccache; else unset USE_CCACHE CCACHE_EXEC; fi
JOBS=$(( $(nproc) < 12 ? $(nproc) : 12 ))     # ~2 GB of RAM per job

echo "Full log: $LOG"
(
  source build/envsetup.sh >/dev/null
  source vendor/lineage/vars/aosp_target_release
  lunch "lineage_gtactivexl-$aosp_target_release-userdebug"
  m installclean
  m -j"$JOBS" systemimage vendorimage
) 2>&1 | tee "$LOG" | grep -E --line-buffered '^\[ *[0-9]+% |FAILED|error:|#### '
RC=${PIPESTATUS[0]}
[ "$RC" -eq 0 ] || { echo "BUILD FAILED (rc=$RC): see the last 60 lines of $LOG"; exit "$RC"; }

P="$TOP/out/target/product/gtactivexl"
ls -l "$P/system.img" "$P/vendor.img"
# file list of the produced vendor: used to compare it with the release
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
echo "DONE"
