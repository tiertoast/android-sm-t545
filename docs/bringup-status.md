# Bring-up status: Android 16 GSI (Milestone 1)

**2026-12-05: FIRST BOOT SUCCEEDED** ✅
`treble_arm64_bvN-userdebug 16 BP2A.250605.031.A3` (ponces AOSP 16) on kernel `4.9.227-23809241` self-compiled
(clang 18, OrbStack VM), stock Android 11 vendor (VNDK 30), SELinux **permissive**. `sys.boot_completed=1`, 0 tombstones.

Legend: ✅ verified via adb · 👆 to be checked by hand · ⚠️ works with caveats · ❌ doesn't work

| Area | State | Evidence |
|---|---|---|
| Boot / kernel | ✅ | AOSP animation, boot completed |
| Display | ✅ | 1200×1920, 240 dpi, 60 Hz |
| GPU | ✅ | Adreno 615, OpenGL ES 3.2 (stock vendor driver 12/2020) |
| Touch | ✅ | real use (2026-12-05) |
| S Pen | 👆 | `sec_e-pen` registered; pen not available for the test |
| Wi-Fi | ✅ | real connection OK. `wlan0` present, scan finds networks. The CLD3 driver is **built into the kernel** (`CONFIG_QCA_CLD_WLAN=y`, as in stock) [V]: the vendor's `qca_cld3_wlan.ko` is an unneeded leftover, its `module_layout` error is harmless |
| Bluetooth | ✅ | service ON |
| Audio | ✅ | listening verified by hand |
| Battery | ✅ | level and state read (27 %, charging) |
| Sensors | ✅ | 23 hardware sensors |
| Cameras | ✅ | 2 devices; photo verified by hand |
| Flashlight | ✅ | verified by hand |
| USB / adb | ✅ | adb active (needs RSA authorization) |
| LTE / SIM | ❓ | not tested |
| SELinux enforcing | ❌ | Flash 3 (2026-12-05): bootloop, reason `reboot,netbpfload-missing`. Back to permissive without data loss |

First boot logs: `diagnostics/flash2-20261205/` (git-ignored).

## Next steps
1. ✅ Basic manual tests (touch, audio, Wi-Fi, flashlight, camera). Left: S Pen, headphone jack, BT with a device, LTE.
2. ✅ Denials collected; ❌ enforcing test failed (see below). Enforcing needs system-side sepolicy → build from source (M2).
3. ✅ `qca_cld3_wlan.ko`: not a problem (driver already in the kernel).
4. [V] Milestone 2 moved to [Android 17 from source](current-state.md).

## SELinux denial analysis (2026-12-05, 11 min uptime, permissive)
Collected: `dmesg` + `logcat -b all` → `diagnostics/selinux-20261205-1055/` (git-ignored). 1063 distinct combinations.

| Group | Weight | Assessment |
|---|---|---|
| `flags_health_check`, `hal_camera_default` → `open/getattr` on every `/dev/__properties__/*` | ~85 % | enumeration of all properties: noise, in enforcing they simply don't see them [I] |
| `vendor_init` → `set` on properties (`ro.adb.secure`, `ro.config.media_sound`, …) | 19 | typical vendor 11 / system 16 mismatch; non-essential properties [I] |
| `hal_health_default` → sysfs `sm5705-charger/power_supply/otg/online`, `fuelgauge/type` | 47 | in enforcing the OTG state might not be read; battery level from other nodes [I] |
| `hal_thermal_default` → `/sys/devices/virtual/sec/sec-bk-thermistor/temperature` | 38 | one thermal sensor not readable [I] |
| `system_server` → `extcon0` (external display output), `ioctl` on `users/0.xml` | 30 | minor [I] |
| `nfc`, `secure_element` → writes to `system_data_file` | 5 | NFC might not save its state [I] |

No denials on domains needed for boot (init, vold, zygote, surfaceflinger) → **hypothesis: enforcing boots**;
checking it needs a flash of `AP_boot_enforcing.tar` (only `boot`, way back with `AP_A16GSI_permissive.tar`).

## Kernel config differences: stock vs self-built [V]
`extract-ikconfig` on the stock boot vs `out/.config`: removed only UH/RKP/KDP/DEFEX/FIVE/PROCA/ICD,
`MODULE_SIG_FORCE`, debug options (`DEBUG_INFO`, `QCOM_RTB`, `SCHEDSTATS`, evtlog); added `BLK_CGROUP`,
`CGROUP_WRITEBACK`, LZ4 (needed by Android 12+). No differences in hardware drivers.

## Flash 3: enforcing test failed (2026-12-05)
- `AP_boot_enforcing.tar` → `PASS`, then continuous reboots. Back with `AP_boot_permissive.tar`: normal boot, data intact.
- [V] `ro.boot.bootreason` = `reboot,netbpfload-missing`. init/`bpfloader` reboots the system when it can't
  start `/apex/com.android.tethering/bin/netbpfload` (happens around 40 s into boot).
- [V] In permissive the same step succeeds (`NetBpfLoad v0.47 … kver:40900e3`, maps created, `bpf.progs_loaded=1`).
- [V] Denials of the first ~12 s (before `logd.auditd`) are not logged; `pstore` only held the first 6 s
  of the last attempt (forced power-off) → the exact denied rule **is not yet known**.
- [D] The original port (see README credits) reports enforcing on **LineageOS 23 with its own SELinux rules for the Android 11 vendor** (rules unpublished);
  the "vanilla" ponces GSI doesn't have them. [I] System-side sepolicy is needed → comes with a build from source (Milestone 2).
- To capture the full log: let the enforcing attempt reboot **by itself**, enter Download mode during
  that reboot, go back to permissive and read `/sys/fs/pstore/console-ramoops-0` (readable from adb, group `log`).

## Known issue reported by the original port (see README credits) (to be checked here)
[D] With kernel 4.9 Android 16 doesn't create `local_net_access_map` (BPF LPM_TRIE) → `system_server` crashes at every
**app uninstall/update** (a "soft" UI restart). Declared fix: `android16/bpf_localnet_stub.c`
in the kernel source, to be installed in the system image.
