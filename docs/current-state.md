# Current state (2026-12-13)

Legend: **[V]** verified on the tablet · **[I]** expected, not yet verified.

## On the tablet now
Build from source: LineageOS 24 (Android 17, `CP2A`), `ro.build.date` 2026-12-12 18:58, diagnostic variant (`T545_DEBUG=1`),
kernel #15b (mainline 6.19.10 + klarnet2009's patches + 0101–0110 from this repo). SELinux enforcing, FBE. Used daily. [V]

| Area | State |
|---|---|
| Display, touch, S Pen, GPU (Vulkan), audio, cameras, sensors, Wi-Fi, BT, NFC, GPS, fingerprint | working [V] |
| Charging | 4.22 V like Samsung, stock temperature thresholds, `CHARGE_COUNTER` [V] |
| Suspend | with the cable unplugged the tablet suspends (s2idle) [V]; with a computer connected adb stays up [V] |
| USB transfers | full speed, large `adb pull` OK (QUSB2 PHY tuning) [V] |
| Fingerprint unlock | no more resets (shared SCM lock) [V] |
| Clock without network | restored from a saved RTC offset [V] |
| Pixel look | Pixel Launcher (tablet), Wallpaper & style, Pixel clocks, Pixel sounds, Google Calculator/Clock/Calendar, custom boot animation [V] |
| LineageOS Updater | removed: unofficial build, updates via Odin [V] |
| At a Glance | shows the date; **weather and events missing**, fix ready for the next build [I] |
| Slow Wi-Fi | only with one specific Wi-Fi 6 router; parked |

## Ready for the next build (not built yet)
Weather/events in At a Glance (root causes in `a17-kernel-review.md`, end of group A):
1. `overlay-custom/T545IntelligenceOverlay`: `config_systemUiIntelligence` = Android System Intelligence (as on Pixels),
   so Android 17's Private Compute Core sandbox lets ASI start.
2. `configs/sysconfig/t545-asi-associations.xml`: Google app and Play services may bind to ASI.
3. `patches/frameworks_base/0001-frameworks_base-gms-pixel-identity.diff`: Play services reports a Pixel
   (main process Pixel Tablet, background processes Pixel 5a, Play Integrity process untouched), like PixelOS.

After flashing, check: weather card in At a Glance (may take a while after the first sync), Updater still absent,
clock still restored without network.

## Build flow (Windows PC, WSL2 Ubuntu)
1. Copy `prepare-los24.sh`, `device-custom.tar.gz` (tar of `device/samsung/gtactivexl`) and
   `vendor-gtactivexl.tar.gz` (blobs, never committed) into a transfer folder on the PC.
2. `rm -rf ~/t545/device/samsung/gtactivexl && mkdir -p ~/t545/device/samsung/gtactivexl && tar -xzf device-custom.tar.gz -C ~/t545/device/samsung/gtactivexl`
3. `bash prepare-los24.sh <path>/vendor-gtactivexl.tar.gz`: no line must say `NOT APPLICABLE` (the minigbm ones are expected).
4. `T545_DEBUG=1 bash build-los24.sh ~/t545/boot-a17-gruppoA-b.img` → `~/t545/out/T545_A17_custom_debug_AP.tar`.
5. Odin, AP slot only, Auto Reboot on.

Before the next build, the previous Google-app-only patch must be reverted in `~/los24/frameworks/base`
(`git apply -R .../0001-frameworks_base-gsa-pixel-tablet-identity.diff`), since it was replaced.
Since 2026-12-13 the custom files are named `*-custom*` (formerly `*nostro*`): the PC copy of
`~/t545/device/samsung/gtactivexl` must be deleted and re-extracted (step 2 does this); `prepare-los24.sh` stops otherwise.

## Upstream
klarnet2009/linux-sm-t545 checked on 2026-12-13: last push 2026-12-03, still at `f2c65235` (release a17-n52r),
no other branches, no issues. Everything the A17 build uses is already pulled in by `prepare-los24.sh` and
`build-kernel-a17.sh`; Mesa and libcamera remain the release prebuilts. [V]

## Later
- Monthly LineageOS updates (repo sync + prepare + build) and signing with own release keys instead of test-keys.
- DTB work (PMIC ADC/thermal alarm, cover Hall sensor, rpmh-stats), see `a17-kernel-review.md` section C.
- Final build with wipe: eMMC CQE and ICE encryption, `/metadata`, debug cleanup (section D).
