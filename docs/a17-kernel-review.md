# General review of the A17 kernel (2026-12-11)

Read-only review: no flashing, tablet not connected. I compared kernel 6.19.10 (DT, t545 drivers, `.config`, klarnet patches) with the Samsung 4.9 kernel (`kernel/src/gtactivexl-4.9`) and with the DTB/cmdline actually in use (`firmware/a17-n52r/unpacked/board.dtb`).

Legend: [V] verified in the code or the DTB, [I] hypothesis to be checked on the tablet.

## High priority: charger and battery

### 1. No temperature protection while charging at 5 V [V]

**Stock** (`sdm670-sec-gtactivexl-battery-common.dtsi`):

| Condition | Behavior |
|---|---|
| Battery above 50 °C or below 0 °C | Charging stops (resumes at 45 °C / 5 °C) |
| Battery above 41 °C (high swelling) | 1575 mA and 4.05 V float voltage |
| Battery below 15 °C (low swelling) | 1050 mA |
| Charger (`chg_therm`) above 80 °C | Input limited to 1000 mA |

**Port driver** (`sm5705-chg-t545.c`):
- Uses the temperature only to decide whether to use 9 V.
- With a 5 V adapter it always charges at 2100 mA and 4.22 V, at any temperature.
- `sm5705-fg-t545.c` always reports HEALTH GOOD, so Android never warns about overheating.

**Fix:** apply the stock thresholds in the charger polling loop (every 2 s). That means stopping charging, reducing the current and lowering the float voltage, and having `fg` report OVERHEAT/COLD. Kernel code only, no DT.

### 2. Incomplete charger initialization [V code, I real values]

Stock `sm5705_charger_initialize()` (sm5705_charger.c:1782) writes these registers at boot:
- float voltage (BATREG) 4.22 V
- top-off current (TOPOFF) 300 mA, timer 45 min, AUTOSTOP
- AICL threshold 4.5 V with AICL enabled
- boost current limit (IQ3LIMIT) 3.5 A
- OVPSEL

The port driver writes only currents, mode and OVPSEL. **Everything else depends on how the bootloader leaves the chip** (`FLOAT_MV` is defined but never written).

**Fix:** replicate the stock initialization in probe. First read what the registers hold now on the tablet (i2c read-only).

### 3. Battery temperature source [I]

- **Stock:** reads the battery thermistor from the PM660 ADC, channel 0x51 (`sec_battery.c:8611`).
- **Port:** reads register 0x09 of the SM5705 fuel gauge, which might be the chip's internal temperature rather than the battery's.

**Check:** compare the value on the tablet with the expected one, e.g. after some charging. Point 1 depends on this.

## Medium priority

### 4. PMIC ADC and thermal alarm missing [V]

The DT only defines rtc, pon and gpio for PM660. Missing:
- `temp-alarm@2400`, the chip temperature alarm, which would record a PMIC overheat before a shutdown;
- `adc@3100` and `adc-tm`, i.e. the thermistors of battery (0x51), charger (0x4e), back (0x4d), AP (0x50) and PA (0x4f).

The modules are already built (`QCOM_SPMI_TEMP_ALARM`, `QCOM_SPMI_ADC5`, `ADC_TM5` = m). Only the DT is missing.

**Cost:** a DTB change, so `groups.h` must be regenerated (with `groups.py`) and the stub rebuilt. The fixed offsets change. A job of its own, to be tried carefully.

**Benefit:**
- real battery and skin thermal zones;
- more clues on the GP_FAULT1 power-off;
- the right source for point 3.

### 5. `hung_task_panic=1` on the command line [V]

- A process blocked for more than 120 s (e.g. a long eMMC stall) reboots the tablet. Useful during bring-up, risky for daily use.
- **Not related to the Play Store power-off:** that was a PMIC fault with the tablet off, not a reboot.

**Fix without touching the DTB:** in a device init `.rc`, `write /proc/sys/kernel/hung_task_panic 0`. The log warnings stay.

### 6. eMMC inline encryption off [I]

With `MMC_CRYPTO=n` file encryption is done by the CPU instead of the ICE hardware, costing battery and speed. First check that mainline `sdhci-msm` supports ICE on sdm670.

## Low priority (cleanup for a "final" build)

- **7. Thermal emergency:** `THERMAL_EMERGENCY_POWEROFF_DELAY_MS=0`. If the orderly critical-temperature shutdown hangs, nobody forces the power-off. Proposal: 5000.
- **8. Security:**
  - `HARDENED_USERCOPY=n` and `INIT_ON_ALLOC_DEFAULT_ON=n`: Android GKI has them on, at a small performance cost.
  - Debug options remain: `PM_DEBUG`, `DEBUG_INFO`, `DEVMEM`, `-t545-poc` version. To be removed in the build signed with own keys.
