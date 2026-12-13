<p align="center">
  <img src="docs/assets/banner.svg" alt="android-sm-t545: Android 17 on the Samsung Galaxy Tab Active Pro LTE" width="100%">
</p>

A personal project to run **Android 17 (LineageOS 24)** on the **Samsung Galaxy Tab Active Pro LTE**
(SM-T545, `gtactivexl`, Qualcomm SDM670), with Google apps and a Pixel look.

It builds on [klarnet2009](https://github.com/klarnet2009)'s port (mainline Linux 6.19 kernel, LineageOS 24 device tree),
which this repository reproduces, reviews and extends: kernel fixes, a from-source ROM build, Pixel styling.

> [!WARNING]
> Experimental. Flashing trips Knox permanently and can brick the device. Nothing here comes with any guarantee.
> No firmware, images, proprietary blobs or keys are included or redistributed.

## Status

**Daily-usable** on our tablet (2026-12-13). Details in [docs/current-state.md](docs/current-state.md).

| | |
|---|---|
| ✅ Working | display, touch, S Pen, Vulkan GPU, audio, both cameras, sensors, Wi-Fi, Bluetooth, NFC, GPS, fingerprint, USB |
| ✅ Fixed by us | charging voltage and thermal limits, suspend on unplug, USB stalls, reboots on fingerprint unlock, clock after reboot without network, max backlight |
| ✅ Pixel look | Pixel Launcher (tablet), Wallpaper & style, Pixel clocks and sounds, Google Calculator/Clock/Calendar, our own boot animation |
| 🔧 Next build | weather and events in At a Glance |
| ⏸ Parked | slow Wi-Fi with one specific Wi-Fi 6 router |
| ❓ Untested | SIM / LTE |

<p align="center">
  <img src="docs/bootanimation-preview.gif" alt="Boot animation: four dots in the Google colors" width="240">
</p>

## What's in here

| Path | Contents |
|---|---|
| [`kernel/patches-t545/`](kernel/patches-t545) | Our kernel patches on top of klarnet2009's: charger and fuel gauge, USB, PHY tuning, PMIC power-off reasons, panel backlight, QSEECOM locking |
| [`device/samsung/gtactivexl/`](device/samsung/gtactivexl) | Our additions to the device tree: Pixel pieces, overlays, sepolicy, RTC service, a `frameworks/base` patch |
| [`scripts/wsl/`](scripts/wsl) | LineageOS 24 build on a Windows PC with WSL2: `setup`, `prepare`, `pixel`, `build` |
| [`scripts/orb/`](scripts/orb) | Kernel builds in an Ubuntu arm64 VM (OrbStack) on a Mac |
| [`scripts/`](scripts) | Diagnostics, partition backup, vbmeta and boot image tools, boot animation generator |
| [`docs/`](docs) | Everything we found, with each claim marked verified / declared / hypothesis |

Folders and files named `nostro`/`nostre` (Italian for "ours") hold our own changes, kept apart from klarnet2009's.

## Documents

| File | Contents |
|---|---|
| [docs/current-state.md](docs/current-state.md) | Where things stand, build flow, next steps |
| [docs/a17-kernel-review.md](docs/a17-kernel-review.md) | Full review of the 6.19 kernel against Samsung's 4.9, and what we fixed |
| [docs/a17-status.md](docs/a17-status.md) | Android 17 hardware status and investigations (Wi-Fi, USB, fingerprint resets, power-offs) |
| [docs/a17-build.md](docs/a17-build.md) | Building kernel and LineageOS 24 from source, Pixel style |
| [docs/flash-plan.md](docs/flash-plan.md) | Flashing, backup and anti-bootloop procedures |
| [docs/firmware.md](docs/firmware.md) | Stock firmware and recovery |
| [docs/research.md](docs/research.md), [docs/roadmap.md](docs/roadmap.md) | Prior work and strategy |
| [docs/hardware.md](docs/hardware.md), [docs/treble-analysis.md](docs/treble-analysis.md) | Hardware and partition layout |
| [docs/bringup-status.md](docs/bringup-status.md), [docs/a17-plan.md](docs/a17-plan.md) | Earlier milestones (Android 16 GSI, first Android 17 tests) |

## Diagnostics

```bash
brew install --cask android-platform-tools   # if adb is missing
scripts/diagnose.sh                          # read-only, changes nothing on the tablet
```
Writes `diagnostics/summary-<date>.md` (identifiers redacted) and `diagnostics/<date>/` (raw, git-ignored).

## Credits

- [klarnet2009/linux-sm-t545](https://github.com/klarnet2009/linux-sm-t545): the Android 17 port this work starts from.
- [sdm670-mainline](https://gitlab.com/sdm670-mainline/linux): mainline Linux for SDM670.
- [LineageOS](https://lineageos.org), [MindTheGapps](https://github.com/MindTheGapps), [PixelOS](https://gitlab.com/PixelOS-AOSP): base system, Google apps, Pixel components (downloaded at build time, not stored here).
