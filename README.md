<p align="center">
  <img src="docs/assets/banner.svg" alt="android-sm-t545: Android 17 on the Samsung Galaxy Tab Active Pro LTE" width="100%">
</p>

A personal project to run **Android 17 (LineageOS 24)** on the **Samsung Galaxy Tab Active Pro LTE**
(SM-T545, `gtactivexl`, Qualcomm SDM670), with Google apps and a Pixel look.

This repository combines Linux 6.19 board support, a LineageOS 24 device tree,
kernel fixes and Pixel styling. See [Credits](#credits) for the original work.

> [!WARNING]
> Experimental. Flashing trips Knox permanently and can brick the device. Nothing here comes with any guarantee.
> No firmware, images, proprietary blobs or keys are included or redistributed.

## Status

[V] Since 2026-12-14 the tablet runs a build made entirely from this repository: LineageOS 24 with the
December 2026 security patch, signed with private keys, kernel and boot built from source.
See [current state](docs/current-state.md).

- ✅ **Working:** display, touch, S Pen, Vulkan GPU, audio, both cameras, sensors, Wi-Fi, Bluetooth, NFC, GPS, fingerprint, USB
- ✅ **Fixed here:** charging voltage and thermal limits, suspend on unplug, USB stalls, reboots on fingerprint unlock, clock after reboot without network, max backlight
- ✅ **Pixel look:** Pixel Launcher (tablet), Wallpaper & style, Pixel clocks and sounds, a custom boot animation
- ✅ **Google apps:** Play Store and services, plus Calculator, Clock, Calendar, Photos, Messages, Files and Contacts in place of the LineageOS apps
- 🔧 **In progress:** weather in At a Glance
- ⏸ **Parked:** slow Wi-Fi with one specific Wi-Fi 6 router
- ❓ **Untested:** SIM / LTE

## What's in here

| Path | Contents |
|---|---|
| [`kernel/`](kernel) | Board patches, config, 18 external modules and local fixes in `patches-t545/` |
| [`boot/`](boot) | Android 17 initramfs, board DTS, loaders, image packing and isolated regression inputs |
| [`device/samsung/gtactivexl/`](device/samsung/gtactivexl) | Merged product tree, HALs, overlays, SELinux policy, RTC service and Pixel settings |
| [`android/patches/`](android/patches) | LineageOS patches, codec service files and libcamera changes |
| [`build-recipes/vendor/`](build-recipes/vendor) | Mesa for both ABIs, camera HAL and Qualcomm service builds |
| [`scripts/orb/`](scripts/orb) | Kernel, boot and vendor builds and offline checks in the arm64 OrbStack VM |
| [`scripts/a17_populate_vendor.py`](scripts/a17_populate_vendor.py) | Assemble private vendor files using the [100-file manifest](scripts/a17_vendor.tsv) |
| [`scripts/wsl/`](scripts/wsl) | LineageOS sync, preparation, Pixel components, ROM build and first-stage init export |
| [`scripts/`](scripts) | Boot animation generator, diagnostics, backup and image tools |
| [`docs/`](docs) | Build flow, verification results and hardware investigations |
| [`LICENSES/`](LICENSES) | License texts, with source attribution in each imported area's NOTICE |

## Documents

| File | Contents |
|---|---|
| [docs/current-state.md](docs/current-state.md) | Where things stand, build flow, next steps |
| [docs/a17-kernel-review.md](docs/a17-kernel-review.md) | Full review of the 6.19 kernel against Samsung's 4.9, and what was fixed |
| [docs/a17-status.md](docs/a17-status.md) | Android 17 hardware status and investigations (Wi-Fi, USB, fingerprint resets, power-offs) |
| [docs/signing.md](docs/signing.md) | Private APK and APEX signing, verification and Odin packaging |
| [docs/own-sources.md](docs/own-sources.md) | Source import checks, kernel and module comparison |
| [docs/vendor-sources.md](docs/vendor-sources.md) | Build and verify the private vendor archive |
| [docs/boot-from-source.md](docs/boot-from-source.md) | Export first-stage init and build boot in the VM |
| [docs/a17-build.md](docs/a17-build.md) | Build history, early experiments and Pixel styling |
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
- [klarnet2009/android_kernel_samsung_gtactivexl](https://github.com/klarnet2009/android_kernel_samsung_gtactivexl) for the earlier 4.9 GSI work.
- [sdm670-mainline](https://gitlab.com/sdm670-mainline/linux): mainline Linux for SDM670.
- [LineageOS](https://lineageos.org), [MindTheGapps](https://github.com/MindTheGapps), [PixelOS](https://gitlab.com/PixelOS-AOSP): base system, Google apps, Pixel components (downloaded at build time, not stored here).
