#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Reconstructed from release a17-n52r and klarnet2009's A1718R recipes.
# From the repository root: orb -m t545-build bash scripts/orb/build-boot-a17.sh [custom|release|probe]
set -euo pipefail
export PYTHONOPTIMIZE=0
repo=$(cd "$(dirname "$0")/../.." && pwd)
boot=$repo/boot
rd=$repo/firmware/a17-n52r/unpacked
mode=${1:-custom}
case "$mode" in
    custom|probe) image=$repo/kernel/out/a17/Image ;;
    release) image=$rd/Image ;;
    *) echo "usage: $0 [custom|release|probe]" >&2; exit 2 ;;
esac
out=$repo/kernel/out/boot-a17/$mode
linux=$HOME/t545/a17/linux
tc=$HOME/t545/a17/r547379
lib=$tc/runtime/usr/lib/x86_64-linux-gnu
run=("$lib/ld-linux-x86-64.so.2" --library-path "$lib:$tc/lib")
work=$(mktemp -d "$HOME/t545/a17/boot.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
cd "$work"
cp "$image" Image
cp "$boot"/stage1/{stage1.c,font8x16.h} .
cc=("${run[@]}" "$tc/bin/clang-20")
ld=("${run[@]}" "$tc/bin/ld.lld")
"${cc[@]}" --target=aarch64-linux-gnu -O2 -static -nostdlib -ffreestanding \
    -fno-stack-protector -fno-pic -c "$boot/kexec/reboot2.c" -o reboot2.o
"${ld[@]}" -static -e _start --build-id=none -o reboot2 reboot2.o
python3 "$boot/a17/initramfs.py" "$rd/rd"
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
python3 "$boot/stage1/groups.py" board.dtb >groups.h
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
python3 "$boot/a17/pack.py" "$mode" "$repo/firmware"
sha256sum boot.img | tee boot.img.sha256
mkdir -p "$out"
cp boot.img boot.img.sha256 groups.h board.dtb "$out/"
echo "$out"
