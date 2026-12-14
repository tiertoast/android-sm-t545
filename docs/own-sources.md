# Source import verification

[V] Phase 1 uses the revision recorded in each area's NOTICE and compares
against the preparation scripts and local changes at `dbe1195`. The
three original license texts are in `LICENSES/`. The GMS patch moved from
the device overlay to `android/patches/frameworks_base/`. For the current
WSL workflow see [Build flow](current-state.md#build-flow-windows-pc-wsl2-ubuntu).

## Device tree

[V] On the Mac, the reference was produced with the device-only block
of the old preparation script in a temporary directory. It used the
pinned tree, removed rootdir/etc/adb_keys and overlaid the old custom
files with rsync excluding /patches. Only sed's in-place and append
syntax was adapted for BSD sed. A separate GNU sed check in t545-build
also matched. The comparison used an independently merged tree.

[V] Both recursive diffs were empty. The exported Git tree has 172 files.
The working copy comparison included the existing ignored bootanimation.zip
on both sides, for 173 files. The archive stays out of Git. The three
original device-local patch files remain for exact tree equality.
The product inherits t545-custom.mk and MindTheGapps. BoardConfig includes
sepolicy-custom, fstab has no nobarrier, and both speakers have the
63/2/6 noise gate settings. No adb_keys file is present. The existing
conditional PRODUCT_ADB_KEYS setting for debug builds is unchanged.

## Android patches

[V] The phase 1 SHA-256 manifest was computed
from the 37 original patch-directory files plus the local GMS identity
patch before its move. Recursive comparison and all 38 checksums matched
the staged Git export. These include the 19 patches selected by the old
script, 12 historical codec diffs, two libcamera diffs, three codec service
files, README and libcamera base information. The historical codec series
is separate from the cumulative patch. The comparison covers file contents
and membership. No LineageOS build or application to a synced PC tree was
performed.

[V] Phase 5 moved the original author lines of board patches 0001–0025 and
the standalone libcamera audit diff to their respective NOTICE files.
Restoring those lines reproduced all 26 original files byte for byte.
The audit diff originally hashed to `28b5af45d97baa21b6c99562d2521f2327850e66ed06c984891cacd377f54a2b`.
The patch directory README originally hashed to `91e5197f9fde1133e27bc00a6ce1b3b7d8cac6a8d17e0502216b373e6ea76578`.
The [current manifest](checksums/android-patches.sha256) tracks the new header
and the updated README.
All patch bodies and copyright and SPDX headers are unchanged.

[V] To check file contents from the repository root on the Mac, run

```bash
(cd android/patches && shasum -a 256 -c ../../docs/checksums/android-patches.sha256)
```

## Build recipes

[V] All 17 original recipe and cross files matched the pinned source.
The 15 shell files passed `bash -n`. They are archived references with
machine-specific paths and cleanup commands. None was executed.
The Mesa 26.2.5 recipe selects Freedreno and Turnip for both ARM targets.
The libcamera base and diffs are under `android/patches/libcamera/`.
No dedicated rmtfs, tqftpserv or hexagonrpcd recipe was present in the
pinned build-recipes directory. See [vendor sources](vendor-sources.md) for the phase 4 recipes and results.

## Kernel and modules

[V] All 25 port patches and t545.config matched the pinned files.
0001–0024 apply to sdm670-v6.19.10 at
`f82d19cf0dc95063d6f7fb557099cd6fa6eadcd0`, followed by 0101–0110.
0025 records a config change already present in t545.config. Applying
it again would duplicate that change. The imported modules contain
0202 exactly once. Reversing it in a temporary Git export reproduced
all 158 original module files. 0201 remains off.

[V] The two builds used the default mode in t545-build, Ubuntu clang
and LLD 18.1.3, ARCH=arm64 and LLVM=-18. An isolated copy of the
prepared kernel tree protected the existing build and #15b output.
Both runs used the same incremental Kbuild workspace, reset the source
to the pinned base, reapplied the series, copied fresh module sources
and wrote to separate empty output directories. The first used the
old build script with output redirected. The second used a temporary
copy with the input root changed to this checkout and the module
patch loop omitted. Neither changed the checked-in build script.

[V] KBUILD_BUILD_TIMESTAMP was `2026-12-13 00:00:00 UTC`, version 17,
user `t545`, host `t545-build`. Debug info embeds absolute compilation
paths, so the hashes below describe this controlled pair of builds.
The DTB here is Kbuild's board target, distinct from the boot payload
tree compiled with initramfs bounds.

[V] Direct byte comparisons and SHA-256 matched for all 20 outputs.
Both generated configs also matched the saved #15b config. The following
list applies to both runs.

```text
3b5e8eb9a68cc0f5a41da9adc36f9b427901382a501454323c764899a5f4322f  Image
d85ba15b032d7351ff13dcbfdb08e7d7ead778f822c4c9268a732abffa57738c  sdm670-samsung-gtactivexl.dtb
57740b325f84903c18a0f58cd4d49b3d9ec1b70a5d030a4b35fd47e46e39eccd  ipa.ko
d5478256f08df816b1d534576bc7279648187498027936bd1015b806500190d3  pn547-t545.ko
fcf744dbfd5cf491db9c00152e4f278a5c11da848c25b09ddfc0907af122337e  q6cvp.ko
9a16ea5f8da73194902a49776a54e75e27ea2e45f5bd4d289e72f1ca7a718b6f  q6cvs.ko
96599eef85ac88d808f7a7a4578c149f08e9fa548dcb320291f0be93249296d7  q6mvm.ko
801fe57488c66dfc3d173e058ffd64fbc145f4f239906dab0b6ef224fcb2817c  q6voice-common.ko
7ed9cd61555ef89bbdbcb015cf3fe62515e33efe47be6fd07fbe5a3bd17f4c65  q6voice-dai.ko
1340a97a630ce9b30f4ef7d71f0f2dc3de14d8db69527841982b460712a3c855  q6voice.ko
734bd607af5d8ee7d548c7e755ad76ab15468ee9ad35d0000c38d781a46c9af9  rmnet.ko
bf516a75ce54d4c107836ee9c5590f8d0bfbb50297bf14df3a7dfe133fb4b110  t545-bootcount.ko
2dd4351b8a17b9ee5d5d7c10c3c988cff740e62305bebfde22e6846c0d513c5e  t545-goodix-fp.ko
2e127ecb298c96d4a65f343ac14ec40e1ae079957571dbce7ee1982f1cb9a1dc  t545-icp.ko
5cc4b403fa465b6737d8a259540306298e4bed003a386beae4291eecc7e84342  t545-qseecom.ko
fddd325ea0d3999c8eaad4f10dd2c38d71bb291fb10e7f9d3c63c27d7bf0080a  v4l2-mem2mem.ko
9934d24643068db165ff392713052b096cf3fa3559f69d71b50d8b87982c7ec5  venus-core.ko
0abe49c6a1b715563b319df6de558a50739666c20b0cdebe192e09c12ee4e7b2  venus-dec.ko
df39097de57a4cab2c416fe918c90479d184d0f2f18bef7bcd8d2f4c22800c84  venus-enc.ko
63f5987d786a440749c4a95a267dc82f6a1e3d03b04e90c5ee5a8b92e5a419ee  videobuf2-dma-contig.ko
```


## Phase 2 · WSL preparation

[V] The Mac check ran `bash scripts/wsl/prepare-los24.sh --dry-run` with
an empty temporary `$HOME/los24`. The directory stayed empty. The plan
selected the same 19 patch paths and destinations, in the same order,
as the previous preparation script. It also listed the same three codec
service files. The dry run checks local file presence, without contacting
remotes or testing patch applicability against a synced LineageOS tree.

[V] In t545-build, a temporary target, sample vendor archive and disabled
network transports exercised local staging through the start of the
MindTheGapps step. Without Pillow the script stopped before replacing the
target. With Ubuntu python3-pil the generated zip passed CRC and storage
checks. All 138 decoded frames and desc.txt matched the existing Mac
animation. PNG encoding differed. The test also verified the Updater
edit and vendor copy. The original boot animation stays outside Git.

[V] The migration check used a temporary frameworks/base fixture with
the old patch applied, then removed, then replaced by the GMS patch.
Only the first case changed files. All 34 tracked .sh files, the boot
init script and the two archived shell recipes passed bash -n on the
Mac and in Ubuntu. The PC job limit uses the smaller of 12, the available
CPU count and one job per 2.5 GiB of WSL memory, with a minimum of one.
No LineageOS build was run.

## Phase 2 · Kernel inputs

[V] The revised `scripts/orb/build-kernel-a17.sh` built the arm64 Image,
board DTB and all 18 expected modules in t545-build. This run used an
isolated copy of the prepared sdm670-mainline tree and a Git export of
only this repository's kernel/config, modules, patches and patches-t545.
No kernel/src directory was present in that export. The board DTB matched
the phase 1 digest and the generated config matched the saved #15b config.
The test did not overwrite the Mac's existing kernel outputs.

[V] From this repository on the Mac the regular command is

```bash
orb -m t545-build bash scripts/orb/build-kernel-a17.sh "$PWD"
```

[V] This resets the dedicated VM kernel workspace to the pinned base
and replaces the build outputs in `kernel/out/a17/`. The board DTB stays
in the VM kernel tree. Module build errors or a count other than 18 now
stop the script before publishing files.

## Phase 3 · Historical regression inputs

[V] The original newc metadata and input selection now live in
`boot/verification/`. The three regression builds use the extracted
historical /init along with the other original files and recompile
reboot2. This keeps the old Android 16 overlay out of the active init
source. The standalone stock DTB fallback is restricted to verification.

[V] Rebuilt release, custom #15b and probe in t545-build. All three SHA-256
values matched the [original comparison](boot-from-source.md#offline-comparison).

## Phase 3 · Android 17 ramdisk

[V] The [complete inventory](initramfs-files.md) compares both manifests.
The active build uses six regular files and eight directories. Both the
wireless database and its detached signature match the historical bytes.
OpenSSL CMS verification succeeded using the kernel tree's regdb certificates
as the only signer candidates. No key files are included in the new ramdisk.

[V] In a VM test tree containing no reference images or ramdisk, an
intentionally nonfunctional static ARM64 test executable exercised the
packaging path. Two runs produced the same 64 MiB image. The checks
covered all 14 paths, initrd bounds, payload round trip and first-stage
file identity. Missing input and BusyBox passed as init both stopped the
build. This test does not verify a LineageOS executable or device boot.
