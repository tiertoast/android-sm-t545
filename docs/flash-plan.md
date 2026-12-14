# First flash plan

[V] Historical record of stock and GSI bring-up on 2026-12-04 and 2026-12-05. See [current state](current-state.md) for Android 17. Every step marked ⚡ writes to the tablet and must be explicitly confirmed in chat.
Legend: **[V]** verified · **[D]** documented by third parties · **[I]** hypothesis to be confirmed in the field.

## Facts behind the plan
- Firmware on the tablet = downloaded firmware: `T545XXS4CWJ1`, bootloader S4, rollback B4 [V].
- Download mode: OEM LOCK OFF (U), FRP OFF, no KG STATUS, WARRANTY VOID 0x0 [V].
- The stock `boot.img` has **ramdisk = 0 bytes**; `recovery.img` has a ramdisk (11.9 MB) [V, header analysis].
  → Magisk must be installed in **Recovery mode** (it boots with root only when entering with the recovery key combo).
- The stock AP also contains `persist.img.ext4.lz4` and `userdata.img.ext4.lz4` [V]: flashing the full AP
  **overwrites `persist`** (sensor/camera/Wi-Fi calibrations). That's why the first flash uses an AP *without* `persist`.
- Stock `vbmeta.img`: AVB, flags = 0 [V]. `scripts/vbmeta_disable.py` produces the flags = 3 version (1 byte changed) [V].
- Magisk: latest release **v31.1** (2026-10-25), github.com/topjohnwu/Magisk [V]. Official Samsung procedure:
  patch the whole AP, flash BL + patched AP + CP + **CSC** (not HOME_CSC), data wipe required [D: Magisk docs].
- The first unofficial flash sets **WARRANTY VOID to 0x1 permanently** [D]. Accepted: dedicated tablet.

---

## Phase 1: Root with Magisk (goal: backup of efs/persist)

### 1.1 Preparation (no writes to partitions): ✅ completed 2026-12-04
Result [V]: `firmware/patched/magisk_patched-31100_ExtLv.tar` (3.99 GB, sha256 `934a1114…1fd240c`, copy
verified against the checksum computed on the tablet). Contents: modified `boot.img`, `recovery.img`, `vbmeta.img`;
system, vendor, dtbo, meta-data unchanged; **no persist/userdata**.
- `recovery.img`: Magisk ramdisk (12.1 MB) + patched kernel.
- `boot.img`: still without ramdisk, patched kernel (Magisk removes the Samsung protections).
- `vbmeta.img`: flags = 3, **byte-for-byte identical** to the one produced by `scripts/vbmeta_disable.py` (sha256 `b3bb6f48…`).

1. On the Mac: download `Magisk-v31.1.apk` **only** from https://github.com/topjohnwu/Magisk/releases and install it:
   `adb install Magisk-v31.1.apk`
2. ✅ Stock AP without `persist` and `userdata` already prepared (`scripts/make-ap-nopersist.sh` → `firmware/patched/AP_nopersist.tar`):
   the resulting AP contains boot, recovery, system, vendor, dtbo, vbmeta, meta-data.
3. Copy it to the tablet **via adb, not MTP** (MTP corrupts large files):
   `adb push firmware/patched/AP_nopersist.tar /sdcard/Download/`
4. Magisk app → Install → **tick "Recovery Mode"** → "Select and Patch a File" → the AP.
5. Get the result back: `adb pull /sdcard/Download/magisk_patched-31100_XXXXX.tar firmware/patched/`
6. Check the contents of the patched tar on the Mac (`tar -tvf`): it must contain a modified `recovery.img` and `vbmeta.img`.

