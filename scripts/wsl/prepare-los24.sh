#!/bin/bash
# Prepares the LineageOS 24 tree (already synced with setup-los24.sh) for the SM-T545 Android 17 build:
# klarnet2009's device tree and patches, vendor files (tar from the Mac), MindTheGapps, our changes. Safe to re-run.
# Usage, inside Ubuntu in WSL:   bash prepare-los24.sh <path>/vendor-gtactivexl.tar.gz
# Naming: "nostro/nostre" (Italian for "ours") marks our own files and folders.
set -euo pipefail

TOP=~/los24
VTAR="${1:?pass the vendor-gtactivexl.tar.gz file}"
PORT=~/t545/linux-sm-t545
PORT_COMMIT=f2c65235a45a54496d0a46cb9eff023ccadb9883   # verified commit (A17N52R, 2026-12-03)
GAPPS_BRANCH=cinnamonbun                              # MindTheGapps Android 17

[ -d "$TOP/.repo" ] && [ -f "$TOP/build/envsetup.sh" ] || { echo "Sources not ready: finish setup-los24.sh first"; exit 1; }

echo "== Port sources (klarnet2009/linux-sm-t545 @ ${PORT_COMMIT:0:12})"
mkdir -p ~/t545
[ -d "$PORT" ] || git clone -q https://github.com/klarnet2009/linux-sm-t545.git "$PORT"
git -C "$PORT" fetch -q origin && git -C "$PORT" checkout -q "$PORT_COMMIT"
A17="$PORT/android/a17"

echo "== Device tree -> device/samsung/gtactivexl"
mkdir -p "$TOP/device/samsung"
rsync -a --delete "$A17/device/samsung/gtactivexl/" "$TOP/device/samsung/gtactivexl/"
# the author's adb key: we don't want it in our build
rm -f "$TOP/device/samsung/gtactivexl/rootdir/etc/adb_keys"
# our changes to the device tree (device/samsung/gtactivexl of this repo), copied over klarnet2009's
NOSTRO="$(cd "$(dirname "$0")" && pwd)/device/samsung/gtactivexl"
[ -d "$NOSTRO" ] && rsync -a --exclude patches-nostre "$NOSTRO/" "$TOP/device/samsung/gtactivexl/" && echo "  + our device tree: $(find "$NOSTRO" -type f | wc -l) files"
grep -q 't545-nostro.mk' "$TOP/device/samsung/gtactivexl/lineage_gtactivexl.mk" || \
  printf '\n# Our changes\n$(call inherit-product, device/samsung/gtactivexl/t545-nostro.mk)\n' \
    >> "$TOP/device/samsung/gtactivexl/lineage_gtactivexl.mk"
# Kernel review 2026-12-11 (docs/a17-kernel-review.md), changes to klarnet2009's files without copying them:
DT="$TOP/device/samsung/gtactivexl"
#  - SELinux for the t545-rtc service (point 38)
grep -q 'sepolicy-nostro' "$DT/BoardConfig.mk" || \
  printf '\n# Our changes\nBOARD_VENDOR_SEPOLICY_DIRS += $(DEVICE_PATH)/sepolicy-nostro\n' >> "$DT/BoardConfig.mk"
#  - /data without fsync_mode=nobarrier (point 24): fsync really flushes the eMMC cache
sed -i 's/,fsync_mode=nobarrier//' "$DT/rootdir/etc/fstab.qcom"
#  - amplifier hardware noise gate like stock: select 0x3F, delay 2, threshold 6 (point 36)
grep -q 'HW Noise Gate' "$DT/rootdir/bin/t545-setup.sh" || \
  sed -i '/\$M "SpkR Analog PCM Volume" 14/a\  for a in SpkL SpkR; do $M "$a HW Noise Gate Enable" 63; $M "$a HW Noise Gate Delay" 2; $M "$a HW Noise Gate Threshold" 6; done' \
    "$DT/rootdir/bin/t545-setup.sh"
echo "  kernel review: sepolicy-nostro $(grep -c sepolicy-nostro "$DT/BoardConfig.mk"), nobarrier $(grep -c nobarrier "$DT/rootdir/etc/fstab.qcom") (must be 0), noise gate $(grep -c 'HW Noise Gate' "$DT/rootdir/bin/t545-setup.sh")"
grep -q 'vendor/gapps' "$TOP/device/samsung/gtactivexl/lineage_gtactivexl.mk" || \
  printf '\n# MindTheGapps (Android 17)\n$(call inherit-product, vendor/gapps/arm64/arm64-vendor.mk)\n' \
    >> "$TOP/device/samsung/gtactivexl/lineage_gtactivexl.mk"