- **9. klarnet patches, all harmless with the current command line** [V]:
  - 0006 (every reboot goes to Download) only triggers with `t545.dl` other than 0. The command line has `t545.dl=0`.
  - 0004 only triggers with `pd_ignore_unused`, which isn't there.
  - `t545-dltimer` feeds the watchdog every 4 s together with `qcom_wdt`. Harmless.
- **10. Already fine** [V DTB]:
  - CPU zones with thresholds at 85 and 95 °C;
  - GPU with passive threshold at 95 °C and critical at 125 °C;
  - LMh off in the DTB but turned on by the stub (`cpufreq` group) [I: to confirm in `/proc/interrupts`].
- **11. Governor at boot:** `cpufreq.default_governor=performance` until Android sets schedutil, which was verified. No action.

## Second pass: board tunings (2026-12-11)

Value-by-value comparison between the Samsung dtsi files and the DTB in use.

### 12. eMMC: DDR configuration different from Samsung [V values, I effect]

- **Samsung:** `qcom,ddr-config = <0xC3040873>` (`sdm670.dtsi`, sdhc_1).
- **The port's DTB** doesn't have the property, so `sdhci-msm` uses the generic value `0x80040873`.

The same kind of difference as the USB one: a board tuning register replaced by a generic value. It concerns HS400 timing. With the wrong value CRC errors or re-tunings under load could appear.

**Fix without DTB:** in `sdhci-msm.c`, for `samsung,gtactivexl`, set `ddr_config = 0xC3040873` (like patch 0105 for USB).

**First, on the tablet:** look for `mmc0` errors in dmesg (CRC, timeout, retune).

### 13. eMMC: command queue (CQE) off [V]

- **Samsung:** uses the hardware command queue (`cmdq_mem`, `pm-qos-cmdq` latencies).
- **The port's DTB:** has the `cqhci` register, but not `supports-cqe`. Effect: slower mixed reads and writes.

**Fix:** force it in code like point 12. To be tried carefully, because CQE had problems on some eMMCs.

### 14. eMMC: hardware encryption is described in the DTB [V]

The DTB contains sdhc_1's `ice` register and clock, and Samsung uses ICE (`sdhc-msm-crypto`). So `CONFIG_MMC_CRYPTO=y` is enough to move encryption from the CPU to the hardware: point 6 becomes concrete.

Careful: it changes how Android encrypts new files. To be evaluated together with the "final" build with a wipe, not halfway.

### 15. CS35L41 speaker amplifiers [V values, I effect]

- Same address, reset, interrupt and boost peak current (4100 mA) as Samsung.
- **Boost inductance and capacitor different from Samsung:**
  - the port sets 1000 nH and 15 µF;
  - Samsung doesn't write them in the DT, the tuning comes from the Cirrus DSP firmware.

  With wrong values the mainline driver picks unsuitable boost coefficients.
- **No speaker protection:** Samsung loads the DSP firmware with protection (speaker temperature and excursion), the port doesn't.
- **Risk:** at high volume for a long time, the speakers aren't protected.

**To do:** read the boost registers from the amplifier. Derive inductance and capacitor from the Samsung firmware (`/vendor/firmware`) or from the schematic, if found.

Hypothesis to keep in mind [I]: two amplifiers with a 4.1 A peak each draw a lot of current from the battery. A voltage drop can trip a PMIC fault, but there's no evidence it relates to the power-off.

### 16. Voltage regulators [V]

- All voltages match Samsung.
- PM660L L4 runs at 2.944–2.96 V instead of a fixed 2.96 V: irrelevant.
- **Only difference:** Samsung keeps PM660 L1 always on (1.2 V, `pm-common.dtsi`), the port doesn't. Here only the display and camera use it, so it turns off with the screen off.
  - It has worked for weeks, so probably harmless [I].
  - To keep in mind if problems appear when the screen turns back on.

### 17. Wi-Fi [V]

Rails and voltages match Samsung's `icnss`. No relevant difference.

### Not covered

- **Touch and display:** panel and touch are driven by klarnet's drivers with sequences copied from stock. I didn't compare the power-on timings one by one.
- **During this pass** the build VM stopped responding, so some checks on the mainline source (CS35L41 DSP firmware) remain to be done.

## Third pass: checks on the tablet (2026-12-11, kernel #13, 7 h 41 min uptime)

Reads only: dmesg, sysfs/debugfs and `i2cget` on single charger registers. No writes.

### 18. NEW, the most serious: the battery is charged to 4.35 V instead of 4.22 V [V]

