# Feasibility and strategy

## Verdict (2026-12-04)
**Feasible, with high probability.** Not a guess: in the last 50 days another developer published both a 4.9
kernel adapted for Android 16 GSIs and an **Android 17 / LineageOS 24 port on mainline Linux 6.19** for this exact
model, with GPL/Apache sources (see `research.md`).
The project changes nature: from "porting from scratch" to **reproducing, verifying and improving** existing work
that nobody has reviewed yet.

## Milestone status (updated 2026-12-14)
- **M0 Discovery** ✅: diagnostics, stock firmware, partition backup (`firmware.md`, `flash-plan.md`).
- **M1 Proof of concept** ✅: Android 16 GSI booted on a self-compiled 4.9 kernel (`bringup-status.md`).
- **M2 Android 17** ✅: LineageOS 24 built from source with Google apps and Pixel look, daily-usable
  (`current-state.md`, `a17-status.md`, `a17-kernel-review.md`).
- **M3 Own sources** ✅: kernel, boot, vendor and signing from this repository, private keys,
  per-device radio addresses (`own-sources.md`, `vendor-sources.md`, `boot-from-source.md`, `signing.md`).

## Strategy comparison

| | A: GSI on stock 4.9 kernel | B: dedicated ROM (LOS 24 device tree) | C: mainline 6.19 kernel |
|---|---|---|---|
| Reachable Android | 16 (17 uncertain) | **17** | 17 (paired with B) |
| Work required | low | high (LineageOS build ~300 GB, Mesa, libcamera) | mostly done already |
| Hardware features | stock vendor blobs (camera, Samsung modem) | open drivers + custom HALs | same |
| Security | kernel can be self-compiled | own if rebuilt | own |
| Risk | low | medium | medium |
| First boot | **weeks → days** | weeks | — |

## Current path

- [V] Discovery and GSI bring-up are recorded in [firmware](firmware.md) and
  [bring-up status](bringup-status.md). See [the first Android 17 tests](a17-status.md)
  for the transition to mainline.
- [V] The [build flow](current-state.md#build-flow-windows-pc-wsl2-ubuntu)
  covers the Mac VM and the WSL2 PC. See [source checks](own-sources.md)
  and [vendor results](vendor-sources.md) for the offline comparisons.
- [I] Remaining work includes SIM/LTE, the POGO dock, further power measurements
  and the items in [current state](current-state.md#open-items).

## Decisions taken with the owner
- Third-party binaries were flashed only for testing (Milestone 1b); daily use is on the build from source.
- Priority: Android 17 as soon as possible, then verify and fix pieces one at a time.
