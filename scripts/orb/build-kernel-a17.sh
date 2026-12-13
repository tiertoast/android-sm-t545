#!/bin/bash
# Builds the mainline 6.19 kernel of the A17 port (klarnet2009/linux-sm-t545) and the 18 out-of-tree modules
# in the OrbStack VM. Usage (from the Mac):
#   orb -m t545-build bash "<repo>/scripts/orb/build-kernel-a17.sh" "<repo>" [debug-wifi]
set -euo pipefail
REPO="$1"; MODE="${2:-}"
SRC="$REPO/kernel/src/linux-sm-t545"          # clone of klarnet2009/linux-sm-t545 on the Mac
W=~/t545/a17; L=$W/linux; OUT="$REPO/kernel/out/a17"
mkdir -p "$W" "$OUT"
# Kbuild doesn't accept spaces in paths (M=...): copy the modules to a path without spaces
rm -rf "$W/modules"; cp -r "$SRC/kernel/modules" "$W/modules"
# our patches to the out-of-tree modules (kernel/patches-t545/modules, paths relative to kernel/modules)
for p in "$REPO"/kernel/patches-t545/modules/*.patch; do [ -e "$p" ] && patch -s -d "$W/modules" -p1 < "$p" && echo "our patch (modules): $(basename "$p")"; done
[ -d "$L" ] || git clone -q --depth 1 --branch sdm670-v6.19.10 https://gitlab.com/sdm670-mainline/linux.git "$L"
cd "$L"
git cat-file -e f82d19cf0dc95063d6f7fb557099cd6fa6eadcd0 || { echo "unexpected kernel base"; exit 1; }
# Patches applied without committing (like the release: version "-gf82d19cf0dc9-dirty", same vermagic as the vendor modules)
git reset -q --hard f82d19cf0dc95063d6f7fb557099cd6fa6eadcd0; git clean -qfd
for p in "$SRC"/kernel/patches/00{01..24}-*.patch; do git apply "$p"; done
# our patches (kernel/patches-t545 of this repo), after klarnet2009's
for p in "$REPO"/kernel/patches-t545/*.patch; do [ -e "$p" ] && git apply "$p" && echo "our patch: $(basename "$p")"; done
cp "$SRC/kernel/config/t545.config" .config
# our options (docs/a17-kernel-review.md points 7-8): forced power-off after 5 s if the orderly critical-temperature
# shutdown hangs; checked user/kernel copies and memory zeroed on allocation, like Android GKI kernels
scripts/config --set-val THERMAL_EMERGENCY_POWEROFF_DELAY_MS 5000
# HARDENED_USERCOPY + INIT_ON_ALLOC_DEFAULT_ON: kernel #15 with both didn't boot (2026-12-11, ADSP crash at 7.7 s
# then reset); only with T545_HARDENING=1 until it's clear which one and why
[ "${T545_HARDENING:-0}" = 1 ] && scripts/config -e HARDENED_USERCOPY -e INIT_ON_ALLOC_DEFAULT_ON
if [ "$MODE" = debug-wifi ]; then
  # ath10k debugfs only. DON'T remove IKCONFIG: Android 17 (VINTF) blocks system_server without /proc/config.gz
  scripts/config -e ATH10K_DEBUGFS ${EXTRA_CFG:-}
fi
export ARCH=arm64 LLVM=-18
make olddefconfig >/dev/null
make -j"$(nproc)" Image modules qcom/sdm670-samsung-gtactivexl.dtb 2>&1 | { grep -E ' error|Image' || true; } | tail -20
for mod in venus pn547-t545 t545-icp t545-bootcount t545-qseecom t545-goodix-fp ipa-rmnet/ipa ipa-rmnet/rmnet q6voice; do
  make -C "$L" M="$W/modules/$mod" KBUILD_MODPOST_WARN=1 -j"$(nproc)" modules > "$W/mod-${mod//\//_}.log" 2>&1 \
    || echo "ERROR module $mod (see $W/mod-${mod//\//_}.log)"
done
cp arch/arm64/boot/Image "$OUT/Image"; cp .config "$OUT/config"
find "$W/modules" -name '*.ko' -exec cp {} "$OUT/" \;
{ strings "$OUT/Image" | grep -m1 'Linux version' || true; } | tee "$OUT/version.txt"
echo "modules: $(ls "$OUT"/*.ko 2>/dev/null | wc -l)/18"