### 1.2 ⚡ Flash 1 (Windows, Odin 3.14)
- Odin options: Auto Reboot **on**, Re-Partition **off**, F. Reset Time **on**.
- Slots: **BL** = `BL_…CWJ1…`, **AP** = `magisk_patched….tar`, **CP** = `CP_…CWJ3…`, **CSC** = `CSC_OMC_OXM…` (not HOME_CSC).
- When the flash ends the tablet reboots: **immediately** hold **Power + Volume Up** until the logo [I: recovery
  combo of Samsung tablets without Bixby], then release. Android starts with Magisk active.
- First boot: minimal setup, no accounts. Re-enable USB debugging. Open Magisk → complete the setup
  (automatic reboot: again with Power + Volume Up).
- Without the key combo the tablet starts Android **without** root: normal with Magisk in recovery.

### 1.2-bis Result of Flash 1 [V, 2026-12-04]
- First Odin attempt: `FAIL` at `SetupConnection` → nothing written. Fixed with the **rear USB-C port of the
  motherboard** + Odin started **as administrator**. Second attempt: `PASS`.
- On first boot: loop logo → bootloader → logo, then stock recovery with "Can't load Android system"
  (`integrity_failed`). Fixed with a **Factory data reset** from recovery (the previous encrypted data was no longer
  readable). Then Android starts.
- `ro.boot.warranty_bit=1` (Knox tripped), `verifiedbootstate=orange`, kernel `4.9.227-23809241` patched by Magisk.
- Normal boot = **no root**. With Power + Volume Up released at the bootloader screen → Magisk 31.1 active.
- `su` from adb denied until Magisk → Settings → Superuser access is set to **"Apps and ADB"**
  and **Shell** is authorized. After that: `uid=0(root) … context=u:r:magisk:s0`.

### 1.3 Backup (read-only): ✅ completed
`firmware/backup-20261204-212426/`: 51 partitions + `efs-files.tar` (121 entries), 640 MB, `SHA256SUMS`.
Hash comparison backup ↔ live partition identical for efs, sec_efs, persist, modemst1, modemst2, fsg, param, steady [V].
`persist` is the **original** one (the flashed AP had no persist).

```bash
scripts/backup-partitions.sh
```
Copies all small partitions (efs, sec_efs, persist, modemst1/2, fsg, param, steady, boot, recovery, dtbo,
vbmeta, …) with SHA-256 into `firmware/backup-<date>/`. Make a **second copy** on a NAS/external disk.
The backup contains the IMEI and keys: never in the repository (already excluded by `.gitignore`).

**Exit from Phase 1:** backup verified in two places. From here the residual risk is only "reflash", not loss of unique data.

---

## Phase 2: First Android 16 boot (strategy A: GSI)

### 2.1 Preparation: ✅ completed 2026-12-05 (all on the Mac)
**Build environment:** OrbStack 2.2.5 + VM `t545-build` (Ubuntu 24.04 **arm64**, native build, 11 cores / 11 GB).
The source lives on the VM's ext4 disk (`~/t545/kernel`): the Mac's APFS disk is case-insensitive
and the kernel contains files that differ only by case (e.g. `xt_DSCP.c` / `xt_dscp.c`).

**Kernel** [V]: legacy 4.9 GSI kernel @ `a84d69af9`, built with `scripts/orb/build-kernel.sh`:
- Commit review: unmodified Samsung import; CRLF commit = line endings only (0 content lines differ);
  Makefile (direct clang); `cpuset_v2_mode` (4 lines); tooling; Android 16 BPF stub. Nothing suspicious.
