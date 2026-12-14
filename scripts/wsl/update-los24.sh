#!/bin/bash
# Updates the LineageOS 24 sources in ~/los24 and MindTheGapps, then prepares the tree again.
# Usage, inside Ubuntu in WSL:   bash scripts/wsl/update-los24.sh /path/to/vendor-gtactivexl.tar.gz
#
# Steps:
#  1. lists the projects with local changes; only the ones prepare-los24.sh patches are allowed
#     (anything else stops the script, so no unknown work is discarded)
#  2. saves the current revisions (manifest) to ~/t545/out, for going back
#  3. undoes the t545 patches in those projects (git reset --hard + git clean)
#  4. repo sync (same options as setup-los24.sh)
#  5. updates MindTheGapps (vendor/gapps) to the branch head
#  6. runs prepare-los24.sh, which reapplies the patches and refreshes device tree, vendor and Pixel parts
# Afterwards build as usual with build-los24.sh (same signing keys, no data wipe).
set -euo pipefail
export LC_ALL=C
HERE=$(cd "$(dirname "$0")" && pwd -P)
TOP=~/los24
OUT=~/t545/out
GAPPS_BRANCH=cinnamonbun
VTAR=${1:-}
[[ -n $VTAR && -s $VTAR ]] || { echo "Usage: $0 /path/to/vendor-gtactivexl.tar.gz" >&2; exit 2; }
VTAR=$(realpath "$VTAR")
export PATH=~/bin:$PATH
[[ -d $TOP/.repo ]] || { echo "Missing $TOP/.repo: run setup-los24.sh first" >&2; exit 1; }
mkdir -p "$OUT"
cd "$TOP"

# Projects patched by prepare-los24.sh (vendor/lineage: Updater removal).
PATCHED="external/v4l2_codec2 external/drm_hwcomposer external/minigbm hardware/interfaces
packages/modules/Bluetooth frameworks/base system/core frameworks/av packages/modules/Wifi vendor/lineage"

secpatch() {
  grep -ho '20[0-9][0-9]-[0-9][0-9]-[0-9][0-9]' vendor/lineage/release/flag_values/*/RELEASE_PLATFORM_SECURITY_PATCH.textproto 2>/dev/null | sort -u | tr '\n' ' '
}

echo "== 1. Projects with local changes (a few minutes)"
DIRTY=$(repo forall -c 'if [ -n "$(git status --porcelain)" ]; then echo "$REPO_PATH"; fi' 2>/dev/null | sort -u)
echo "${DIRTY:-none}" | sed 's/^/  /'
UNKNOWN=$(comm -23 <(printf '%s\n' $DIRTY | sort -u) <(printf '%s\n' $PATCHED | sort -u) | sed '/^$/d')
if [[ -n $UNKNOWN ]]; then
  echo "STOP: these projects have changes not made by prepare-los24.sh:" >&2
  echo "$UNKNOWN" | sed 's/^/  /' >&2
  echo "Check them (git -C ~/los24/<project> status) and save or discard them by hand, then rerun." >&2
  exit 1
fi

STAMP=$(date +%Y%m%d-%H%M)
echo "== 2. Current revisions -> $OUT/manifest-$STAMP-before.xml"
repo manifest -r -o "$OUT/manifest-$STAMP-before.xml" >/dev/null
GAPPS_OLD=$(git -C vendor/gapps rev-parse --short HEAD 2>/dev/null || echo none)
echo "  security patch before: $(secpatch)"

echo "== 3. Undo the t545 patches"
for p in $DIRTY; do
  git -C "$p" reset -q --hard
  git -C "$p" clean -q -fd
  echo "  reset $p"
done

echo "== 4. repo sync"
JOBS=$(( $(nproc) < 8 ? $(nproc) : 8 ))
until repo sync -c -j"$JOBS" --no-tags --no-clone-bundle --optimized-fetch --force-sync; do
  echo "repo sync interrupted, retrying in 60 s (Ctrl+C to stop; rerunning the script resumes)"; sleep 60
done
repo manifest -r -o "$OUT/manifest-$STAMP-after.xml" >/dev/null

echo "== 5. MindTheGapps ($GAPPS_BRANCH)"
if [[ -d vendor/gapps/.git ]]; then
  git -C vendor/gapps fetch -q --depth 1 origin "$GAPPS_BRANCH"
  git -C vendor/gapps reset -q --hard FETCH_HEAD
fi

echo "== 6. Prepare the tree again"
bash "$HERE/prepare-los24.sh" "$VTAR"

echo
echo "== Summary"
echo "  security patch now: $(secpatch)"
echo "  MindTheGapps: $GAPPS_OLD -> $(git -C vendor/gapps rev-parse --short HEAD)"
python3 - "$OUT/manifest-$STAMP-before.xml" "$OUT/manifest-$STAMP-after.xml" <<'EOF'
import sys, xml.etree.ElementTree as ET
rev = lambda f: {p.get('path') or p.get('name'): p.get('revision') for p in ET.parse(f).getroot().iter('project')}
a, b = rev(sys.argv[1]), rev(sys.argv[2])
changed = sorted(k for k in b if a.get(k) != b[k])
print(f"  updated projects: {len(changed)}")
for k in changed[:40]: print("    " + k)
if len(changed) > 40: print("    ...")
EOF
echo "  manifests: $OUT/manifest-$STAMP-{before,after}.xml"
echo "Next: bash scripts/wsl/build-los24.sh"
