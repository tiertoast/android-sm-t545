# Task: make this repository self-contained

Brief for an AI agent (Codex, Claude Code). Read `AGENTS.md` first: its operating rules apply in full.
**No flashing, no `adb`, no commands on the tablet.** Commit locally, one commit per topic, do not push.
Builds run in the OrbStack VM `t545-build`; the LineageOS build itself only runs on the owner's Windows PC
(WSL2), so for that part the deliverable is scripts plus offline checks.

## Goal
Every build input comes from this repository, from the stock Samsung firmware, from official upstream projects
(Linux/sdm670-mainline, LineageOS, MindTheGapps, Ubuntu packages, linux-firmware, wireless-regdb), or from our own
builds. Nothing is downloaded from, or copied at build time out of, `klarnet2009/linux-sm-t545` or its releases.

**Attribution stays, and only there.** The imported code is GPL-2.0 / Apache-2.0 (LGPL/BSD for some files):
keep every copyright and SPDX header, keep `LICENSES/`, and keep one `NOTICE` per imported area plus the README
credits. Everywhere else (scripts, how-to docs, comments), remove references to that repository and its releases.

## Current dependencies [V]
| Where | What |
|---|---|
| `scripts/orb/build-kernel-a17.sh` | `kernel/src/linux-sm-t545` (local clone): `kernel/patches/0001–0024`, `kernel/config/t545.config`, `kernel/modules/` (18 modules) |
| `scripts/wsl/prepare-los24.sh` | clones the repository on the PC: `android/a17/device/samsung/gtactivexl` (rsync, then our `device/samsung/gtactivexl` over it, then sed edits), `android/a17/patches/` (applied to LineageOS repos) |
| `scripts/a17_populate_vendor.py` | proprietary files and prebuilts copied from the extracted release vendor partition |
| `boot/`, `scripts/orb/build-boot-a17.sh` | busybox, `init_first_stage` and `km/` from the release initramfs (`firmware/a17-n52r/unpacked/rd`) |
| Prebuilts inside the release vendor | Mesa (freedreno/turnip), libcamera HAL, `rmtfs`, `tqftpserv`, `hexagonrpcd` and any other binary built by the port author (to be listed) |

Pinned upstream commit for all imports: `f2c65235a45a54496d0a46cb9eff023ccadb9883` (local clone in `kernel/src/linux-sm-t545`).

## Phase 1: import the source
- Kernel: port patches into `kernel/patches/` (keep 0001–0025 names), our `patches-t545/` series after them,
  `kernel/config/t545.config`, the 18 modules in `kernel/modules/` with our module patches (0201 off, 0202) applied.
- Android: one merged `device/samsung/gtactivexl/` = upstream tree + our changes + the edits `prepare-los24.sh`
  makes today (sepolicy dir, no `nobarrier`, amplifier noise gate, no `adb_keys`, inherit `t545-custom.mk`).
  LineageOS repo patches in `android/patches/<repo>/`, including ours (`frameworks_base` gms identity) and the
  `v4l2_codec2` service files.
- `build-recipes/` for the binaries of phase 4.
- **Acceptance:** build the kernel before and after: `Image`, board DTB and all 18 `.ko` byte-identical
  (sha256 list in the doc). Simulate the old `prepare-los24.sh` device-tree step on the Mac (upstream tree +
  rsync + sed) and `diff -r` it against the new merged tree: no differences. The set of LineageOS patches and their
  contents is identical (checksum list).

## Phase 2: scripts without the upstream repository
- `build-kernel-a17.sh`: only this repository and sdm670-mainline `sdm670-v6.19.10`.
- PC flow: the PC gets the sources with `git clone` of this (public) repository at a given commit, instead of
  `device-custom.tar.gz` transfers. `prepare-los24.sh` copies/applies from that checkout. Blobs keep coming through
  the transfer folder (never committed). Update `docs/current-state.md` "Build flow" with ready-to-copy commands
  for someone with little Linux experience, including the one-time migration from the current `~/t545` layout.
- **Acceptance:** `bash -n` on every script; a dry-run mode of `prepare-los24.sh` that runs on the Mac against an
  empty fake `~/los24` and prints what it would apply.

## Phase 3: initramfs without release binaries
- busybox from the Ubuntu noble `busybox-static` arm64 package (pinned version + sha256, downloaded in the VM).
- `init_first_stage` from our own LineageOS build output (`out/target/product/gtactivexl/...`): the boot build
  takes it as an argument and stops with a clear message if missing; document how it gets from the PC to the Mac.
- `km/`: on Android 17 (`t545.a17=1`) the `cp /km/...` block of `boot/a17/init` is never reached (it is inside the
  `[ -f /ovl/init/hw/init.rc ]` branch, true only on the Android 16 path) [V by reading]. Confirm, then drop the
  Android 16 code paths and every `km/` file they use, including `adb_keys`. Keep what Android 17 needs
  (`km/regdb`, referenced by `firmware_class.path`), taken from the `wireless-regdb` package if equivalent.
- **Acceptance:** boot image builds; a table of every initramfs file kept/removed with the reason; the image is
  not expected to be identical any more, and is not flashed. Keep the existing exact-reproduction mode working
  against the release for regression (verification only, not a build input).

## Phase 4: vendor files from stock firmware and own builds
- Extract the stock `vendor.img` (`firmware/SM-T545_*.zip` → AP tar → `vendor.img.ext4.lz4` → lz4 → simg2img →
  ext4) in the VM. For every file `a17_populate_vendor.py` copies today, classify: identical to stock / modified
  stock file / built by the port author / other. Write the table to `docs/vendor-sources.md`.
- Identical files come from stock; modified ones are reproduced by a script from stock + a documented change;
  author-built binaries are rebuilt from `build-recipes/` (Mesa 26.2.5, libcamera v0.7.2 + patches, rmtfs,
  tqftpserv, hexagonrpcd) in the VM if feasible, otherwise with a recipe for the PC.
- `a17_populate_vendor.py` takes stock vendor + own builds; the release vendor is no longer an input.
- **Acceptance:** classification covers 100% of the files; for rebuilt binaries, versions/feature strings match
  the release ones and differences are listed. Functional testing on the tablet is left to the owner.

## Phase 5: clean-up
- `git grep -i klarnet` hits only `NOTICE` files, copyright headers and README credits; no URL of that repository
  in any script; `firmware/a17-n52r` used only by verification scripts.
- Docs: operational text (how to build, flash, update) describes this repository only. Analysis docs keep their
  findings; where a source must be named, write "the original port (see README credits)".
- Update `docs/current-state.md` and the README "What's in here" table.

## Out of scope
Flashing or any action on the tablet; running the LineageOS build; changing the kernel's behaviour; committing
firmware, images, binaries or keys.
