# Task: build the A17 boot.img from source

[V] Historical task brief. For current instructions see [Build flow](../current-state.md#build-flow-windows-pc-wsl2-ubuntu).

Brief for an AI agent (Codex, Claude Code). Read `AGENTS.md` first: its operating rules apply in full.
**No flashing, no `adb reboot`, no commands on the tablet.** This task ends with files on the Mac; any test on the
device is decided by the owner afterwards.

## Why
The starting point was a reference boot image with only the kernel swapped
(`scripts/a17_kernel_swap.py`). The stage-1 stub, the board DTB and the initramfs are his binaries. Consequences:
- the build depends on his release;
- the board DTB cannot be changed: the stub patches it at fixed offsets (see `docs/a17-status.md`), which blocks
  the DTB work in `docs/a17-kernel-review.md` section C (cover Hall sensor, PMIC thermal alarm, rpmh-stats).

## Image layout [V]
```
boot.img (Android header v1, pagesize 4096, 64 MiB)
└─ kernel = gzip -9 -n( payload ) + stock dt0.dtb
   payload = stub (padded to 0x20000) | Linux Image (padded 4 KiB) | board DTB (padded) | initramfs.cpio.gz (padded)
```
The stub is compiled with the offsets/sizes of the three parts (`-DKOFF=… -DKSZ=… -DDOFF=…`, from `layout.py`),
and the DTB's `/chosen/linux,initrd-start/end` must match the initramfs size (`RDBASE` 0x84b00000).

## Inputs
| What | Where |
|---|---|
| Upstream sources | the [original port](../../README.md#credits) @ `f2c65235a45a54496d0a46cb9eff023ccadb9883`: `boot/stage1/` (stage1.c, layout.py, groups.py, patch_dtb.py, font8x16.h, build_stage1_a17.sh), `boot/a17/` (init, sdm670-samsung-gtactivexl.dts, build_a1718r.sh), `boot/kexec/reboot2.c` |
| Release boot, already unpacked (git-ignored) | verification directory: `boot_release.img`, `payload.bin`, `stub.bin` (128 KiB), `Image`, `board.dtb`, `initramfs.cpio(.gz)`, `rd/` (extracted), `ok_dtb0.dtb`, `cmdline.txt`, `kernel_release.bin` |
| Kernel source and build | OrbStack VM `t545-build`, `scripts/orb/build-kernel-a17.sh` (mainline 6.19 + patches 0001–0025 + ours 0101–0110) |
| Historical comparison boot | `boot-a17-gruppoA-b.img` (release boot + kernel #15b), copy in `firmware/per-pc/boot-a17-gruppoA-b.img.gz` |

## Files missing upstream [V]
`build_stage1_a17.sh` uses files that are **not** in the public repository; they must be rebuilt:
- `stage0/stage0.ld` (stub linker script), `stage0/gen_font.py`, `stage0/cmdline_ok.txt`, `stage0/ok_dtb0.dtb`
- DTS includes: `t545-memory.dtsi`, `t545-disable.k.dtsi`, `t545-gcc-static.dtsi`, `t545-usb.dtsi`, `t545-emmc.dtsi`,
  `t545-mic.dtsi`, `t545-headset.dtsi`, `t545-misc.dtsi`, `t545-otg.dtsi` (`t545-venus.dtsi`: check, one match in the tree)
- initramfs content: `bbx/usr/bin/busybox`, `km/` (regdb), `init_first_stage` binary

Sources to rebuild them from: `board.dtb` (`dtc -I dtb -O dts`, compare with the DTS + includes),
`stub.bin` (disassemble with `llvm-objdump -D -b binary -m aarch64` to recover load address and section layout),
`rd/` (initramfs files), `cmdline.txt`, `ok_dtb0.dtb` (identical to the stock dt0 of T545XXS4CWJ1: verify).
Binaries (busybox, init_first_stage, regdb, dt0) stay **out of git**: the build script takes them from the
unpacked release or the stock firmware.

## Steps and acceptance criteria
1. **Reproduce the release.** Rebuild stub, DTB and initramfs from source and reassemble the release boot.img with
   the release `Image`.
   - DTB: `dtc -I dtb -O dts -s` of ours and of `board.dtb` identical (differences listed and explained if not).
   - initramfs: same file list, modes and contents as `rd/` (cpio byte order may differ).
   - stub: identical to `stub.bin` except the `BUILD_ID` / `BISECT_ID` constants (show where they differ).
   - payload: identical to `payload.bin` apart from the points above.
2. **Our kernel.** Same build with the kernel #15b `Image`: the result must match `boot-a17-gruppoA-b.img`
   in the same way.
3. **Modifiable DTB.** Show that a harmless DTB change (e.g. one extra property in `/chosen`) gives a
   consistent image: stub rebuilt with the new offsets, initrd range correct. Do not flash it.
4. **Deliverables in this repo:**
   - `boot/` with the upstream sources (GPL-2.0-only headers and the original copyright kept) plus the
     rebuilt files, each with a header saying it was reconstructed from release a17-n52r;
   - `scripts/orb/build-boot-a17.sh`: one command, runs in the VM, no `/build2` paths, output `boot.img` + sha256;
   - `docs/boot-from-source.md`: how it works, what was reconstructed and how, comparison results marked [V]/[I];
   - one commit per topic, messages ending with the Co-Authored-By line given by the owner's instructions.

## Out of scope
Flashing or any action on the tablet; changes to the LineageOS build; rebuilding Mesa/libcamera; committing
firmware, images or binaries.
