#!/bin/bash
# Builds LineageOS 24 system + vendor for the SM-T545 and creates the AP tar for Odin (boot image prepared on the Mac).
# Usage, inside Ubuntu in WSL:   bash build-los24.sh [path to boot.img]
# Both variants require private signing unless explicitly run with T545_TEST_KEYS=1.
set -uo pipefail

HERE=$(cd "$(dirname "$0")" && pwd -P) || exit 1
TOP=~/los24
BOOT="${1:-}"
OUT=~/t545/out; mkdir -p "$OUT" || exit 1
LOG=$(mktemp "$OUT/build-$(date +%Y%m%d-%H%M)-XXXXXXXX.log") || exit 1
case "${T545_TEST_KEYS:-0}" in
  0)
    mode=private
    bash "$HERE/make-keys-los24.sh" --check || {
      echo "First setup: bash scripts/wsl/make-keys-los24.sh   New APEX names: bash scripts/wsl/make-keys-los24.sh --add-missing" >&2
      exit 1
    }
    keys=$(realpath "${T545_KEYS:-$HOME/t545/keys}") || exit 1 ;;
  1)
    mode=test
    echo "WARNING: PUBLIC TEST KEYS requested. Do not distribute these images." | tee "$LOG" >&2 || exit 1 ;;
  *) echo "T545_TEST_KEYS must be 0 or 1" >&2; exit 1 ;;
esac
[[ -z $BOOT ]] || BOOT=$(realpath "$BOOT") || exit 1
cd "$TOP" || exit 1
if [[ -f vendor/lineage-priv/keys/keys.mk ]]; then
  echo "Conflicting vendor/lineage-priv/keys/keys.mk. Use a clean sync for target-files signing." >&2
  exit 1
fi

# T545_DEBUG=1: diagnostic build (adb active from boot with only the key in rootdir/etc/adb_keys, logs on /cache)
if [ "${T545_DEBUG:-0}" = 1 ]; then
  export T545_RELEASE=false; SUFFIX=_debug
  K="$TOP/device/samsung/gtactivexl/rootdir/etc/adb_keys"
  [ -s "$K" ] || { echo "missing $K (public adb key of your computer)"; exit 1; }
  echo "DIAGNOSTIC build with local adb keys"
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
# The custom makefile (t545-custom.mk) must be hooked into the product
MK="$TOP/device/samsung/gtactivexl/lineage_gtactivexl.mk"
[ -f "$TOP/device/samsung/gtactivexl/t545-custom.mk" ] || { echo "missing device/samsung/gtactivexl/t545-custom.mk: rerun scripts/wsl/prepare-los24.sh"; exit 1; }
if grep -q 't545-pixel.mk' "$TOP/device/samsung/gtactivexl/t545-custom.mk"; then
  for r in sounds launcher themepicker clocks; do [ -d "$TOP/vendor/pixel/$r/common" ] || { echo "missing vendor/pixel/$r: run pixel-los24.sh"; exit 1; }; done
  for a in DevicePersonalizationAiAiPrebuiltPixel2025 DeviceIntelligenceNetworkPrebuiltAstrea CalculatorGooglePrebuilt_85006267 PrebuiltDeskClockGoogle_76042511 CalendarGooglePrebuilt Photos PrebuiltBugle FilesPrebuilt GoogleContacts; do
    [ -s "$TOP/device/samsung/gtactivexl/prebuilt-pixel/$a.apk" ] || { echo "missing $a.apk: run pixel-los24.sh"; exit 1; }; done
fi
if grep -q '^TARGET_BOOTANIMATION' "$TOP/device/samsung/gtactivexl/t545-pixel.mk" 2>/dev/null; then
  BA="$TOP/device/samsung/gtactivexl/bootanimation/bootanimation.zip"
  [ -s "$BA" ] || { echo "missing $BA: rerun scripts/wsl/prepare-los24.sh"; exit 1; }
  python3 -c 'import sys,zipfile; z=zipfile.ZipFile(sys.argv[1]); z.read("desc.txt"); assert all(i.compress_type==0 for i in z.infolist())' "$BA" \
    || { echo "$BA invalid (needs an uncompressed zip with desc.txt)"; exit 1; }
fi
N=$(grep -c 'inherit-product, device/samsung/gtactivexl/t545-custom.mk' "$MK"); echo "t545-custom.mk hooked: $N (must be 1)"
[ "$N" = 1 ] || { echo "t545-custom.mk hooked $N times in $MK: keep a single inherit-product line"; exit 1; }
# Screen density (size of icons and text). Default is 240; T545_DENSITY=nnn to change it.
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
# WSL exposes its own RAM limit. Budget 2.5 GiB per build job.
JOBS=$(awk '/^MemTotal:/ {print int($2 / 2621440)}' /proc/meminfo)
(( JOBS >= 1 )) || JOBS=1
(( JOBS <= 12 )) || JOBS=12
(( JOBS <= $(nproc) )) || JOBS=$(nproc)

echo "Full log: $LOG"
variant=normal
if [[ -n $SUFFIX ]]; then variant=debug; fi
images=$(mktemp -d "$OUT/$mode-$variant.XXXXXXXX") || exit 1
P="$TOP/out/target/product/gtactivexl"
(
  # Android's shell helpers assume unset variables expand to empty strings.
  set +u
  source build/envsetup.sh >/dev/null || exit 1
  source vendor/lineage/vars/aosp_target_release || exit 1
  lunch "lineage_gtactivexl-$aosp_target_release-userdebug" || exit 1
  # T545_SIGN_ONLY=1: re-sign the target-files of the previous private build without compiling again
  if [[ ${T545_SIGN_ONLY:-0} != 1 ]]; then
    m installclean || exit 1
  elif [[ $mode != private ]]; then
    echo "error: T545_SIGN_ONLY=1 needs private keys"; exit 1
  fi
  if [[ $mode == private ]]; then
    if [[ ${T545_SIGN_ONLY:-0} != 1 ]]; then
      m -j"$JOBS" target-files-package otatools || exit 1
    fi
    files=("$P"/obj/PACKAGING/target_files_intermediates/*-target_files*.zip)
    [[ ${#files[@]} == 1 && -s ${files[0]} ]] || {
      echo "error: expected one current target-files zip under $P/obj/PACKAGING"; exit 1
    }
    export PATH="$TOP/out/host/linux-x86/bin:$PATH"
    python3 "$HERE/sign-los24.py" "${files[0]}" "$keys" "$images" || exit 1
  else
    m -j"$JOBS" systemimage vendorimage || exit 1
    cp "$P/system.img" "$P/vendor.img" "$images/" || exit 1
  fi
) 2>&1 | tee -a "$LOG" | grep -E --line-buffered '^\[ *[0-9]+% |FAILED|error:|#### |Traceback|Error|.*presigned packages unchanged'
status=("${PIPESTATUS[@]}")
if (( status[0] || status[1] )); then
  echo "BUILD OR SIGNING FAILED. Check $LOG" >&2
  exit 1
fi
set -e
find "$P/vendor" -type f | sed "s#^$P/##" | sort > "$OUT/vendor-files.txt"
cd "$images"
test -s system.img && test -s vendor.img || { echo "Missing output images" >&2; exit 1; }
echo "$mode" > signing-mode
echo "$variant" > variant
sha256sum signing-mode variant system.img vendor.img > SHA256SUMS
echo "Completed image directory: $images"
if [[ -n $BOOT ]]; then
  bash "$HERE/pack-ap-los24.sh" "$images" "$BOOT"
fi
echo "DONE"