# LineageOS "Updater" app (org.lineageos.updater): unofficial build, no OTA server, we update with Odin.
# Removed from vendor/lineage's package list (line " Updater \" or "PRODUCT_PACKAGES += Updater"); idempotent.
for f in "$TOP"/vendor/lineage/config/*.mk; do
  grep -qE '^\s*(PRODUCT_PACKAGES \+= )?Updater(\s*\\)?\s*$' "$f" || continue
  sed -E -i -e 's/^(\s*)Updater(\s*\\)\s*$/\1\\/' -e 's/^(\s*)Updater\s*$/\1/' -e 's/^(\s*)PRODUCT_PACKAGES \+= Updater\s*$/\1# PRODUCT_PACKAGES += Updater (removed: t545 build)/' "$f"
  echo "  - Updater removed from ${f#$TOP/}"
done
echo "  Updater left in vendor/lineage packages: $(grep -hcE '^\s*(PRODUCT_PACKAGES \+= )?Updater(\s*\\)?\s*$' "$TOP"/vendor/lineage/config/*.mk | awk '{s+=$1} END {print s+0}') (must be 0)"
echo "== Vendor files (blobs + our kernel modules) -> vendor/samsung/gtactivexl"
rm -rf "$TOP/vendor/samsung/gtactivexl"; mkdir -p "$TOP/vendor/samsung/gtactivexl"
tar -xzf "$VTAR" -C "$TOP/vendor/samsung/gtactivexl"
find "$TOP/vendor/samsung/gtactivexl" -type f | wc -l

echo "== MindTheGapps ($GAPPS_BRANCH) -> vendor/gapps"
[ -d "$TOP/vendor/gapps/.git" ] || git clone -q --depth 1 -b "$GAPPS_BRANCH" https://github.com/MindTheGapps/vendor_gapps.git "$TOP/vendor/gapps"
git -C "$TOP/vendor/gapps" log --oneline -1

echo "== Pixel style from PixelOS -> vendor/pixel + ASI"
bash "$(cd "$(dirname "$0")" && pwd)/pixel-los24.sh"

echo "== Patches to the LineageOS repositories"
apply() {  # apply <relative repo> <patch file>  -> applies only if clean, otherwise reports it
  local repo="$TOP/$1" p="$2"
  if git -C "$repo" apply --check --reverse "$p" 2>/dev/null; then echo "  already applied: $1 $(basename "$p")"; return; fi
  if git -C "$repo" apply --check "$p" 2>/dev/null; then git -C "$repo" apply "$p"; echo "  OK: $1 $(basename "$p")"
  else echo "  NOT APPLICABLE: $1 $(basename "$p")"; fi
}
P="$A17/patches"
apply external/v4l2_codec2   "$P/external_v4l2_codec2/external_v4l2_codec2-a17n52r.diff"
cp "$P"/external_v4l2_codec2/service/* "$TOP/external/v4l2_codec2/service/"
for f in "$P"/external_drm_hwcomposer/*; do apply external/drm_hwcomposer "$f"; done
# minigbm: the "full" diff is cumulative; the others apply only if not already included
for f in 0002-external_minigbm-full-t545.diff 0004-minigbm-msm-p010-support.diff 0002-external_minigbm-linear-nv12-ubwc-guard.diff; do
  apply external/minigbm "$P/external_minigbm/$f"; done
for f in "$P"/hardware_interfaces/*;        do apply hardware/interfaces         "$f"; done
for f in "$P"/packages_modules_Bluetooth/*; do apply packages/modules/Bluetooth  "$f"; done
for f in "$P"/frameworks_base/*;            do apply frameworks/base             "$f"; done
for f in "$P"/system_core/*;                do apply system/core                 "$f"; done
for f in "$P"/frameworks_av/*;              do apply frameworks/av               "$f"; done
for f in "$P"/packages_modules_Wifi/*;      do apply packages/modules/Wifi       "$f"; done
# our patches (device/samsung/gtactivexl/patches-nostre of this repo)
#  - frameworks/base: Pixel identity for Play services, like PixelOS (weather in At a Glance)
for f in "$NOSTRO"/patches-nostre/frameworks_base/*; do apply frameworks/base "$f"; done

echo "== DONE. Check above that there are no 'NOT APPLICABLE' lines, then: bash build-los24.sh"