- `i2cget -f -y 0 0x49 0x12` = `0x64`. BATREG (bits 5:0) = 0x24, which by the stock formula (`(offset - 2) * 10 + 4010`, sm5705_charger.c:130) is **4350 mV**.
- **Samsung:** charges to **4220 mV**, then 4190 mV after 70 cycles and 4160 mV after 140 (`battery,age_data`). Recharge restarts at 4120 mV.
- **Port:** the driver never writes BATREG, so the chip's reset value stays, and every charge goes 130 mV above the Samsung limit.
- **Consequences:**
  - faster battery wear and swelling risk, especially when hot (see point 1);
  - the displayed percentage is wrong, because the fuel gauge expects "full" at 4.22 V.

**Fix (point 2):** write BATREG 4220 mV in probe and at every plug-in, like stock.

### 19. The other charger registers [V]

| Register | Value | Compared to stock |
|---|---|---|
| AUTOSTOP | 1 | same |
| Top-off timer | 45 min | same |
| AICL | on, 4.5 V threshold | same |
| OVPSEL | 1 | same |
| Top-off current | 350 mA | stock 300 mA, minor |
| IQ3 boost limit | 2.0 A | stock 3.5 A: affects only flashlight and OTG |

So point 2 boils down to BATREG, plus top-off and IQ3 to align with stock.

### 20. NEW: on battery the tablet never suspends after unplugging the cable from the PC [V]

- Last night, from 00:41 to about 07:50, the tablet stayed on battery and never suspended:
  - no `PM: suspend entry` in dmesg before re-plugging;
  - continuous 35–45 mA draw, with the healthd log every 60 s;
  - battery dropped from 81 % to 78 %.
- **Cause:** the `usb_gadget_configured` wakeup source (patch 0103) stayed active for 27 643 s, i.e. from boot until re-plugging.
  - On unplug, `s2mm005-t545` sets the role `none`, but dwc3 goes back to the default "peripheral" role and the gadget stays `CONFIGURED`.
  - Nobody tells the gadget that VBUS is gone, so patch 0103 never releases the wakeup source.
