# A17 boot from source

[V] Imported klarnet2009/linux-sm-t545 at `f2c65235a45a54496d0a46cb9eff023ccadb9883`.
The original shell scripts under `boot/` are archived as text because they
assume the upstream filesystem and remove directories there. The A17N52R
recipe selects A1718R. The font array is already present in the pinned
source, so no font generator is needed.

[V] The missing includes are embedded in upstream kernel patches. The
prepared VM kernel tree supplies their applied versions, including Venus.
Using the A17 DTS with those includes, the release bootargs and regenerated
initrd bounds produced the exact release DTB. The applied names
`t545-disable.dtsi` and `t545-gcc-protected.dtsi` correspond to the recipe's
disable.k and gcc-static choices.

[V] AArch64 disassembly of stub.bin shows a branch to 0x40, vectors at
0x800, main at 0x1bdc and stack_top at 0xd870. The reconstructed linker
script uses relative origin zero, head first, rodata at 0x4308 and data
at 0x5870 for this build. The code is position independent. The Android
header kernel offset is 0x8000. Instructions at 0x205c and 0x206c load
the low and high halves of BISECT_ID 0x6b11572e. Both BUILD_ID strings
read A1718R. With these values the entire padded stub matches.

[V] The newc manifest records order, modes, inode numbers, ownership,
timestamps and device numbers from the release cpio. All 144 entries
matched the extracted rd/ modes and file bytes. For the archive alone,
remove the added SPDX comment from upstream init. Compile reboot2.c with
Android r547379 build 13290119, identified from the ELF comment. BusyBox,
init_first_stage and the complete km/ file set still come from rd/.
This includes km/adb_keys (709 bytes), copied by init. No key contents
are tracked. [I] Review that trust configuration before any device test.

## Build in OrbStack

[V] From this repository on the Mac, the default uses the current
`kernel/out/a17/Image` (#15b during verification). The other modes use
the unpacked release Image or add a test property to the custom build.

```bash
orb -m t545-build bash scripts/orb/build-boot-a17.sh
orb -m t545-build bash scripts/orb/build-boot-a17.sh release
orb -m t545-build bash scripts/orb/build-boot-a17.sh probe
```

[V] Results stay on the Mac in ignored `kernel/out/boot-a17/{custom,release,probe}/`
as boot.img, boot.img.sha256, board.dtb and groups.h. Each build uses
a fresh VM directory, clang-18 and the prepared kernel tree under
`~/t545/a17/linux` for DTS headers and dtc, llvm-objcopy-18, Python 3.12,
gzip and the private r547379 toolchain. The build reads no reference boot,
stub, board DTB or cpio from the release. It reads rd/ as described above.
Stock dt0 (364392 bytes) at byte 15035248 of firmware/extracted/boot.img
(T545XXS4CWJ1) matched ok_dtb0.dtb. Either input is SHA-256 checked.

[V] The toolchain is already present in t545-build. On a replacement
Ubuntu 24.04 OrbStack VM with x86-64 emulation and the same prepared
kernel build environment, run the following once. This downloads
hash-checked Android clang/lld and extracts Ubuntu runtime packages
under ~/t545/a17/r547379 without installing system packages.

```bash
orb -m t545-build bash scripts/orb/prepare-boot-a17.sh
```

[V] layout.py retains minimum kernel file and cache flush lengths of
0x328c000 and 0x3460000 to reproduce the swap. Larger inputs grow the
layout subject to stage1 destination bounds. groups.py regenerates patch
positions from the final board DTB. The stub and each payload region
are zero-padded. The outer Android v1 header is generated from fields.
The release uses GNU gzip -9 -n and its SHA-1 input ends with four zero
size words after the kernel size. The swap uses zlib gzip with OS byte
255 and three zero size words. These conventions reproduce both headers.

## Offline comparison

[V] After building all three modes, run the regression checks against
the original unpacked files and the saved compressed #15b boot image.

```bash
orb -m t545-build python3 scripts/orb/verify-boot-a17.py
```

[V] Results for the pinned inputs, 2026-12-13. Each image is 67108864 bytes.

| Mode | Comparison | SHA-256 of boot.img |
| --- | --- | --- |
| release | [V] Byte-identical to unpacked/boot_release.img | `c72ec183c5a6555d086c34f8157e80791bc406c5a4a531d50697665dca09129a` |
| custom | [V] Byte-identical to decompressed per-pc/boot-a17-gruppoA-b.img.gz | `3a303578488398ea21aeb017cdfdacddae73d9c4ec15af8ca8d7fff5cc0a1157` |
| probe | [V] Custom with one test property, offline checks only | `894fc838f3bae2492f67da5e25a266b5c1a1edad258ff370d4d7f49e43364aa1` |

[V] Release payload.bin matched all 58130432 bytes. Both baseline
builds matched stub.bin through 0x20000, board.dtb in binary and sorted
DTS form (`dtc -I dtb -O dts -s`), and initramfs.cpio before and after
compression. The only payload change for #15b is its 52935168-byte
kernel in the original 53002240-byte slot with zero fill.

[V] Probe adds 1024 cells in /chosen/t545,layout-test. Removing that
property from the sorted DTS gives the baseline tree. The board DTB
grew from 84864 to 88989 bytes at payload offset 0x32ac000. DSZ grew
from 0x15000 to 0x16000. ROFF moved from 0x32c1000 to 0x32c2000,
confirmed by decoding the ADD instruction at stub offset 0x14a4.
The first status offset moved from 0x8450 to 0x945c. All 50 compiled
offsets point at disabled status values. In all three images the 4909679
compressed bytes occupy [0x84b00000, 0x84faea6f) according to /chosen.
The padded region is 0x4af000 bytes.

[V] No tablet interaction or boot test was performed. The verifier
deliberately targets this compiler, these images and this exact probe.
[I] Further DTB changes require fresh checks of the patch targets and
memory layout. A successful offline comparison cannot establish device
behavior for a modified tree.