- Toolchain: clang 18.1.3 Ubuntu, native aarch64 binutils, dtc 1.7.0 (the source's `tools/dtc` is an x86_64 binary),
  AOSP `mkbootimg.py`. Full build ~2 min 40 s; incremental ~20 s.
- `.config`: UH, UH_RKP, UH_LKM_BLOCK, SECURITY_DEFEX, FIVE, MODULE_SIG_FORCE **disabled**; BLK_CGROUP, CRYPTO_LZ4 enabled.
- Exact version **`4.9.227-23809241`** (vermagic `SMP preempt mod_unload modversions aarch64`): needed because the
  vendor loads `/vendor/lib/modules/qca_cld3_wlan.ko` (Wi-Fi). An empty `.scmversion` avoids the `+` suffix.
- Provenance check against the official Samsung tarball: **still to do** (needs
  `SM-T545_EUR_RR_Opensource.zip` from opensource.samsung.com, with login).
- `boot-permissive.img` (`androidboot.selinux=permissive`) and `boot-enforcing.img`: header identical to stock
  (verified with `mkboot.py`), 64 MiB.

**GSI** [V]: `aosp-arm64-ab-vanilla-16.0-20250625.img.xz` (ponces/treble_aosp), sha256 `f3abc15e…6c831` = GitHub digest.
`treble_arm64_bvN-userdebug 16 BP2A.250605.031.A3`, patch 2025-06-05, ext4 2.3 GiB (system partition 4.6 GiB).
`ro.debuggable=1`, `ro.adb.secure=0`, `persist.sys.usb.config=adb` → **adb active and unauthenticated already during boot**
(useful to read logcat even if the UI doesn't start). Converted to sparse `system.img.ext4` (round trip verified).

**File names** checked against the CSC's PIT `GTACTIVEXL_EUR_OPEN.pit`: `boot.img`, `vbmeta.img`, `system.img.ext4`,
`product.img.ext4`, `recovery.img`, `userdata.img.ext4` [V].

**Odin packages** in `firmware/odin-flash2/` (SHA256SUMS in the folder):
| File | Contents | Use |
|---|---|---|
| `AP_A16GSI_permissive.tar` | boot (permissive) + vbmeta flags=3 + GSI system | **Flash 2** |
| `AP_product_vuota.tar` | empty `product` ext4 (64 MB) | only if the GSI bootloops because of the Samsung apps/overlays in `product` |
| `AP_boot_enforcing.tar` | SELinux enforcing boot | enforcing test (Flash 3) |
| `AP_boot_permissive.tar` | permissive boot only (64 MiB) | quick way back from the enforcing test |

### 2.2 ⚡ Flash 2
1. Download mode; Odin as administrator, rear USB-C port. Only the **AP** slot = `AP_A16GSI_permissive.tar`.
   Re-Partition off. Auto Reboot on.
2. On reboot a pass through recovery is expected ("Can't load Android system", the current data belongs to
   Android 11): choose **Factory data reset**, then Reboot. If it doesn't appear: hold Power + Volume Up until recovery.
3. Boot **without key combos** (the Magisk recovery is no longer needed). First boot up to 10 minutes.
4. Connect to the Mac: `adb devices` should answer even during the animation → log collection.

### 2.3 Success criteria (in order)
1. The Samsung logo + unlocked-bootloader warning appear → the bootloader accepts boot and vbmeta.
2. `adb` answers during boot (even if the UI doesn't start) → `logcat` and `dmesg` get collected.
3. The Android 16 UI starts.
4. Hardware checklist: display, touch, Wi-Fi, audio, battery, sensors, cameras, BT → `docs/bringup-status.md`.

### 2.4 If it doesn't boot
- Bootloop before the animation → `AP_product_vuota.tar`, then factory reset.
- Any other block → restore: `firmware/odin-rescue/` (see the anti-bootloop procedure). The efs/persist backup exists.

---

## Android 17 [V]

The earlier GSI steps above document first bring-up. For the current AP archive
see [Build flow](current-state.md#build-flow-windows-pc-wsl2-ubuntu).
The archive contains boot, system and vendor. It has no userdata image.
[I] Boot and data compatibility of the new source build remain untested.

## Switching signing keys

[V] The installed December 12 build used public test keys. This repository
uses a **clean install** for the first switch to your private keys. It has
no in-place key migration step. The AP tar contains no userdata or recovery
image, so installing the AP alone does not clear old package identities.
[D] The [LineageOS changing-keys guide](https://wiki.lineageos.org/signing_builds/#changing-keys)
describes migration alternatives outside this workflow.

**Factory reset erases apps, accounts, settings and internal storage.**
[I] Owner procedure for the first private build only, pending validation
on this tablet. Do not proceed without verified backups.

1. Back up personal data off the tablet, verify you can restore it, and
   confirm you have account credentials and two-factor recovery methods.
   Back up the [WSL signing keys](current-state.md#create-and-back-up-signing-keys-once-in-wsl)
   separately. Keep the known-good AP and stock recovery plan available.
2. Check the completed private AP checksum and its three members. In Odin
   use the AP slot only. Keep Re-Partition off. Disable Auto Reboot so that
   the tablet does not start Android with the old data after PASS.
3. After PASS, keep USB connected. Leave Download mode with Volume Down
   and Power. As the screen goes dark, switch to Volume Up and Power to
   enter recovery. If recovery does not appear, stop and check the recovery
   path before proceeding. No userdata tar or partition commands are needed.
4. In recovery choose **Wipe data/factory reset**, confirm **Factory data
   reset**, then **Reboot system now**. [D] See [Samsung’s tablet reset guide](https://www.samsung.com/uk/support/mobile-devices/how-do-i-perform-factory-reset-on-my-mobile-device/).
   [V] A recovery reset worked during earlier bring-up (§1.2-bis).
5. [I] Complete setup, check the [signing results](signing.md#key-handling-and-offline-checks)
   and restore personal data. Do not restore an old system package database.
   Later updates signed with the same keys need no reset for signing alone.

## Anti-bootloop procedure (valid in every phase)
1. **Enter Download mode from any state** (even black screen or bootloop): USB cable connected to the PC,
   hold **Volume Down + Volume Up** for a long time (up to 60–90 s) without touching Power [D].
   Alternatively, during a reboot: Volume Down + Power ~7 s to power off/restart, then immediately Volume Down + Volume Up.
2. **Full stock restore** (Odin): BL + stock AP + CP + CSC (`CSC_OMC_OXM…`, data wipe).
   ⚠️ The stock AP overwrites `persist`: after a full stock restore, put back the backed-up `persist`
   (needs root) or use the AP without persist.
3. **Partial restore** (ROM doesn't boot but the rest is healthy): AP with only `boot.img` + `vbmeta.img` + stock `system`.
4. Leaving Download mode without flashing: Volume Down + side key > 7 s.
5. Never flash an empty vbmeta, never raw images into the slot of an `.img.ext4` (Download mode hangs) [D].
6. Never use Re-Partition / PIT files in Odin.

## Scripts
| Script | State |
|---|---|
| `scripts/diagnose.sh` | ✅ used |
| `scripts/vbmeta_disable.py` | ✅ tested on the stock vbmeta (offset 120: 0 → 3) |
| `scripts/backup-partitions.sh` | ✅ used after Phase 1 |
| `scripts/make-ap-nopersist.sh` | ✅ run: `firmware/patched/AP_nopersist.tar` (sha256 `359be74d…7809e`), without persist/userdata |
| `scripts/orb/build-kernel.sh` | ✅ kernel + boot.img build in the OrbStack VM on the Mac |

## Flash 3: SELinux enforcing test (prepared 2026-12-05)
- Only the `boot` partition: system, vendor and data stay intact, **no factory reset**.
- `AP_boot_enforcing.tar` (boot sha256 `47d4444b…`): same cmdline as permissive without `androidboot.selinux=permissive` [V].
- Odin: AP slot only, Auto Reboot on, Re-Partition off.
- Expected result: normal boot, `getenforce` = `Enforcing`; then collect denials and test the functions.
- If it doesn't boot (bootloop beyond ~5 min): Power+VolDown 7 s until it turns off, then Power+VolDown+VolUp with the cable
  connected → Download mode → `AP_boot_permissive.tar` (boot sha256 `988bf252…`).
