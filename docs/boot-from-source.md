# A17 boot from source

[V] Imported boot sources from the [original port](../README.md#credits) at `f2c65235a45a54496d0a46cb9eff023ccadb9883`.
The original shell scripts under `boot/` are archived as text because they
assume the upstream filesystem and remove directories there. The archived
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

## Radio identity and private overrides

[V] A normal build needs no radio input. The [stage-1 algorithm](hardware.md#radio-addresses)
runs at boot. `groups.py` locates both six-byte fields by node and property,
checks that they are zero and emits `BDADDR_OFF` and `WMAC_OFF`. Builds stop on
missing or malformed slots. Only the verification modes take the two historical
fields from the saved reference DTB. They ignore personal overrides and skip
derivation to reproduce the original stub.

[V] To predict both addresses locally, run the reference script from the
repository root. Replace the synthetic example with the exact bootloader
serial. Keep real inputs and output private, including shell history.

```bash
python3 scripts/t545-addresses.py Example_545
```

[V] For a personal image only, create the ignored regular file
`firmware/per-pc/addresses.txt` before the normal build. Use exactly two
lines in display order. Replace each XX with two hex digits.

```text
bt=XX:XX:XX:XX:XX:XX
wifi=XX:XX:XX:XX:XX:XX
```

[V] Either order is accepted. Blank lines, comments, duplicates, missing
entries, all-zero or all-FF addresses, multicast Wi-Fi addresses and symlinks
are rejected. The builder warns without printing the values. The DTB stores
the Bluetooth bytes in reverse order. Serial patching continues, but radio
derivation is disabled even if a serial is present.

**Never share a personal image, its board DTB or any AP archive containing it.**
Remove the override and rebuild before producing a shareable image. Check
that the build succeeded and that `groups.h` contains `#define DERIVE_RADIO 1`.
Removing the file alone leaves earlier outputs unchanged.

## Build the Android 17 image

[V] The normal build requires a static ARM64 first-stage init from the
same LineageOS build as the system image. The [LineageOS init build rules](https://github.com/LineageOS/android_system_core/blob/lineage-24.0/init/Android.bp)
define the `init_first_stage` module as a static ramdisk executable.
The export helper checks `out/target/product/gtactivexl/ramdisk/init`,
then `obj/EXECUTABLES/init_first_stage_intermediates/init` under that
product. It rejects symlinks, dynamic executables and files missing
the first-stage source marker. These checks do not prove provenance.
Do not substitute the second-stage executable in system/bin.

### 1. Export on the PC

[V] Use the [pinned WSL checkout](current-state.md#build-flow-windows-pc-wsl2-ubuntu)
containing the phase 3 scripts. After the LineageOS build, run in Ubuntu

```bash
cd ~/t545/android-sm-t545 && bash scripts/wsl/export-init-a17.sh /mnt/c/T545-transfer
```

[I] If both paths are missing, build the module explicitly in the
prepared WSL tree, using the same product and release setting as the
system build. For the diagnostic variant change `true` to `false`.
Stop if this fails or the export helper still finds no suitable file.

```bash
(
  set -e
  cd ~/los24
  export T545_RELEASE=true BUILD_USERNAME=t545 BUILD_HOSTNAME=t545-build
  source build/envsetup.sh
  source vendor/lineage/vars/aosp_target_release
  lunch "lineage_gtactivexl-$aosp_target_release-userdebug"
  m -j1 init_first_stage
  bash ~/t545/android-sm-t545/scripts/wsl/export-init-a17.sh /mnt/c/T545-transfer
)
```

### 2. Transfer and build on the Mac

[V] Copy `init_first_stage` and `init_first_stage.sha256` from
`C:\T545-transfer` to the ignored `firmware/per-pc/` folder. Run this
from the repository root. It checks the transfer before starting the VM
build and the boot image checksum afterwards.

```bash
(
  set -e
  (cd firmware/per-pc && shasum -a 256 -c init_first_stage.sha256)
  orb -m t545-build bash scripts/orb/build-boot-a17.sh firmware/per-pc/init_first_stage
  cd kernel/out/boot-a17/own
  shasum -a 256 -c boot.img.sha256
)
```

[V] The builder requires `kernel/out/a17/Image` and the stock
`firmware/extracted/boot.img` from T545XXS4CWJ1. It checks the SHA-256
of the 364392-byte dt0 at offset 15035248. The [ramdisk inventory](initramfs-files.md)
lists every retained and removed path. The image check reads the embedded
archive back, confirms the first-stage input and checks the DTB initrd
bounds. Outputs are boot.img, boot.img.sha256, board.dtb and groups.h in
`kernel/out/boot-a17/own/`. Check the command status before using outputs
as a failed run leaves earlier files in place.

### VM prerequisites and package pins

[V] The prepared VM provides clang-18, llvm-objcopy-18, Python 3.12,
gzip, cpio, curl, readelf, dpkg-deb, the prepared kernel tree
`~/t545/a17/linux` and its dtc. The normal build downloads the following
packages into `~/t545/a17/packages/` on first use and verifies SHA-256
before each extraction. A failed checksum requires replacing the corrupt
cached package. No package is installed system-wide.

| Package | Version | SHA-256 of deb |
| --- | --- | --- |
| [V] Ubuntu Noble busybox-static arm64 | `1:1.36.1-6ubuntu3.1` | `d96535e0402c011e0ee43449799df2f4504d44b842e4f2b3a6cbc845508eaafc` |
| [V] Debian wireless-regdb all | `2026.09.03-1` | `3a7fba8c6aff128ca715235504e026f6e30d873c032ee2f7c924e7fe6b94f624` |

[V] The package's upstream-signed regulatory.db and .p7s are both
byte-identical to the historical files. Noble's 2026.05.30 database
differed. The new BusyBox supplies the shell, switch_root, devmem and
I²C applets. The current init passed its shell syntax check.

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

## Offline radio tests

[V] With the normal kernel, stock boot and VM prerequisites in place, run
from the repository root on the Mac.

```bash
orb -m t545-build python3 scripts/orb/test-stub-identity.py
```

[V] The test builds two disposable images in a private VM directory. Its
static ARM64 init marker is deliberately nonfunctional. It never uses the
owner’s override. Both images passed the embedded DTB check. The default
had zero slots and the fake override had the expected byte order. The
host C adapter compiled the same serial and radio functions and compared
whole DTBs and trace output for five valid and five missing or invalid
tokens per mode. It also checked the Bluetooth reserved-value retry,
absent and short properties, and invalid overrides. The default image and
decompressed payload contained neither historical address in either order.

## Offline comparison

[V] These three mode names select historical verification only.
They intentionally include all 144 old entries, including the old
`km/adb_keys` file. They read the original unpacked directory,
use its init script and recompile reboot2. They never supply inputs
to the normal image. The custom and probe cases need the #15b kernel.
The verifier compares against the saved compressed #15b boot image.
Run from the repository root on the Mac.

```bash
orb -m t545-build bash scripts/orb/build-boot-a17.sh release
orb -m t545-build bash scripts/orb/build-boot-a17.sh custom
orb -m t545-build bash scripts/orb/build-boot-a17.sh probe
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
