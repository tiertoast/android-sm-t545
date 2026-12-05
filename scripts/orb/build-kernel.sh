#!/bin/bash
# build-kernel.sh — compila il kernel 4.9 "pulito" di klarnet2009 dentro la VM OrbStack `t545-build`
# (Ubuntu 24.04 arm64: build NATIVA, niente cross-compilazione) e crea i boot.img.
#
# Dal Mac:   orb -m t545-build bash "<repo>/scripts/orb/build-kernel.sh" "<repo>"
# Output:    <repo>/kernel/out/boot-permissive.img, boot-enforcing.img, Image.gz-dtb, build.log
#
# Differenze rispetto alle istruzioni originali (toolchain AOSP x86_64):
#   - clang-18 di Ubuntu al posto di AOSP clang r547379
#   - binutils native aarch64 (/usr/bin/aarch64-linux-gnu-*) al posto di GCC 4.9 AOSP
#   - dtc 1.7.0 di Ubuntu al posto di tools/dtc (binario x86_64 incluso nel sorgente)
#   - GNU make 4.3 (README consiglia 4.2.x; 4.4 è quella nota per fallire)
set -euo pipefail
REPO="${1:?percorso del repository android-sm-t545}"
SRC=~/t545/kernel
OUT=~/t545/out
DEST="$REPO/kernel/out"
mkdir -p "$DEST"

cd "$SRC"
# dtc nativo al posto del binario x86_64 (modifica locale, non committata nel sorgente)
if [ ! -L tools/dtc ]; then mv tools/dtc tools/dtc.x86_64; ln -s /usr/bin/dtc tools/dtc; fi
# .scmversion vuoto: impedisce a setlocalversion di aggiungere "+" (albero git modificato).
# La versione deve essere ESATTAMENTE 4.9.227-23809241, come lo stock: il vendor carica
# /vendor/lib/modules/qca_cld3_wlan.ko (Wi-Fi), che verifica la vermagic.
: > .scmversion

export CLANG=/usr/bin/clang-18 GCC=/usr/bin/aarch64-linux-gnu- O="$OUT" J="$(nproc)"
export CCACHE_DIR=~/t545/ccache
time sm-t545/build.sh 2>&1 | tee "$DEST/build.log" | grep -E 'error|warning: GNU|done:|Error' || true

IMG="$OUT/arch/arm64/boot/Image.gz-dtb"
[ -f "$IMG" ] || { echo "BUILD FALLITA: vedi $DEST/build.log"; exit 1; }
cp "$IMG" "$DEST/"
{ strings "$OUT/vmlinux" | grep -m1 'Linux version' || true; } | tee "$DEST/version.txt"
grep -q 'Linux version 4.9.227-23809241 ' "$DEST/version.txt" || { echo "VERSIONE ERRATA (vermagic moduli vendor)"; exit 1; }

STOCK="$REPO/firmware/extracted/boot.img"
# mkbootimg ufficiale AOSP (quello del pacchetto Ubuntu non è richiamabile come script python3)
[ -d ~/t545/mkbootimg ] || git clone -q --depth 1 https://android.googlesource.com/platform/system/tools/mkbootimg ~/t545/mkbootimg
MKB=~/t545/mkbootimg/mkbootimg.py
STOCK_BOOT="$STOCK" MKBOOTIMG="$MKB" EXTRA="androidboot.selinux=permissive" \
  python3 sm-t545/mkboot.py "$IMG" "$DEST/boot-permissive.img"
STOCK_BOOT="$STOCK" MKBOOTIMG="$MKB" python3 sm-t545/mkboot.py "$IMG" "$DEST/boot-enforcing.img"
(cd "$DEST" && sha256sum Image.gz-dtb boot-*.img | tee SHA256SUMS)
