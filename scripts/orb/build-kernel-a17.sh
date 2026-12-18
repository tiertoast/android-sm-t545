#!/bin/bash
# Builds the mainline 6.19 kernel for A17 and the 18 out-of-tree modules
# in the OrbStack VM. Usage (from the Mac):
#   orb -m t545-build bash "<repo>/scripts/orb/build-kernel-a17.sh" "<repo>" [debug-wifi]
# T545_KSU=1 builds KernelSU in (pinned tag below) and writes to kernel/out/a17-ksu instead of kernel/out/a17.
set -euo pipefail
REPO=$(cd "$1" && pwd); MODE="${2:-}"
SRC="$REPO/kernel"
W=~/t545/a17; L=$W/linux; KSU="${T545_KSU:-0}"
OUT="$REPO/kernel/out/a17"; [ "$KSU" = 1 ] && OUT="$REPO/kernel/out/a17-ksu"
KSU_TAG=v3.3.2; KSU_COMMIT=fdd2012b811825045f757d6dc502707558f140f7
mkdir -p "$W" "$OUT"
# Kbuild doesn't accept spaces in paths (M=...): copy the modules to a path without spaces
rm -rf "$W/modules"; cp -r "$SRC/modules" "$W/modules"
# Module 0202 is already in the source. 0201 remains disabled.
[ -d "$L" ] || git clone -q --depth 1 --branch sdm670-v6.19.10 https://gitlab.com/sdm670-mainline/linux.git "$L"
cd "$L"
base=f82d19cf0dc95063d6f7fb557099cd6fa6eadcd0
git cat-file -e "$base^{commit}" || { echo "unexpected kernel base"; exit 1; }
# Keep the dirty suffix for module vermagic. 0025 is already in t545.config.
git reset -q --hard "$base"; git clean -qfd
for p in "$SRC"/patches/00{01..24}-*.patch; do git apply "$p"; done
# Apply local changes after the board support series.
for p in "$REPO"/kernel/patches-t545/*.patch; do [ -e "$p" ] && git apply "$p" && echo "patch: $(basename "$p")"; done
if [ "$KSU" = 1 ]; then
  # Same steps as KernelSU's kernel/setup.sh, with the source outside the kernel tree (full history: its Kbuild
  # derives the version from the commit count). git clean above drops the symlink and the two edits again.
  K=$W/KernelSU
  [ -d "$K/.git" ] || git clone -q https://github.com/tiann/KernelSU "$K"
  git -C "$K" fetch -q --tags origin
  git -C "$K" checkout -q -f "$KSU_TAG"; git -C "$K" clean -qfd
  [ "$(git -C "$K" rev-parse HEAD)" = "$KSU_COMMIT" ] || { echo "KernelSU $KSU_TAG is not $KSU_COMMIT" >&2; exit 1; }
  for p in "$SRC"/patches-ksu/*.patch; do git -C "$K" apply "$p" && echo "ksu patch: $(basename "$p")"; done
  ln -s "$K/kernel" drivers/kernelsu
  echo 'obj-$(CONFIG_KSU) += kernelsu/' >> drivers/Makefile
  sed -i '/^endmenu/i source "drivers/kernelsu/Kconfig"' drivers/Kconfig
  echo "KernelSU $KSU_TAG ($KSU_COMMIT)"
fi
cp "$SRC/config/t545.config" .config
# extra options (docs/a17-kernel-review.md points 7-8): forced power-off after 5 s if the orderly critical-temperature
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
[ "$KSU" = 1 ] && scripts/config -e KSU
make olddefconfig >/dev/null
if [ "$KSU" = 1 ]; then
  grep -q '^CONFIG_KSU=y' .config || { echo "CONFIG_KSU not enabled" >&2; exit 1; }
  make headers >/dev/null   # KernelSU's preinit runner builds against the installed UAPI headers
fi
make -j"$(nproc)" Image modules qcom/sdm670-samsung-gtactivexl.dtb 2>&1 | { grep -E ' error|Image' || true; } | tail -20
for mod in venus pn547-t545 t545-icp t545-bootcount t545-qseecom t545-goodix-fp ipa-rmnet/ipa ipa-rmnet/rmnet q6voice; do
  make -C "$L" M="$W/modules/$mod" KBUILD_MODPOST_WARN=1 -j"$(nproc)" modules > "$W/mod-${mod//\//_}.log" 2>&1 \
    || { echo "ERROR module $mod (see $W/mod-${mod//\//_}.log)" >&2; exit 1; }
done
count=$(find "$W/modules" -name '*.ko' -type f | wc -l)
[ "$count" -eq 18 ] || { echo "Expected 18 modules, built $count" >&2; exit 1; }
cp arch/arm64/boot/Image "$OUT/Image"; cp .config "$OUT/config"
find "$W/modules" -name '*.ko' -exec cp {} "$OUT/" \;
{ strings "$OUT/Image" | grep -m1 'Linux version' || true; } | tee "$OUT/version.txt"
echo "modules: $(ls "$OUT"/*.ko 2>/dev/null | wc -l)/18"
