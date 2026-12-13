# Feasibility and strategy

## Verdict (2026-12-04)
**Feasible, with high probability.** Not a guess: in the last 50 days another developer published both a 4.9
kernel adapted for Android 16 GSIs and an **Android 17 / LineageOS 24 port on mainline Linux 6.19** for this exact
model, with GPL/Apache sources (see `research.md`).
The project changes nature: from "porting from scratch" to **reproducing, verifying and improving** existing work
that nobody has reviewed yet.

## Milestone status (updated 2026-12-13)
- **M0 Discovery** ✅: diagnostics, stock firmware, partition backup (`firmware.md`, `flash-plan.md`).
- **M1 Proof of concept** ✅: Android 16 GSI booted on the 4.9 kernel we compiled (`bringup-status.md`).
- **M2 Android 17** ✅: our own LineageOS 24 build from source with Google apps and Pixel look, daily-usable
  (`current-state.md`, `a17-status.md`, `a17-kernel-review.md`).

## Strategy comparison

| | A: GSI on stock 4.9 kernel | B: dedicated ROM (klarnet2009's LOS 24 device tree) | C: mainline 6.19 kernel |
|---|---|---|---|
| Reachable Android | 16 (17 uncertain) | **17** | 17 (paired with B) |
| Work required | low | high (LineageOS build ~300 GB, Mesa, libcamera) | mostly done already |
| Hardware features | stock vendor blobs (camera, Samsung modem) | open drivers + custom HALs | same |
| Security | kernel we can compile | ours if we rebuild | ours |
| Risk | low | medium | medium |
| First boot | **weeks → days** | weeks | — |

## Recommended path

### Phase 0: Discovery ✅ completed 2026-12-04
1. ✅ Diagnostics run (2026-12-04): Treble, A-only, SAR, VNDK 30, no `super`, `system` 4.6 GiB.
2. ✅ Firmware already `T545XXS4CWJ1` (the base required by the known ports), bootloader unlocked, `warranty_bit=0`.
   ⚠️ The first flash of non-Samsung images trips Knox permanently (irrelevant for a tablet dedicated to the
   project, but to be accepted knowingly).
3. Download the stock firmware (Bifrost) and set up Odin on the Windows PC.
4. Clone (outside the repo, `kernel/src/`) the two klarnet2009 repositories and the official Samsung drop;
   **verify** that the first commit of the 4.9 kernel matches the Samsung tarball byte for byte.

### Milestone 1: First boot (PoC)
Recommended in two steps:
- **1a, quick and reversible:** stock OS4 → vbmeta disabled → `boot.img` with the 4.9 kernel *we compiled*
  → Android 16 GSI of known origin (TrebleDroid). Validates the whole flash/recovery chain at low risk.
- **1b:** flash the `a17-n52r` release (Android 17) **as a test on a device without data**, to
  measure what really works. Acceptable because the tablet is empty, but not to be used with real accounts
  until rebuilt from source.

### Milestone 2+: Reproducible build from source
- Kernel 6.19 + 18 modules: buildable in the OrbStack VM on the Mac (like the 4.9 kernel).
- Full LineageOS 24: ~300+ GB of disk, 32 GB RAM is enough with `-j8`…`-j12` + 32 GB swap/zram.
  A dedicated 1 TB Windows SSD is enough; an ARM MacBook is **not** suitable for AOSP builds.
- Make klarnet2009's scripts portable (remove `/build2/...` paths), then build and sign with
  **our own keys**.

### Milestones 3-5
Follow the "not tested" areas declared upstream: real SIM/LTE, S Pen, POGO dock, Keymaster TEE, Venus crash,
battery life/suspend.

## Decisions taken with the owner
- Third-party binaries were flashed only for testing (Milestone 1b); daily use is on our own build.
- Priority: Android 17 as soon as possible, then verify and fix pieces one at a time.
