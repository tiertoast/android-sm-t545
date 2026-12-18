#!/bin/bash
# In WSL: bash scripts/wsl/prepare-los24.sh /path/to/vendor-gtactivexl.tar.gz
# On macOS or WSL: bash scripts/wsl/prepare-los24.sh --dry-run [archive]
set -euo pipefail
export LC_ALL=C
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
TOP=$HOME/los24
DEVICE=device/samsung/gtactivexl
DT=$TOP/$DEVICE
P=$ROOT/android/patches
GAPPS_BRANCH=cinnamonbun
DRY=0
if [[ ${1:-} == --dry-run ]]; then DRY=1; shift; fi
if (( $# > 1 )) || [[ ${1:-} == -* ]]; then
  echo "Usage: $0 [--dry-run] [vendor-gtactivexl.tar.gz]" >&2
  exit 2
fi
VTAR=${1:-vendor-gtactivexl.tar.gz}

fail() { echo "ERROR: $*" >&2; exit 1; }
for f in "$ROOT/$DEVICE/lineage_gtactivexl.mk" "$ROOT/scripts/bootanim/gen-bootanimation.py" \
         "$ROOT/scripts/wsl/pixel-los24.sh"; do
  [[ -s $f ]] || fail "Missing checkout file $f"
done
echo "Source: $ROOT"
echo "Target: $TOP"
echo "Sync $DEVICE and generate bootanimation/bootanimation.zip with Python and Pillow"
echo "Remove Updater from vendor/lineage, extract $VTAR into vendor/samsung/gtactivexl"
echo "Prepare MindTheGapps ($GAPPS_BRANCH), PixelOS components and ASI"

prepare_tree() {
  [[ -d $TOP/.repo && -f $TOP/build/envsetup.sh ]] || fail "Finish setup-los24.sh first"
  [[ -s $VTAR ]] || fail "Missing vendor archive: $VTAR"
  python3 -c 'from PIL import Image, ImageDraw' 2>/dev/null ||
    fail "Boot animation requires Pillow. In Ubuntu run sudo apt-get install python3-pil"
  stage=$(mktemp -d)
  trap 'rm -rf "$stage"' EXIT
  mkdir -p "$stage/vendor"
  tar -xzf "$VTAR" -C "$stage/vendor" || fail "Could not unpack $VTAR"
  # Only tracked device files enter staging. Generate the ignored zip before replacing the old tree.
  git -C "$ROOT" archive HEAD "$DEVICE" | tar -xf - -C "$stage"
  mkdir -p "$stage/$DEVICE/bootanimation"
  python3 "$ROOT/scripts/bootanim/gen-bootanimation.py" "$stage/$DEVICE/bootanimation/bootanimation.zip" ||
    fail "Could not generate bootanimation.zip"
  mkdir -p "$TOP/device/samsung"
  rsync -a --delete "$stage/$DEVICE/" "$DT/"
  # LineageOS "Updater" app (org.lineageos.updater): unofficial build, no OTA server, updates go through Odin.
  # Removed from vendor/lineage's package list (line " Updater \" or "PRODUCT_PACKAGES += Updater"); idempotent.
  for f in "$TOP"/vendor/lineage/config/*.mk; do
    grep -qE '^\s*(PRODUCT_PACKAGES \+= )?Updater(\s*\\)?\s*$' "$f" || continue
    sed -E -i -e 's/^(\s*)Updater(\s*\\)\s*$/\1\\/' -e 's/^(\s*)Updater\s*$/\1/' -e 's/^(\s*)PRODUCT_PACKAGES \+= Updater\s*$/\1# PRODUCT_PACKAGES += Updater (removed: t545 build)/' "$f"
    echo "  - Updater removed from ${f#$TOP/}"
  done
  echo "  Updater left in vendor/lineage packages: $(grep -hcE '^\s*(PRODUCT_PACKAGES \+= )?Updater(\s*\\)?\s*$' "$TOP"/vendor/lineage/config/*.mk | awk '{s+=$1} END {print s+0}') (must be 0)"
  echo "== Vendor files (blobs + self-built kernel modules) -> vendor/samsung/gtactivexl"
  mkdir -p "$TOP/vendor/samsung"
  rsync -a --delete "$stage/vendor/" "$TOP/vendor/samsung/gtactivexl/"

  echo "== MindTheGapps ($GAPPS_BRANCH) -> vendor/gapps"
  [ -d "$TOP/vendor/gapps/.git" ] || git clone -q --depth 1 -b "$GAPPS_BRANCH" https://github.com/MindTheGapps/vendor_gapps.git "$TOP/vendor/gapps"
  git -C "$TOP/vendor/gapps" log --oneline -1

  echo "== Pixel style from PixelOS -> vendor/pixel + ASI"
  bash "$ROOT/scripts/wsl/pixel-los24.sh"
}

if (( DRY )); then
  echo "Dry run only. No changes or downloads."
else
  prepare_tree
fi

apply() {
  local repo="$TOP/$1" p="$P/${1//\//_}/$2"
  [[ -s $p ]] || fail "Missing patch $p"
  echo "Apply ${p#"$P"/} -> $1"
  if (( DRY )); then return 0; fi
  if git -C "$repo" apply --check --reverse "$p" 2>/dev/null; then
    echo "  already applied"
  elif git -C "$repo" apply --check "$p" 2>/dev/null; then
    git -C "$repo" apply "$p"
  elif [[ ${3:-} == supplemental ]]; then
    echo "  NOT APPLICABLE: supplemental minigbm patch (check cumulative diff)"
  else
    # Usually an older version of this same patch is still applied (the patch changed in git).
    local files changed
    files=$(git -C "$repo" apply --numstat "$p" 2>/dev/null | cut -f3)
    changed=$(cd "$repo" && [[ -n $files ]] && git diff --name-only -- $files)
    if [[ -n $changed ]]; then
      echo "  These files already have local changes (probably an older version of this patch):"
      printf '    %s\n' $changed
      echo "  If no other patch in this list touches them, restore them and run this script again:"
      echo "    git -C $repo checkout -- $(echo $changed)"
    fi
    fail "NOT APPLICABLE: $p in $repo"
  fi
}
# Explicit order keeps the historical codec series and unrelated files out.
apply external/v4l2_codec2 external_v4l2_codec2-a17n52r.diff
for name in android.hardware.media.c2@1.2-service-v4l2.{rc,xml} service_hidl.cpp; do
  f=$P/external_v4l2_codec2/service/$name
  [[ -s $f ]] || fail "Missing codec service file $f"
  echo "Copy ${f#"$P"/} -> external/v4l2_codec2/service/"
  if (( ! DRY )); then cp "$f" "$TOP/external/v4l2_codec2/service/"; fi
done
apply external/drm_hwcomposer 0001-flattening-deadlock.diff
apply external/drm_hwcomposer 0002-drm-mode-nominal-vrefresh.patch
apply external/drm_hwcomposer 0002-drm_hwcomposer-force-client-hdr.diff
apply external/drm_hwcomposer 0007-drm_hwcomposer-hwc3-sfmainpolicy.diff
# The cumulative minigbm patch includes the two supplemental changes.
apply external/minigbm 0002-external_minigbm-full-t545.diff
apply external/minigbm 0004-minigbm-msm-p010-support.diff supplemental
apply external/minigbm 0002-external_minigbm-linear-nv12-ubwc-guard.diff supplemental
apply hardware/interfaces 0001-audio-hal-t545-q6voice-incall.diff
apply hardware/interfaces 0001-audio-keep-xml-mic-address.diff
apply hardware/interfaces 0002-bluetooth-audio-hfp-deadlock.diff
apply packages/modules/Bluetooth 0001-bt-disconnect-sco-before-shutdown.diff
apply frameworks/base 0001-frameworks_base-wm-respect-nosensor-large-screen.diff
apply frameworks/base 0009-frameworks_base-reverse-rot-map-landscape-to-userlandscape.diff
apply system/core 0001-cgroups_28-no-schedtune.diff
apply frameworks/av 0001-mediaswcodec-seccomp-fcntl.patch
apply packages/modules/Wifi 0001-wifi-no-vendor-hal-notify-mode-managers.patch
apply packages/modules/Wifi 0002-wifi-software-pno-default-on.patch
apply frameworks/base 0001-frameworks_base-gms-pixel-identity.diff
if (( ! DRY )); then echo "Preparation complete"; fi
