#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# See boot/NOTICE for original sources.
# From the repository root: orb -m t545-build bash scripts/orb/build-boot-a17.sh <path/to/init_first_stage>
# T545_KSU=1 uses kernel/out/a17-ksu/Image (build-kernel-a17.sh with T545_KSU=1) and writes to boot-a17/own-ksu.
set -euo pipefail
export PYTHONOPTIMIZE=0
repo=$(cd "$(dirname "$0")/../.." && pwd)
boot=$repo/boot
if [[ $# != 1 ]]; then
    echo "Usage: $0 <path/to/init_first_stage> from your WSL build (see docs/boot-from-source.md)" >&2
    exit 2
fi
case "$1" in
    release|custom|probe)
        mode=$1
        source "$boot/verification/inputs.sh"
        ;;
    *)
        mode=own
        [[ -f $1 && -s $1 ]] || {
            echo "Missing init_first_stage: $1. Copy your WSL ramdisk/init as described in docs/boot-from-source.md" >&2
            exit 1
        }
        init=$(realpath -- "$1")
        image=$repo/kernel/out/a17/Image
        [[ ${T545_KSU:-0} == 1 ]] && image=$repo/kernel/out/a17-ksu/Image
        stock=$repo/firmware/extracted/boot.img
        [[ -s $stock ]] || { echo "Missing stock boot.img: $stock" >&2; exit 1; }
        manifest=$boot/a17/newc.list
        root=root
        ;;
esac
out=$repo/kernel/out/boot-a17/$mode
[[ $mode == own && ${T545_KSU:-0} == 1 ]] && out=$repo/kernel/out/boot-a17/own-ksu
linux=$HOME/t545/a17/linux
tc=$HOME/t545/a17/r547379
lib=$tc/runtime/usr/lib/x86_64-linux-gnu
run=("$lib/ld-linux-x86-64.so.2" --library-path "$lib:$tc/lib")
work=$(mktemp -d "$HOME/t545/a17/boot.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
cd "$work"
if [[ $mode == own ]]; then
    bash "$boot/a17/prepare-initramfs.sh" "$init"
fi
cp "$image" Image
cp "$boot"/stage1/{stage1.c,font8x16.h,serial.h,radio.h} .
cc=("${run[@]}" "$tc/bin/clang-20")
ld=("${run[@]}" "$tc/bin/ld.lld")
"${cc[@]}" --target=aarch64-linux-gnu -O2 -static -nostdlib -ffreestanding \
    -fno-stack-protector -fno-pic -c "$boot/kexec/reboot2.c" -o reboot2.o
"${ld[@]}" -static -e _start --build-id=none -o reboot2 reboot2.o
python3 "$boot/a17/initramfs.py" "$manifest" "$root"
gzip -9nc initramfs.cpio >initramfs.cpio.gz

# Keep generated includes local. Never replace the kernel tree's board sources.
cp "$boot"/a17/*.{dts,dtsi} .
end=$((0x84b00000 + $(stat -c%s initramfs.cpio.gz)))
printf '/ { chosen { linux,initrd-start = /bits/ 64 <0x84b00000>; linux,initrd-end = /bits/ 64 <0x%x>; }; };\n' \
    "$end" >t545-initrd.dtsi
sed "s|rdinit=/init|rdinit=/init $(tail -1 "$boot/a17/bootargs.txt")|" sdm670-samsung-gtactivexl.dts >board.dts
if [[ $mode == probe ]]; then
    # Cross a page boundary so ROFF changes as well as in-tree patch offsets.
    printf '/ { chosen { t545,layout-test = /bits/ 32 <' >>board.dts
    printf '0x%x ' {1..1024} >>board.dts
    echo '>; }; };' >>board.dts
fi
clang-18 -E -nostdinc -I "$linux/scripts/dtc/include-prefixes" \
    -I "$linux/arch/arm64/boot/dts/qcom" -undef -D__DTS__ -x assembler-with-cpp board.dts |
    "$linux/scripts/dtc/dtc" -q -b 0 -o board.dtb
if [[ $mode == own ]]; then
    radio=(--own "$repo/firmware/per-pc/addresses.txt")
else
    radio=(--reference "$reference/board.dtb")
fi
python3 "$boot/stage1/groups.py" board.dtb "${radio[@]}" >groups.h
layout=$boot/stage1/layout.py
parts=(Image board.dtb initramfs.cpio.gz)
flags=$(python3 "$layout" "${parts[@]}")
read -ra defs <<<"$flags"
"${cc[@]}" --target=aarch64-none-elf -O1 -ffreestanding -fno-builtin -fno-stack-protector \
    -fno-pic -mgeneral-regs-only -mstrict-align -fno-asynchronous-unwind-tables -fno-unwind-tables \
    -DBUILD_ID=A1718R -DBISECT_ID=0x6b11572eu -DFORCE_A=0x77ffffu -DFORCE_B=0x77ffffu \
    "${defs[@]}" -c stage1.c -o stage1.o
"${ld[@]}" -T "$boot/stage0/stage0.ld" -o stage1.elf stage1.o
llvm-objcopy-18 -O binary stage1.elf stub.bin
python3 "$layout" --assemble stub.bin "${parts[@]}" payload.bin
python3 "$boot/a17/pack.py" "$mode" "$stock"
if [[ $mode == own ]]; then
    python3 "$boot/a17/check-image.py" "$init"
fi
sha256sum boot.img | tee boot.img.sha256
mkdir -p "$out"
cp boot.img boot.img.sha256 groups.h board.dtb "$out/"
echo "$out"
