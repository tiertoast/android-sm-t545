# Android 17 status: first install (Flash 4, 2026-12-05) and builds from source

The first install used the [original port](../README.md#credits).

**Odin flash succeeded** (AP + USERDATA in one session, starting from the A16 GSI on stock vendor): first known case
with Odin and with this starting point, both "not tested" by the author [V].

`LineageOS 24.0-20261203-UNOFFICIAL-gtactivexl`, Android 17 `CP2A.260605.016`, `userdebug` with `release-keys`,
kernel `6.19.10-t545-poc-gf82d19cf0dc9-dirty`, **SELinux Enforcing**, FBE-encrypted `/data` (`ro.crypto.type=file`),
`sys.boot_completed=1` [V].

Legend: ✅ verified via adb · 👆 to be checked by hand · ❓ not testable now

| Area | State | Evidence |
|---|---|---|
| Boot / SELinux | ✅ | enforcing, 0 app/process crashes in the first boot log |
| Display | ✅ | 1200×1920, 240 dpi, 60 Hz |
| GPU | ✅ | RenderEngine Vulkan (Ganesh), Vulkan device initialized |
| Touch / S Pen | ✅/👆 | `fts1ba90-t545` and `w9019-t545` registered; real use to be checked |
| Wi-Fi | ✅ | enabled |
| Bluetooth | ✅ | on |
| Battery | ✅ | 39 %, charging via USB, 40.0 °C |
| Sensors | ✅ | 21 hardware sensors active |
| Cameras | ✅/👆 | 2 devices; photo to be checked |
| Audio | ✅/👆 | speaker output active; listening to be checked |
| Headphone jack | 👆 | `SM-T545 Headset Jack` registered |
| Modem | ✅/❓ | baseband `EN_PACK-1.587836.9` read; no SIM inserted |
| Fingerprint, NFC, GPS, HW video | 👆 | declared working [D] |

## SELinux denials at first boot [V]
Only 40, all from components of the port, none critical:
- 38 × `t545_setup` (`t545-setup.sh`, `mkdir`, `touch`, `rm`) → `capability dac_override/dac_read_search`:
  the port's setup script touches files of other users without the permission.
- `vendor_init` → `getattr` on `/mnt/vendor/t545cache`; `e2fs` (`make_f2fs`) → `search` on `sysfs_devices_block`.

`dmesg` not readable from `shell` in enforcing (expected). Logs: `diagnostics/a17-n52r-20261205/` (git-ignored).

## Slow Wi-Fi (2026-12-05)
Same 5 GHz network, same test (25 MB download from Cloudflare, ping to the router):

| | Mac | A17 tablet |
|---|---|---|
| Download | ~46 MB/s | **~2.1-2.4 MB/s** |
| Router ping, every 0.2 s | 3.8 ms average | **72-83 ms** average (min 1.7, max 211) |
| Router ping, every 1 s | — | **147 ms** average (max 300) |

[V] Mainline driver `ath10k_snoc` (WCN3990), 802.11ac at 5220 MHz, RSSI -64, Rx link 433 Mb/s, Tx link not reported (-1).
Firmware [V]: ath10k `firmware-5.bin` + `WLAN.HL.2.0.1.c12-00006` (built 2019-03-14), `board_id 0xff`, `cal` file.

### Tests with adb root (all reverted afterwards) [V]
| Test | Router ping (average) | Download |
|---|---|---|
| Normal | 84 ms | 2.5 MB/s |
| `cmd wifi force-low-latency-mode enabled` | 88 ms | 2.5 MB/s |
| `iw dev wlan0 set power_save off` (checked `off` before and after) | 78 ms | 2.6 MB/s |
| deep cpuidle disabled (WFI only) | 100 ms | 2.5 MB/s |
| Bluetooth off | 100 ms | 2.3 MB/s |

→ **Ruled out**: host-side power save, CPU idle states, Bluetooth coexistence.

Per-packet delay, with power save off: `205 206 104 4 3 3 4 97 206 205 103 4 2 3 2` ms. Mac → tablet
shows the same pattern too (up to 820 ms). Delays are **multiples of ~100 ms (beacon interval)** repeating in
cycles of ~1.6 s: packets stay queued and are released in bursts.
[I] Candidate causes: (1) the WCN3990 firmware enters power save anyway or goes off-channel periodically
(e.g. firmware scans/roaming; `chan info: invalid frequency 0` every ~20-40 s in dmesg); (2) periodic link-stats
queries from the framework blocking the TX queue; (3) unsuitable calibration/board data (`board_id 0xff`).

### Self-built kernel with ath10k debugfs (2026-12-05, `AP_A17_boot_wifidebug2.tar`) [V]
- Normal boot (SELinux enforcing). `fw_stats`: out of ~205 queued MPDUs **235 "Excessive retries"** and 67 dropped for
  too many attempts → the problem is **transmission**. ANI and power save change nothing.
- `/dev/t545fw/ath10k/WCN3990/hw1.0/board.bin` → `/vendor/firmware_mnt/image/bdwlan.bin` (`9bdf7859…`), i.e. the
  **generic Qualcomm** board data from the modem partition (created by `t545-modem.sh`).
- Samsung stock uses **its own** board data instead: `/vendor/firmware/wlan/qca_cld/bdwlan.bin` (`5c4057ba…`), different,
  plus `WCNSS_qcom_cfg.ini` with `gSetTxChainmask1x1=1`, `gSetRxChainmask1x1=1`, `TxPower2g=10`, `TxPower5g=10` (ignored by ath10k).
- Reloading the board data live (`simulate_fw_crash assert`) **is not possible**: the Wi-Fi firmware runs in the modem, the
  modem restart fails (`port failed halt`) and resets the SoC → tablet reboot. No damage.
- Test: `scripts/orb/a17-initramfs-bdf.sh` puts the Samsung board data in the initramfs and makes `t545-modem.sh` use it
  (also removes the author's adb key and 42 `*.before_*` files): `AP_A17_boot_wifidebug_bdfsamsung.tar`.

### Result of the Samsung board data + antennas test (2026-12-05) [V]
- Flashing `AP_A17_boot_wifidebug_bdfsamsung.tar` has no effect on Wi-Fi: in Android 17 the `board.bin` link is created by
  `/vendor/bin/t545-setup.sh modem` (line 38, → `/vendor/firmware/apnhlos/image/bdwlan.bin`), not by the initramfs
  `t545-modem.sh` (that one applies to the A16 GSI). The historical experiment now takes an explicit payload. The current initramfs omits that key entirely.
- Live test **succeeded without reboot**: Samsung board data copied into `/dev/t545fw/.../board.bin`
  (tmpfs, context `t545_fw_file`), then `unbind`/`bind` of `ath10k_snoc` (18800000.wifi) and Wi-Fi off/on via
  `cmd wifi`. The modem doesn't reset (unlike `simulate_fw_crash`). Everything is undone at reboot.

| Configuration (5 GHz ch44 80 MHz, -68/-74 dBm) | download | average gateway ping | fw Excessive retries |
|---|---|---|---|
| generic board, 2 antennas (reference) | 2.1–2.3 MB/s | 84 ms, 5% lost | very high |
| Samsung board, 2 antennas | 2.1–2.3 MB/s | 80 ms | +15 500 in ~70 s |
| Samsung board, 1 antenna (`iw phy set antenna 1 1`, like `gSetTxChainmask1x1`) | 2.2 MB/s | 93 ms | +10 700 |
| same + `power_save off` | 2.4–2.5 MB/s | 72 ms | +9 700 |
| Samsung board, 1 antenna, 2.4 GHz ch6 | 1.3–1.5 MB/s | 85 ms | +13 100 |

Conclusion: **neither the board data, nor the number of chains, nor power save explain the slowness.** The gateway ping
stays in ~100 ms steps (= beacon interval) and the firmware counts thousands of retransmissions, while mac80211
sees `tx retries 0 / tx failed 0`. Remaining hypotheses [I]: interaction between the mainline driver and firmware
`WLAN.HL.2.0.1.c12-00006` (2019) on the TX/HTT path, or queue/credit handling in the modem.

### Latency investigation (2026-12-05, later) [V unless noted]
- The delay is there **in both directions**: tablet→router and Mac→tablet ping in ~103/206 ms steps (Mac→router: 3–10 ms).
- Replies arrive on a ~100 ms grid (= beacon interval 102.4 ms), with a regular periodic pattern.
- No change with: 10 dBm TX power, fixed rates (VHT MCS 0–4, legacy 6–24), 1 antenna, `power_save off`,
  airplane mode (no SIM: LTE isn't involved), no scan in progress (`iw event` empty).
- 3.3 V ch0 regulator (ldo19) at 3.0 V: the same value stock would pick (`qcom,vdd-3.3-ch0-config` 3.0–3.312 V).
- Main hypothesis [I]: the WCN3990 firmware stays in power save towards the AP (the AP holds frames until the beacon)
  even when ath10k asks for `WMI_STA_PS_MODE_DISABLED`.

### Driver logs (kernel `AP_A17_boot_wifilog.tar`, ATH10K_DEBUG) [V]/[I]
- `iw set power_save off` → ath10k sends `WMI psmode disable` [V], but the delay stays.
- HTT log of a ping (1 s interval): send → `tx completion` (status ACK) after **~102 ms** in half the cases, and
  reply received **~103 ms** later in others: both directions wait for a beacon interval [V].
- The firmware advertises `WMI_SERVICE_QPOWER` (Qualcomm PS-Poll power save) [V]; mainline ath10k never configures it [V].
  Samsung stock uses `gEnablePowerSaveOffload=2` (firmware power save with QPower) and qcacld toggles it
  together with power save [D, qcacld code].
- Hypothesis [I]: QPower stays active with `psmode disable` → the chip wakes up only at beacons.
- Patch `kernel/patches-t545/0101-ath10k-wcn3990-qpower-param.patch`: sends `WMI_STA_PS_ENABLE_QPOWER`
  (id 6) at every power save change; parameter `ath10k_core.qpower` (0 off, 1 on, -1 like upstream).

### QPower test (kernel `AP_A17_boot_qpower.tar`, 2026-12-05): ruled out [V]
- The `WMI_STA_PS_ENABLE_QPOWER` command goes out without errors (log `mac vdev 0 qpower 0`), but ping and speed don't change:
  QPower off+PS off 2.4–2.7 MB/s with 0/103/206 ms steps; QPower on 2.1–2.3 MB/s. Patch left with default -1
  (upstream behavior) and the `ath10k_core.qpower` parameter for future tests.
- WLAN_CE interrupts (sampled from `/sys/kernel/irq/N/per_cpu_count`): at rest they arrive **in bursts every ~102 ms**
  (= beacon) and around a ping there is none at +5 ms: the packet reaches the CPU late because the
  **firmware/modem** delivers it only at its periodic wake-up, not because the Linux driver reads it late [V, 10 ms resolution].
- No A-MSDU/`rx_confused` errors during downloads [V].

### Investigation resumed (2026-12-10, build with 6.19 kernel `#9`) [V unless noted]
- **Main home router (5 GHz, ch44, 80 MHz, -71 dBm):** gateway ping 156 ms average (min 2.5, max 818), always in ~100 ms steps.
- **U-APSD ruled out:** in mainline `IEEE80211_DEFAULT_UAPSD_QUEUES` is 0 and ath10k uses it only if mac80211 asks.
- **RF clock ruled out:** `rf_clk2` is on (count 1, consumer `18800000.wifi`), as in the mainline sdm845/sdm670 DTs. The Samsung DT votes no RF clock.
- **Phone hotspot (2.4 GHz, HT20, -39 dBm), tablet power save on:** ping 20 ms average (min 6, max 45), **no 100 ms steps**.
  → The chip and firmware can go fast. The problem shows up only with that router.
- That router is **Wi-Fi 6 (HE)**, advertises **u-APSD** and 802.11k, and does band steering between 2.4 and 5 GHz. The hotspot is HE but without u-APSD.
- Hypothesis [I]: incompatibility between the WCN3990 firmware (2019, Wi-Fi 5) and this router. Clues: the thousands of "Excessive retries" and the TX confirmations after ~102 ms seen before: the router receives the tablet's transmissions badly or late.

## Parked (2026-12-10)
- **Slow Wi-Fi**: **parked.** Wi-Fi is fine on other networks; the slowness only appears with one specific
  Wi-Fi 6 router. To be reopened only if it happens with other networks.
- **Boot screens:**
  1. the unlocked-bootloader screen where you have to press to continue;
  2. the "Samsung Galaxy…" screen with the red security notices in the middle.
  To study [I]: graphics in `up_param` (bootloader jpg images) and/or the `SEANDROIDENFORCE` signature at the end of the boot.img
  (absent both in the release and in the self-built boot.img files [V]). `up_param` is a bootloader partition: no changes
  without analysis, a verified backup and explicit confirmation.

## Sudden reboot while unlocking with the fingerprint (2026-12-07)

- Symptom [V]: while unlocking, the tablet resets without a panic; stage1 shows "previous boot did not end in a clean
  reboot". Console ramoops: no kernel error before the reset. pmsg ramoops (logcat of the previous boot): last
  lines = fingerprint authentication (`bauth_TLC_Communicator: Call FP cmd 0x6`, `onAcquired(7, 9002)`).
- Clue [V]: ~5 min earlier, `t545-qseecom: TA (app_id=17) non-listener INCOMPLETE: res=1 type=0x0 data=0x0`.
- Code [V]: `qsee_handle_listener_loop()` in `t545-qseecom.c` returns `-EIO` on INCOMPLETE with a `resp_type` other
  than `QSEOS_LISTENER_ID`, without answering TZ. The stock 4.9 qseecom (`__qseecom_process_incomplete_cmd`) always uses
  `resp->data` as the listener id and, if the listener doesn't exist, still answers TZ with
  `QSEOS_LISTENER_DATA_RSP_COMMAND` + `QSEOS_RESULT_FAILURE`.
- Hypothesis [I]: the TA stays stuck in TrustZone; the next fingerprint call blocks the secure world and the APSS
  watchdog (`17980000.watchdog`, fed by the `watchdogd` kthread) or TZ reset the SoC.
- Fix attempt: `kernel/patches-t545/modules/0201-t545-qseecom-answer-non-listener-incomplete.patch` (stock behavior).
- Live test of patch 0201 (module swapped live, 2026-12-07) [V]: the case repeats often (app_id 17 and 21,
  irq_retries 12 and 7, always > 0). TZ **rejects** the listener id 0 answer (`SMC failed ... cmd=3 a0=-2`, EINVAL_ARG):
  INCOMPLETE with type=0/data=0 is not a listener request. Patch 0201 doesn't fix it.
- Patch 0201 disabled (`.patch.off`): TZ rejects it.
- Side effect of the live test [V]: restarting `vendor.gatekeeper-t545` alone loses the SharedSecret agreed
  at boot (SoftSharedSecret), the PIN is rejected until reboot. Future gatekeeper tests: only with a full reboot.

### Cause found: overlapping SMC calls (2026-12-07) [V]
- kprobes on `__scm_smc_call` (qcom_scm) and `qsee_smc_raw` (t545-qseecom): the only INCOMPLETE of the test (irq_retries=56)
  comes 4 ms after an SMC from the GPU kworker (`svc=6 cmd=1` is_call_available + `svc=12 cmd=27`
  `qcom_scm_set_gpu_smmu_aperture`) started on another CPU while the securefp call was in progress; that GPU SMC takes
  2.7 ms instead of 0.2 (TZ busy).
- Stock 4.9: all SCM calls (qseecom included) under a single global `scm_lock`. Mainline: `qcom_scm_lock` in
  `qcom_scm-smc.c`, but t545-qseecom only uses its own private `scm_lock` → overlapping SMCs.
- Live test with the module taking `qcom_scm_lock` (address from kallsyms): 0 INCOMPLETE in ~200 s of unlocks,
  8 GPU SMCs arriving during a securefp call waited (max 145 ms).
- Final fix: `kernel/patches-t545/0102-qcom-scm-export-smc-lock-for-t545-qseecom.patch` (exports
  `qcom_scm_smc_lock/unlock`) + `kernel/patches-t545/modules/0202-t545-qseecom-share-qcom-scm-lock.patch`.
  The module requires the kernel with 0102: `boot.img` and vendor must be flashed together.

### Fix verified in the build (2026-12-10) [V]
Diagnostic build with kernel `#9 Dec 7 11:35` (patch 0102) and `t545-qseecom.ko` `5129971c` (patch 0202). About 20 fingerprint lock/unlock cycles, some in quick succession.
- **No reboot:** same `boot_id` before and after the test.
- **No `INCOMPLETE`** in the logs.
- **Only errors:** three `code 5` (CANCELED), when the PIN cancelled the authentication in progress. Normal behavior.
- **Result:** the cause (overlapping SMCs) is confirmed: with the shared lock the reboot doesn't happen.

## USB disconnecting with the screen off (2026-12-10)
- **Cause [V]:** with the screen off Android puts the tablet into s2idle suspend (`PM: suspend entry (s2idle)` every ~0.4 s) even with the cable connected to the Mac.
  - dwc3 suspends (`dwc3-qcom-legacy a6f8800.usb: port-1 HS-PHY not in L2`) and the Mac sees the device disappear.
  - The downstream `dwc3-msm` driver holds a wakeup source while there is a USB session; mainline doesn't.
  - `t545-usb-recover` only recovers stuck connections, it doesn't prevent suspend.
  - `/sys/power/wake_lock` doesn't exist (`CONFIG_PM_WAKELOCKS` off), so no userspace solution.
- **Patch `0103-usb-gadget-hold-wakeup-while-configured.patch`:** in `udc/core.c` a `usb_gadget_configured` wakeup source stays active only while the host has configured the gadget.
  - A wall charger never reaches CONFIGURED; a suspended host goes to SUSPENDED and releases it.
- **Result [V] (kernel `#10 Dec 10 21:20`):** the `usb_gadget_configured` wakeup source is active with the Mac connected. With the screen off (`mWakefulness=Asleep`) for over a minute there are 0 `PM: suspend entry` and adb stays connected.

### Large USB transfers stalling (2026-12-10) [V]/[I]
- **Symptom [V]:** `adb pull` and `adb exec-out` stop after ~180 KB. adbd logs `UsbFfs: connection terminated: read N failed with error Broken pipe`, i.e. the host resets the endpoint. Then the Mac's adb no longer sees the tablet until the server is restarted (`adb kill-server`). Short commands and logcat work. High-speed link (USB 2).
- **Comparison with the Samsung DT [V]:** the downstream `dwc3@a600000` node has `tx-fifo-resize`, `snps,has-lpm-erratum`, `snps,hird-threshold` and `qcom,dwc-usb3-msm-tx-fifo-size`. The port's only has `dis_u2_susphy`/`dis_enblslpm`.
- **Test 1:** `tx-fifo-resize` and `snps,usb2-gadget-lpm-disable` added to the release's board DTB with `scripts/orb/a17-dtb-usb.sh` (fdtput).
- **Result [V]: does NOT boot.** The stub jumps into Linux, then nothing: the console ramoops stays empty.
- **Why the DTB test didn't boot [V]:**
  - The fixed-layout stage-1 stub (`boot/stage1/stage1.c` + `groups.h`) writes into the DTB at **fixed offsets**: group status (`goff[]`), `PROT_OFF`, `BISECT_OFF` and serial number.
  - fdtput, by adding properties, moves those offsets, so the stub corrupts the DTB.
  - **Rule:** the release DTB is never modified. Settings are forced in kernel code (`of_machine_is_compatible("samsung,gtactivexl")`).
- **Diagnosis [V]**, with the dwc3 trace (tracefs) and the Mac's adb log:
  - 16 KB bulk INs complete normally (~44 MB/s), then the controller stops serving the queued IN requests right after a 24-byte OUT packet.
  - 50 ms later the Mac does reset/clear-halt and its log says `usb_read failed with status: device not responding`. Also with `ADB_LIBUSB=1`, so it doesn't depend on the adb backend.
  - DCFG = 0x00cc0810, i.e. LPMCAP on: the device advertises USB2 LPM and Macs use L1.
  - The Samsung DT flags `snps,has-lpm-erratum` on this core.
- **Test 2 [I]:** patch `0104-usb-dwc3-t545-disable-gadget-lpm.patch`, which sets `usb2_gadget_lpm_disable` only on gtactivexl. DTB unchanged.
- **Result of test 2 [V]:** kernel #12 boots; DCFG = 0x008c0810, LPM really off. But `exec-out` still stalls, at 40 KB: **LPM is not the cause.** 0104 stays, because it is harmless and consistent with the Samsung erratum.
- **Hypothesis 3, HS electrical signal [I]:**
  - The Samsung board DT (`sdm670-sec-gtactivexl-eif-r01`, qusb-phy-init-seq) uses IMP_CTRL1 0x1e and TUNE1 0x67, i.e. level-3 pre-emphasis at half width.
  - Mainline uses TUNE1 0x30 (no pre-emphasis) and IMP_CTRL1 0. HSTX_TRIM stays the fused one in both.
  - The symptom matches: only long INs (tablet TX) fail, and the Mac gets no handshake ("device not responding").
  - Patch `0105-phy-qusb2-t545-board-hs-tuning.patch`: override via `of_machine_is_compatible`.
- **Result of test 3 [V]: FIXED** with kernel #13 (0103 + 0104 + 0105).
  - 8 MB `exec-out` completed 3 times out of 3.
  - `adb pull` of framework.jar (44.7 MB) at 35.4 MB/s, with identical sha256 on Mac and tablet.
  - **Cause:** generic mainline QUSB2 PHY HS tuning (no pre-emphasis, impedance 0) instead of the Samsung board's.
  - This kernel became the base for the ROM build (`boot-a17-usbphy.img`).
- **Google apps [V]:** the Play Store versions of Calculator, Clock and Calendar have the same certificate as the integrated PixelOS prebuilts (calc 90e8b84c…, clock/calendar f0fd6c5b…). The Play Store updates them as system apps.

## ROM build 2026-12-10 (kernel #13, density 280, custom boot animation) [V]
- Working:
  - boot animation in `/product/media/bootanimation.zip` (600x600, custom);
  - Google Calculator and Clock from system/product, while Calendar is already updated from the Play Store in /data;
  - ASI, Weather, Wallpaper & style, Pixel Launcher as HOME;
  - ExactCalculator, DeskClock and Etar absent; no privapp errors;
  - `ro.sf.lcd_density=280`, `wm density` override removed.

### Sudden power-off (2026-12-11 ~00:00, Play Store in use) [V]/[I]
- **No software trace:** no tombstone, system_server crash or watchdog in dropbox. The next boot's ramoops only has the stub lines, so it was a cold boot.
- **PMIC PON registers** (regmap debugfs, read right after power-on):

  | PMIC | Registers | Meaning |
  |---|---|---|
  | PM660 (SID0) | PON_REASON1 0x80 (power key), OFF_REASON 0x40 (FAULT sequence), FAULT_REASON2 0x08 | **FAULT_N**: external fault, signalled by another PMIC |
  | PM660L (SID2) | OFF_REASON 0x40, FAULT_REASON1 0x02 | **GP_FAULT1** |

- **Reading:** a hardware power protection on PM660L, not an Android or kernel crash.
- **Meaning of GP_FAULT1 [I]:** not publicly documented. A pm8998 log associates it with a regulator over-current protection (OCP). The CPU governor is schedutil, not performance.
- **Further analysis (2026-12-11) [V]/[I]:**
  - Linux drives almost nothing of PM660L: the DT only has gpio@c000 (SID2) and the analog codec (SID3). WLED, LAB/IBB, flash and BoB stay in the bootloader/RPMh configuration.
  - PM660L rails: S1 = mx.lvl, S2 = gfx.lvl, S3 = cx.lvl, plus BoB 3.312 V (Samsung).
  - Mainline GPU at most 430 MHz, like the low Samsung levels; CPU 1.708 / 1.997 GHz, like stock. No obvious overclock.
  - Cause not determinable from a single event [I].
- **Tools for the next event:**
  - patch `0106-power-qcom-pon-t545-log-poweroff-reason.patch`: at every boot it prints the PON registers 0xC0..0xCA of PM660 (SID0) and PM660L (SID2) to dmesg, with the decoded reason. Example: `t545 PMIC SID2: last power-off by FAULT: GP_FAULT1`;
  - persistent logcat enabled on the tablet: `persist.logd.logpersistd=logcatd`, size 64, all buffers, in /data/misc/logd. To turn it off: `setprop persist.logd.logpersistd ""`.

### Lock screen only in portrait (2026-12-11) [V]
- `config_enableLockScreenRotation` is already true for sw600dp (framework, sw686dp at 280 dpi) and `lockscreen.rot_override` isn't enough.
- Lineage's SystemUI (`NotificationShadeWindowControllerImpl.shouldEnableKeyguardScreenRotation`) also requires the Lineage setting `lockscreen_rotation`, whose default (`config_lockScreenRotationEnabledByDefault`) is false. Result: NotificationShade window with `or=SCREEN_ORIENTATION_NOSENSOR`.
- **Build:** lineage-sdk overlay with `config_lockScreenRotationEnabledByDefault=true`.

### At a Glance shows only the date (2026-12-11) [V]/[I]
- **Verified [V]:**
  - the date at the top is the Pixel Launcher's `bc_smartspace_view` (At a Glance); the smartspace session with ASI works, but only `date_card_*` arrives;
  - the Google app's "At a Glance" widget works;
  - ASI lacked location and notifications (granted by hand) and Private Compute Services (installed from the Play Store); after reboot still only the date arrives;
  - ASI's dex files check `com.google.android.feature.PIXEL_EXPERIENCE` and `PIXEL_2024_EXPERIENCE`, absent from the system (`pm list features`).
- **Build:** `configs/sysconfig/t545-pixel-experience.xml` in product/etc/sysconfig, with PIXEL_EXPERIENCE and PIXEL_2017..2025(_MIDYEAR) like PixelOS. Only flags, no extra services.
- **Build:** `default-permissions-t545-asi.xml` (location + notifications for ASI, revocable).
- Continued in `a17-kernel-review.md` and `current-state.md`: the real causes were found on 2026-12-13.

## Kernel review (2026-12-11)
Full report with priorities in `docs/a17-kernel-review.md` (conclusion at the end). Urgent items were: charging to 4.35 V instead of 4.22 V, no suspend with the cable unplugged, no thermal protection while charging. All fixed in "group A" (kernel #15b + ROM), verified on 2026-12-12.
