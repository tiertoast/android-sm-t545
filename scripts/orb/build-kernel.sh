#!/bin/bash
# build-kernel.sh: builds klarnet2009's "clean" 4.9 kernel inside the OrbStack VM `t545-build`
# (Ubuntu 24.04 arm64: NATIVE build, no cross-compiling) and creates the boot.img files.
#
# From the Mac:   orb -m t545-build bash "<repo>/scripts/orb/build-kernel.sh" "<repo>"
# Output:    <repo>/kernel/out/boot-permissive.img, boot-enforcing.img, Image.gz-dtb, build.log
#
# Differences from the original instructions (AOSP x86_64 toolchain):
#   - Ubuntu clang-18 instead of AOSP clang r547379
#   - native aarch64 binutils (/usr/bin/aarch64-linux-gnu-*) instead of AOSP GCC 4.9
#   - Ubuntu dtc 1.7.0 instead of tools/dtc (x86_64 binary shipped in the source)
#   - GNU make 4.3 (the README suggests 4.2.x; 4.4 is the one known to fail)
set -euo pipefail
REPO="${1:?path of the android-sm-t545 repository}"
SRC=~/t545/kernel
OUT=~/t545/out
DEST="$REPO/kernel/out"
mkdir -p "$DEST"

cd "$SRC"
# native dtc instead of the x86_64 binary (local change, not committed to the source)
if [ ! -L tools/dtc ]; then mv tools/dtc tools/dtc.x86_64; ln -s /usr/bin/dtc tools/dtc; fi
# empty .scmversion: stops setlocalversion from adding "+" (modified git tree).
# The version must be EXACTLY 4.9.227-23809241, like stock: the vendor loads
# /vendor/lib/modules/qca_cld3_wlan.ko (Wi-Fi), which checks the vermagic.
: > .scmversion

export CLANG=/usr/bin/clang-18 GCC=/usr/bin/aarch64-linux-gnu- O="$OUT" J="$(nproc)"
export CCACHE_DIR=~/t545/ccache
time sm-t545/build.sh 2>&1 | tee "$DEST/build.log" | grep -E 'error|warning: GNU|done:|Error' || true

IMG="$OUT/arch/arm64/boot/Image.gz-dtb"
[ -f "$IMG" ] || { echo "BUILD FAILED: see $DEST/build.log"; exit 1; }
cp "$IMG" "$DEST/"
{ strings "$OUT/vmlinux" | grep -m1 'Linux version' || true; } | tee "$DEST/version.txt"
grep -q 'Linux version 4.9.227-23809241 ' "$DEST/version.txt" || { echo "WRONG VERSION (vendor module vermagic)"; exit 1; }

STOCK="$REPO/firmware/extracted/boot.img"
# official AOSP mkbootimg (the Ubuntu package's one can't be called as a python3 script)
[ -d ~/t545/mkbootimg ] || git clone -q --depth 1 https://android.googlesource.com/platform/system/tools/mkbootimg ~/t545/mkbootimg
MKB=~/t545/mkbootimg/mkbootimg.py
STOCK_BOOT="$STOCK" MKBOOTIMG="$MKB" EXTRA="androidboot.selinux=permissive" \
  python3 sm-t545/mkboot.py "$IMG" "$DEST/boot-permissive.img"
STOCK_BOOT="$STOCK" MKBOOTIMG="$MKB" python3 sm-t545/mkboot.py "$IMG" "$DEST/boot-enforcing.img"
(cd "$DEST" && sha256sum Image.gz-dtb boot-*.img | tee SHA256SUMS)