- **Fix:** on unplug, `s2mm005-t545` (or dwc3's `USB_ROLE_NONE` branch, only for gtactivexl) calls `usb_udc_vbus_handler(gadget, false)`. The gadget disconnects, the state leaves CONFIGURED and 0103 releases the wakeup source.
- **To check after the fix:** that `PM: suspend entry (s2idle)` appears with the cable unplugged and that idle draw drops.

### 21. Earlier points scaled down or confirmed [V]

- **Point 3 (battery temperature):** the fuel gauge gives 27.9 °C while charging, with the SoC at 25 °C. Overnight it dropped to 20 °C together with the room: credible values for the battery. Whether it is the thermistor or the chip stays [I], but it's not urgent.
- **Point 5 (hung task):** already neutralized. Android (`llkd`, `khungtask.enable=false`) sets `hung_task_panic=0` and the timeout to 0 [V]. `softlockup_panic=1` remains, the normal debug behavior. No action.
- **Point 10 (LMh):** active, `lmh-irq` registered and never fired [V].
- **Point 12 (eMMC):** HS400 at 192 MHz, no `mmc0` errors in 7.7 hours. The DDR tuning stays a difference from Samsung, but without symptoms: low priority.
- **Point 13 (CQE):** confirmed off (caps2 `0x28020`, without `MMC_CAP2_CQE`).
- **Point 15 (amplifiers):** the boost registers (peak `0x42` = 4.1 A, coefficients `0x2424`) match the port's DT values. There is no Cirrus firmware on the tablet. The Samsung values must be looked for in the stock `vendor.img`.
- **Temperatures:** CPU and GPU zones with 85/95 °C thresholds. The Thermal HAL reports "skin" equal to the battery, because there is no skin sensor (point 4).

### 22. Minor [V]

- **`qcom_stats` doesn't start** (`-EBUSY` on `0xc3f0000`): the region is already taken. Without sleep statistics deep suspend can't be measured. The `sram@c3f0000` node overlaps another one: to be fixed together with the DTB work (point 4).
- **KASLR disabled** ("lack of seed"): the bootloader doesn't pass the seed. Security only, no practical effect.
- **Harmless boot errors:** `DSI PLL lock failed` once at 0.9 s during the hand-over from the splash, and GPU and ADSP firmware loaded at the second attempt.

## Fourth pass: performance, power, memory and minor drivers (2026-12-11, on the tablet)

### 23. Real-time threads push the CPU to the maximum [V]

- `/proc/sys/kernel/sched_util_clamp_min_rt_default` is 1024, the Linux default. So every RT thread (audio, parts of SurfaceFlinger) asks for the maximum frequency every time it runs.
- Pixels set it to zero in their init.

**Fix (ROM, init rc):** `write /proc/sys/kernel/sched_util_clamp_min_rt_default 0`. Expected effect: less power with audio and animations. No known risk.

### 24. `/data` with `fsync_mode=nobarrier` [V]

- In `fstab.qcom` (ROM), `fsync` doesn't force a flush of the eMMC cache.
- Samsung stock uses it too [D: typical Samsung fstabs], so it's not a porting mistake.
- But a sudden power-off from a PMIC fault already happened. With `nobarrier` a power loss can lose data apps just "saved".

**Proposal:** remove `fsync_mode=nobarrier`. The cost is a bit of speed on writes with fsync. No wipe needed.

### 25. `/metadata` is a tmpfs [V]

There's no metadata partition, so no metadata encryption and no f2fs checkpoint (update rollback). To be decided together with the "final" build with wipe and own keys, like points 13 and 14.

### 26. Checked and fine [V]

- **CPU frequencies:** the little cluster doesn't go below 748.8 MHz and the big one below 825.6 MHz. The Energy Model marks 300/576 and 300/652.8 MHz as "inefficient": same voltage, so it's better to finish sooner and sleep. Intended mainline behavior, not a bug.
- **GPU:** 180–430 MHz with `simple_ondemand`, idle at 180 MHz.
- **Interrupts with the screen off:** about 110 per second in total, no storm.
- **Idle states:** the CPU cluster is off 82 % of the time (`power-domain-cluster` S0). No deferred devices (`devices_deferred` empty).
- **Wi-Fi:** power save on, `qpower` at the firmware default.
- **RAM and memory:** 1.8 GB lz4 zram (about 3:1 ratio), MGLRU on, swappiness 100 (Android), memory and I/O pressure at zero, eMMC with `mq-deadline`.
- **Sensors:** accelerometer, gyroscope, magnetometer, light/proximity and pressure work through the ADSP.
- **Inputs:** touch, pen, keys and headphone jack are registered.

### 27. Minor [V]

- **SAR sensors (SX9360, bus `i2c-gpio-sar0/1`) without a driver.** They reduce radio power when a body is close. Today there's no SIM or RIL, so they don't matter. They become mandatory if LTE is enabled.
- **`sram@c3f0000` (rpmh-stats) without a driver:** the same problem as point 22.

### Not covered

Touch and display work, but I didn't compare their power-on sequences with stock line by line. Low priority until they cause problems.

## Fifth pass: PMIC, display and touch (2026-12-11, on the tablet)

### 28. Backlight above the Samsung maximum [V]

**Samsung** (`dsi_panel_HX8279_TV101WUM_WUXGA_video.dtsi`, `candela_map_table_revA`, `tft_pwm_tx_cmds`):
- The scale is 0–306 and goes through a table before reaching the panel's PWM register `0xB8`.
- Level 252 (normal maximum) maps to PWM 199. Level 296 (outdoor mode, above 255) maps to PWM 224, and 306 to about 232.
- So **Samsung never writes 255**.

**Port** (`panel-t545-hx8279.c`):
- `max_brightness = 255` and the value is written as is into `0xB8`.
- At maximum the LED gets PWM 255: about +28 % over the stock normal maximum and above the "outdoor" maximum too.
- **Consequences:** more power and heat at maximum brightness, and more stress on the LEDs.

**Fix:** in the driver, convert with the Samsung table, which is almost linear (`pwm ≈ level × 0.79`). Alternatively cap at 232.

### 29. Panel voltages (ISL98608) [V]

- Stock writes `0x06=0x08` (VBST), `0x08=0x08` (VN −5.8 V) and `0x09=0x08` (VP +5.8 V) before every power-on.
- On the tablet, read via `i2cget` on bus 2 with the screen off: `0x06/0x08/0x09` = `0x08`, the same values.
- The registers persist with EN low, so there's no need to rewrite them. No action.

### 30. Panel timings [V]

- Porches, sync pulses and 60 Hz are identical to stock: h 111/10/40, v 16/4/18, clock 159.9 MHz.
- Power-on sequence:
  - stock: reset `<1 10>`, LP11 before init, ISL enabled 10 ms before reset;
  - port: ISL 7 ms after VDD, 10 ms, then reset 10 ms + 20 ms.

  Compatible with stock.

### 31. PMIC power-on and reset (PON registers) [V]

Read via regmap debugfs. The values are those set by the Samsung bootloader, and equivalent to stock.

| Setting | PM660 (SID0) | PM660L (SID2) |
|---|---|---|
| Reset with power key or volume down alone | off | off |
| Power + volume down | shutdown after about 6.7 + 2 s; S3 on KPDPWR AND RESIN | — |
| PS_HOLD | warm reset, enabled | shutdown, not enabled (follows PM660) |
| SMPL (restart after a momentary drop) | on | off, normal for the secondary |
| Temperature alarm (`0x2400`) | on in hardware | on in hardware |

The temperature alarm is on in hardware but Linux doesn't read it (point 4).

The block that gave `GP_FAULT1` can't be identified. PM660L regulators aren't readable from Linux, because AOP/RPMh owns them. A new episode with kernel #14 is needed.

### 32. Touch [V working]

FTS1BA90 is fine. avdd rail 3.0–3.3 V and dvdd 1.8 V like stock, follows the panel. I found no controller tunings in the stock DT: the touch firmware holds them.

## Sixth pass: fuel gauge, t545 driver code, peripherals (2026-12-11)

### 33. Battery percentage: raw fuel gauge SOC [V code]

- **Port:** `sm5705-fg-t545` reports `SOC/10` as is. `CHARGE_FULL` is fixed at 7600 mAh and there's no `CHARGE_COUNTER` (Android shows "Charge counter: 0").
- **Samsung:** rescales the SOC (`capacity_max` 1000 with margin 70, `capacity_calculation_type` 0x1F). Uses 7040 mAh as full capacity, about 93 % of nominal, consistent with the 4.22 V limit.
- **Effects:**
  - with charging at 4.35 V (point 18) "100 %" comes late;
  - without a charge counter Android's battery-life estimates are less accurate.

**Fix, after point 18:**
- expose `CHARGE_COUNTER` (SOC × capacity);
- evaluate the Samsung rescaling, to be checked with a full charge at 4.22 V.

### 34. t545 driver code

I re-read `sm5705-chg-t545`, `sm5705-fg-t545`, `s2mm005-t545`, `t545-vibrator` and `t545-dltimer` in full.

**No programming errors found** (locking, exit paths, I2C errors) [V]:
- **Charger:** the periodic work is under a mutex, OTG turns off correctly and goes back to 5 V at shutdown.
- **PD and AFC:** follow stock step by step, with line references.
- **S2MM005:** the interrupt is a wakeup source (`power/wakeup` = enabled, GPIO 38). Plugging in the cable during suspend wakes the tablet and the charger updates the currents.
- **Vibrator:** same regulator as stock (PM660L L8).

**Design limits, not bugs:**
- The charger polls the state every 2 s instead of using its interrupt.
- The protections of points 1 and 18 are missing.

### 35. Book cover: the Hall sensor isn't handled [V]

- **Stock:** the `hall` node uses TLMM 124, code 21 (SW_LID), to turn the screen on and off when closing the cover. There's also a `certify_hall`.
- **The port's DT has neither.** With a book cover the screen doesn't react.

**Fix:** a DT change (`gpio-keys` with `EV_SW`/`SW_LID`), to be done together with point 4.

### 36. Amplifiers: noise gate off [V]

- **Stock:** hardware noise gate on (`hw-noise-gate-select 0x3F`, delay 2, threshold 6), plus the DSP one.
- **Port:** `SpkL/SpkR HW Noise Gate Enable` = 0.
- **Effect:** possible hiss at rest and a bit of power. Can be enabled from the audio HAL (mixer_paths) without touching the kernel.

### 37. Peripherals checked and working [V]

Bluetooth on, NFC `mState=on`, fingerprint (HAL without crashes), two cameras (front and back), GPS (`vendor.gnss-t545`, gps provider active), sound card and amplifier mixer.

## Seventh pass: clock, reserved memory, security, patches, Android thermal (2026-12-11)

### 38. The hardware clock says 1971 [V]

- `rtc-pm8xxx` reads `1971-08-29`, and the `/dev` nodes are created with that date.
- The PM660 RTC isn't writable from Linux, and the port doesn't have the saved offset that stock (`time_daemon`) and mainline kernels (`nvmem` offset) use.
- **Effect:** at every boot the tablet starts with the wrong date until it connects to the internet (no SIM). Certificate or sync errors can appear in the first seconds, and file dates are wrong.

**Fix:** a small ROM service that saves the offset between the RTC and real time and reapplies it at boot. Alternatively the `nvmem` offset of `rtc-pm8xxx` (DT, together with point 4).

### 39. Wake-ups from suspend: not verifiable today [I]

- `alarmtimer` and the `pm8xxx_rtc_alarm` IRQ are registered, but the count is 0: the tablet never suspended (point 20).
- healthd logs "read wakealarm fd failed" every 10 minutes, but its updates arrive anyway.

**To check after fixing point 20:** that an Android alarm wakes the tablet from suspend.

### 40. Reserved memory [V]

- Reserved areas total 341 MB. MemTotal is 3.58 GB out of 4.
- **About 43 MB recoverable:**
  - `framebuffer-region` (35 MB, the Samsung splash, useless after DRM starts);
  - `cdsp` (8 MB, the CDSP isn't started).
- **To keep:** mpss, adsp, tz, qseecom and the Samsung areas (`tima-rkp`, `sec-debug`) the bootloader and hypervisor may use.
- Needs a DTB, so it goes with point 4. Small gain.

### 41. Security [V]

**Fine:**
- SELinux enforcing; in the latest logs only the standard AOSP denials (`isolated_app` → `content_capture`).
- `ro.adb.secure=1`, so adb requires the PC's authorization.
- Correct node permissions: `qseecom`, `goodix_fp`, `pn547` and `fastrpc` are accessible only to system, nfc and camera.
- `kptr_restrict=2`, ASLR 2.

**To fix in the final build:**
- `perf_event_paranoid` is -1, origin not found [I]. SELinux limits perf for apps anyway.
- `dmesg_restrict` is 0.
- `init.t545.debug.rc` forces adb (root) at boot.

### 42. Patches re-read in full [V]

| Patch | Outcome |
|---|---|
| klarnet 0003 (GPI DMA) | If a command gets no interrupt, it reads the state from the register and continues instead of returning `-EIO`. Works, but a real DMA failure would be hidden. `t545dbg` dumps (dev_err) remain, only on timeout. |
| klarnet 0007 (ashmem) | The shim answers ashmem ioctls on all shmem/tmpfs files, not only memfds. `GET_PROT_MASK` declares RWX. Harmless, like Android common's shim. |
| klarnet 0008 (msm_gem) | Correct cache cleaning on CACHED buffers. Performance cost only on those buffers. |
| klarnet 0013 (fastrpc) | Fixes the double send during suspend. A normal signal still interrupts the wait and can repeat the DSP call (rare case). |
| klarnet 0018 (audio) | Prefill and XRUN correct. |
| klarnet 0020 (GPU) | Value consistent with SDM670. |
| This repo 0101–0106 | No problems. 0104 (LPM) wasn't the cause of the USB problem, but is harmless. |
| This repo 0202 | Aligned with stock. |

### 43. Android thermal [V]

The t545 thermal HAL exposes CPU, GPU, battery and "skin" (= battery):
- CPU/GPU thresholds: 70, 80, 88, 95, 105 and 115 °C;
- battery thresholds: 42, 45, 48, 52, 56 and 60 °C;
- at the shutdown threshold (battery at 60 °C) Android powers the tablet off.

A good last-resort protection. It doesn't replace point 1: charging continues even with the screen off and below 60 °C.

## Conclusion: complete list, by priority

### A. Next build (code and init, no DTB, no wipe)

1. **Charge voltage 4.22 V** (BATREG), plus top-off 300 mA and IQ3 3.5 A like stock (points 18, 19). Battery safety.
2. **Suspend with the cable unplugged:** on unplug, `usb_udc_vbus_handler(gadget, false)` (point 20). Battery life.
3. **Thermal protection while charging:** stop above 50 °C and below 0 °C, reduced current above 41 °C and below 15 °C, HEALTH OVERHEAT/COLD (point 1).
4. **Maximum brightness like Samsung:** PWM table, 255 → about 201 (point 28).
5. **Time at boot:** service that saves and reapplies the RTC offset (point 38).
6. `sched_util_clamp_min_rt_default 0` (point 23).
7. Remove `fsync_mode=nobarrier` from `/data` (point 24).
8. `CHARGE_COUNTER` in the fuel gauge (point 33).
9. Amplifier noise gate (point 36).
10. Kernel config: `THERMAL_EMERGENCY_POWEROFF_DELAY_MS`, `HARDENED_USERCOPY`, `INIT_ON_ALLOC` (points 7, 8).
11. Already ready: kernel #14 (power-off log), rotatable lock screen, At a Glance.

| # | Where | What |
|---|---|---|
| 1, 3 | kernel `0107-power-sm5705-chg-t545-stock-init-and-temperature.patch` | Init like `sm5705_charger_initialize`: BATREG 4.22 V (0x12 = 0x57), top-off 300 mA, 45 min timer with auto-stop, AICL 4.5 V, IQ3 3.5 A, OVPSEL. Temperature with the stock thresholds: charging off at ≥ 50 °C until ≤ 45 °C and at ≤ 0 °C until ≥ 5 °C; swelling at ≥ 41 °C (until ≤ 39) and < 15 °C (until ≥ 20) with 4.05 V and 1575/1050 mA. Charging disabled via nCHGEN (gpio134, taken in code with a lookup table because the release DTB doesn't describe it; if missing, SUSPEND mode). End of charge from the TOPOFF/DONE bits, with the gauge SOC in the log for calibration. |
| 3, 8 | kernel `0108-power-sm5705-fg-t545-health-status-charge-counter.patch` | `HEALTH` OVERHEAT/COLD with the stock thresholds, `STATUS` FULL or NOT_CHARGING from the charger, `CHARGE_COUNTER`. |
| 2 | kernel `0109-usb-dwc3-t545-vbus-off-on-detach.patch` | Role `none` with dwc3 already peripheral → `usb_udc_vbus_handler(gadget, false)`; role `device` → `true`. |
| 4 | kernel `0110-drm-panel-t545-hx8279-samsung-pwm-table.patch` | `candela_map_table_revA` table: level 255 → PWM 202, 128 → 78. |
| 10 | `scripts/orb/build-kernel-a17.sh` | `THERMAL_EMERGENCY_POWEROFF_DELAY_MS=5000`; `HARDENED_USERCOPY`, `INIT_ON_ALLOC_DEFAULT_ON` only with `T545_HARDENING=1` (see below). |
| 5 | ROM: `t545-rtc.sh`, `init.t545.custom.rc`, `sepolicy-custom/` | Every 30 min saves "system time − RTC" to `/data/vendor/t545/rtc_offset` (only if the time is plausible, after Nov 2023) and at boot (`post-fs-data`) moves the clock forward to RTC + offset. SELinux domain `t545_rtc` with only `sys_time`. |
| 6 | ROM: `init.t545.custom.system_ext.rc` | `sched_util_clamp_min_rt_default 0` from the `init` domain (AOSP doesn't let `vendor_init` write `proc_sched`). |
| 7, 9 | ROM: `prepare-los24.sh` | `sed` on `fstab.qcom` (drops `fsync_mode=nobarrier`) and on `t545-setup.sh adsp` (noise gate 63/2/6 on SpkL and SpkR). Tested twice with GNU sed on a copy: idempotent, `sh -n` OK. |

#### Group A status

**Kernel #15 (2026-12-11) [V]: doesn't boot.** The stub showed the tail of the first boot's log: fatal ADSP crash
at 7.67 s (`qcom_q6v5_pas 62400000.remoteproc: fatal error received`), then a reset without a visible panic; at the
second attempt a black screen (the Download mode of `t545-dltimer`'s boot-loop guard). Back to kernel #14.
Suspects [I]: `HARDENED_USERCOPY` or `INIT_ON_ALLOC_DEFAULT_ON` (the only changes touching every driver; #15 also had an
`image_size` exactly equal to the release limit). Cause not isolated.

**Kernel #15b (2026-12-11) [V]: boots.** Same patches 0107–0110 without the two options (now only with
`T545_HARDENING=1`). ADSP and modem running, 29 sensors, no crashes. Charger at init: `CHGCNTL4 57` (4.22 V, auto-stop),
`CHGCNTL5 08` (300 mA), `CHGCNTL6 0a` (IQ3 3.5 A), nCHGEN gpio134 taken. Battery: `health` Good, `charge_counter` reported.

**Point 20 fixed [V] (2026-12-11, #15b):** cable unplugged at 206 s (`device -> none`), first `PM: suspend entry (s2idle)`
44 s later; in ~22 min of uptime only ~270 s awake, 28 successful suspends and 0 failed. `usb_gadget_configured`
no longer keeps the system awake after unplugging. Minor: on resume `s2mm005-t545: interrupt clear failed` twice, the
attach works anyway [I: I2C not yet ready right after resume].

**ROM with group A (2026-12-12, `24.0-20261212-UNOFFICIAL`, diagnostic build, kernel #15b) [V]:**
`sched_util_clamp_min_rt_default` 0; `/data` mounted with `barrier` and `fsync_mode=posix`; amplifier noise gate
SpkL/SpkR at 63/2/6; `vendor.t545_rtc_restore` run at `post-fs-data`, `vendor.t545_rtc` running; no `avc: denied`
for `t545_rtc`; SELinux enforcing; 17 Pixel features. Pre-existing, from the port [I]: 42 `avc: denied`
`dac_override`/`dac_read_search` from `t545_setup` (the `rm` calls in klarnet2009's `t545-setup.sh` on files of other users).

The build had stopped twice without messages: the PC's C: drive was full because of three orphaned 78 GB WSL `swap.vhdx`
files left in `%LOCALAPPDATA%\Temp` by earlier unclean shutdowns. Deleted, and `swapfile=` pinned in `.wslconfig`.

**Time without network (2026-12-12) [V]: wasn't working.** Airplane mode + reboot: tablet 19.5 min behind.
`vendor.t545_rtc_restore` exited with status 1: toybox `date -D %s N` converts (`-d`) but as a SET gives `bad date`;
`date -s @N` is needed. The wrong time came from system_server, which at ~20 s raises the clock to the time detector's
lower bound (`mAutoSuggestionLowerBound` = mtime of `/system`, i.e. the end of the build). The save loop wrote
exactly that time right at boot_completed, so the saved offset was already wrong. Fixed in `t545-rtc.sh`:
`date -s "@$t"`, `exit 0`, first save after 10 min.

**Wallpaper & style (2026-12-12) [V]:** the Pixel picker (`com.google.android.apps.wallpaper`) works. Home: Wallpapers,
Colors (wallpaper colors + "Other colors", dark theme), Color contrast, Icons (Default/Minimal style, Shape,
Labels). Lock screen: Clock (8 styles, Color, Size), Shortcuts, notifications, more settings. Minor:
in Icons > Style the preview is a black circle instead of sample icons. No grid option.
The At a Glance style isn't configurable on Pixel Launcher: it only follows the theme colors.

**LineageOS Updater app removed:** `prepare-los24.sh` removes `Updater` from the `PRODUCT_PACKAGES`
of `vendor/lineage/config/*.mk` (unofficial build, no OTA server; updates go through Odin). Tested in a VM on sample
files: idempotent.

**Evening build of 2026-12-12 (`ro.build.date` 18:58, group A + fixes) [V]:** `org.lineageos.updater` absent;
`vendor.t545_rtc_restore` exit 0. **Time without network fixed:** airplane mode + reboot,
tablet 2 s behind the Mac, `mLastAutoSystemClockTimeSet=null` (no time from the network). On the lock screen Lineage
warns "This build was signed with public keys" (AOSP test keys).

**Weather in At a Glance: first attempts (2026-12-12/13) [V].** At a Glance shows the date, ASI's Smartspace service runs,
the Google app has location and a Google account is present. The Google app generates the weather card
(`weather card has been populated from the upstream`) but doesn't send it to ASI: `Weather is disabled in TNG via
ProactiveDataList producer`, `Weather Smartspace TNG not enabled`, `Failed to send Smartspace card update to AiAi`.
A first patch giving only the Google app a Pixel Tablet identity (BRAND/MANUFACTURER/MODEL/DEVICE via reflection;
`Build.PRODUCT` can't be changed on ART) worked technically but didn't bring the weather back, even after clearing
the Google app's data.

**Weather in At a Glance: causes found (2026-12-13) [V], fix in the next build [I].** Live tests (bind mount
and `cmd pcc_sandbox`, undone by reboot):
1. The Tensor features (PIXEL_2021+) aren't involved: removed, same result [V].
2. Android 17 doesn't start ASI's Private Compute Core components: `ActivityManager: Denying process start for
   com.google.android.as with PCC UID 30165 as it is not an allowed package` [V]. Only holders of the
   SYSTEM_*_INTELLIGENCE roles or of `config_defaultOnDeviceIntelligenceService` are allowed (PccSandboxManagerInternal); in AOSP/Lineage
   the configs are empty, no holders. `cmd pcc_sandbox add-allowed-package com.google.android.as`: ASI starts with the
   PCC UID [V]. `cmd role add-role-holder` refused: SYSTEM_UI_INTELLIGENCE is `static`, only the config's package.
3. MindTheGapps' `google.xml` limits associations towards ASI to 11 packages, the Google app isn't one; with PCC an
   explicit association is needed (`isPccAssociationAllowedBySysConfigLocked`) [V from the code].
4. Even with 2 and 3 unblocked, the Google app immediately answers `AAOrchestrator: IllegalStateException: AiAi is not
   available` without trying to connect, and `Unable to retrieve flag snapshot ... using defaults` [V]: it decides based
   on flags it receives from the servers through Play services, which presents the tablet as a Samsung [I]. PixelOS
   (PropImitationHooks, branch sixteen) makes Play services look like a Pixel (main process Pixel Tablet, background
   processes Pixel 5a, `.unstable` excluded) and since commit 8eee4e2db36c stopped doing it for the Google app.

Next build: `overlay-custom/T545IntelligenceOverlay` (`config_systemUiIntelligence` = ASI, like on Pixels; gives ASI
the role's permissions), `configs/sysconfig/t545-asi-associations.xml` (Google app and Play services → ASI), patch
`0001-frameworks_base-gms-pixel-identity.diff` instead of the Google-app one (PixelOS values). Patch
applies and reverts cleanly on lineage-24.0; helper compiled.

### B. Checks after flashing

- With the cable unplugged `PM: suspend entry` appears and idle draw drops. An alarm wakes the tablet (point 39).
- Full charge: final voltage 4.22 V, consistent percentage (point 33).
- `dmesg | grep "t545 PMIC"` after every boot. If there's a new power-off, the cause (point 31).

### C. Separate DTB work (stub to regenerate with `groups.py`)

- PMIC ADC and thermal alarm, with battery, charger and skin thermal zones (point 4).
- Cover Hall sensor (point 35).
- `rpmh-stats` to measure deep suspend (point 22).
- Recovering about 43 MB of RAM (point 40).

### D. Final build (own keys and wipe)

- eMMC command queue and ICE hardware encryption (points 13, 14).
- `/metadata` partition (point 25).
- Cleanup of debug options, `dmesg_restrict`, `perf_event_paranoid`, removal of `init.t545.debug.rc` (points 8, 41).

### E. To dig into when needed

- eMMC DDR tuning: no errors today (point 12).
- Original amplifier boost values and speaker protection firmware from the stock `vendor.img` (point 15).
- SAR sensors, only if LTE is enabled (point 27).
- Origin of `GP_FAULT1` on PM660L, at the next episode (point 31).
