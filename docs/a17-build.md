# Android 17 build from source (started 2026-12-05)

Legend: **[V]** verified · **[D]** declared · **[I]** hypothesis.

## Sources ↔ release a17-n52r
| Item | Outcome |
|---|---|
| Kernel base | `gitlab.com/sdm670-mainline/linux` tag `sdm670-v6.19.10` = commit `f82d19cf0dc9`, the same that appears in the version string of the release kernel (`6.19.10-t545-poc-gf82d19cf0dc9-dirty`) [V] |
| Kernel config | `kernel/config/t545.config` **identical** to `/proc/config.gz` of the running kernel (0 differences in `CONFIG_` lines) [V] |
| Release compiler | Android clang 20 (r547379); this build uses Ubuntu's clang 18 [V] → binaries not identical, same functions [I] |
| Boot image | "stage-1" format: a stock-compatible `boot.img` containing a stub (128 KiB) that loads its own kernel + DTB + initramfs [V] |

## Boot image: files missing from the repository [V]
`boot/stage1/build_stage1_a17.sh` uses **unpublished** files:
`t545-usb.dtsi`, `t545-emmc.dtsi`, `t545-memory.dtsi`, `t545-disable.k.dtsi`, `t545-gcc-static.dtsi`,
`t545-mic.dtsi`, `t545-headset.dtsi`, `t545-misc.dtsi`, `t545-venus.dtsi`, `t545-otg.dtsi` (included by the DTS),
`stage0/stage0.ld`, `stage0/gen_font.py`, `stage0/ok_dtb0.dtb`, `stage0/cmdline_ok.txt`, busybox, the initramfs `km/`.

What can be rebuilt:
- `ok_dtb0.dtb` and `cmdline_ok.txt`: from the `boot.img` (stock or release) [V extracted].
- Board DTB and initramfs: extracted from the release `boot.img` (`firmware/a17-n52r/unpacked/`, git-ignored) [V].
- `stage0.ld`: to be rewritten (the stub must sit at the start of the payload) [I].
- `.dtsi` files: can be derived by decompiling the release DTB, but must be rewritten by hand [I].

## Security note [V]
The release initramfs contains `km/adb_keys` (a public adb key of the author), which an rc script would copy to
`/data/misc/adb/adb_keys`. On the test tablet that file contains **only the local key**: the author's key
is not active. The build from source removes it anyway.

## Kernel
Script: `scripts/orb/build-kernel-a17.sh` (OrbStack VM `t545-build`, clang 18, patches 0001-0024, 18 modules).
`debug-wifi` mode: adds only `ATH10K_DEBUGFS` (see below).

### Result (2026-12-05) [V]
- Patches 0001-0024 applied **without committing** (like the author) → version identical to the release:
  `6.19.10-t545-poc-gf82d19cf0dc9-dirty` (same module vermagic; `MODVERSIONS` and module signing disabled).
- `Image` + 18/18 out-of-tree modules built without errors with clang 18 (about 4 min the first time, 35 s after).
- Kbuild doesn't accept paths with spaces in `M=`: the modules are copied into the VM before building them.

## Test boot with a self-built kernel ("kernel swap") [V]
`scripts/a17_kernel_swap.py` replaces **only the kernel** in the release `boot.img`: stage-1 stub, board DTB,
initramfs and stock `dtb0` stay those of the release (so the missing files aren't needed).
- The stub has the offsets compiled in → the new `Image` must fit in the release's region (53 002 240 bytes)
  with `image_size` ≤ 54 919 168. It is padded with zeros.
- Self-test: putting back the release kernel gives a byte-for-byte identical payload.
- AOSP `mkbootimg` with the parameters of the author's script rebuilds the release `boot.img` identical
  except for the 20 bytes of the SHA-1 `id` (not checked by the unlocked bootloader) [V].
- Wi-Fi debug kernel: with `ATH10K_DEBUG` + cfg80211/mac80211 debugfs it was 129 KiB too big. Removing `IKCONFIG`
  **doesn't work** [V, Flash 5 of 2026-12-05]: Android 17 hangs at boot, `system_server` exits with
  `Kernel configs could not be fetched. b/151092221` (the VINTF check reads `/proc/config.gz`). The tablet stays on the logo.
  Solution: only `ATH10K_DEBUGFS`, `IKCONFIG` enabled → 53 000 704 bytes, fits (`AP_A17_boot_wifidebug2.tar`).

| File (`firmware/odin-flash5/`) | Contents |
|---|---|
| `AP_A17_boot_nostrokernel.tar` | release boot with the self-built kernel, same config |
| `AP_A17_boot_wifidebug2.tar` | same + ath10k debugfs (the first `wifidebug` without IKCONFIG doesn't boot) |
| `AP_A17_boot_release.tar` | original release boot (way back) |

Risks: only the `boot` partition; `/data` and system intact. If it doesn't boot, after 3 attempts the release enters
emergency mode (black screen) → Download mode (Vol Down + Vol Up 60-90 s) → `AP_A17_boot_release.tar`.

## Next: LineageOS 24 on the Windows PC (WSL2) [I]
Needed for: Google apps (MindTheGapps `cinnamonbun`), own signing keys, removing the author's `adb_keys`, sepolicy fixes.
1. WSL2 Ubuntu 24.04, virtual disk on the 1 TB SSD (≥ 400 GB free), `.wslconfig` with ~24 GB RAM + 32 GB swap.
2. `repo init` LineageOS 24 + `repo sync` (~150 GB of sources, many hours of download).
3. Device tree and patches from `android/a17/`, MindTheGapps in `vendor/gapps`, blobs extracted from the tablet.
4. Mesa 26.2.5 and libcamera v0.7.2 (recipes in `build-recipes/`); keys in `vendor/lineage-priv/keys/` (never in git).
5. `m systemimage vendorimage` → AP tar with the "kernel swap" `boot` while the stage-1 files are missing.

## LineageOS 24 preparation (2026-12-05)
- WSL2 on the PC: Ubuntu 24.04, 16 CPUs, 22 GB RAM + 32 GB swap, virtual disk on C: (SSD).
  `lineage-24.0` source download started with `scripts/wsl/setup-los24.sh` [V].
- Vendor files (`vendor/samsung/gtactivexl`): `scripts/a17_populate_vendor.py` reads `device.mk` and copies the files from the
  release vendor (extracted with `fsck.erofs`), the 18 `.ko` from the kernel build. Step 1: 41 copies + 5 folders,
  85 files, none missing [V]. The `find-copy-subdir-files` folders (camera/sensors/fingerprint) use assumed lists [I]:
  after the first build `vendor-files.txt` is compared with the release vendor (step 2).
  Mesa, libcamera, rmtfs/tqftpserv/hexagonrpcd are for now the **release prebuilts** [D], to be rebuilt later.
- `scripts/wsl/prepare-los24.sh`: device tree + patches (port commit pinned `f2c65235a45a`), removes the author's
  `adb_keys`, adds MindTheGapps `cinnamonbun` (`vendor/gapps/arm64/arm64-vendor.mk`; APKs inside the repo).
- `scripts/wsl/build-los24.sh`: `T545_RELEASE=true`, `userdebug`, `m systemimage vendorimage`, AP tar with the
  "kernel swap" boot. First step with **test-keys**; own release keys (APEX ones included) later.

### Kernel with Wi-Fi driver logs (2026-12-05)
`EXTRA_CFG='-e ATH10K_DEBUG -d NFS_FS -d HIBERNATION' build-kernel-a17.sh <repo> debug-wifi`: NFS and hibernation
(useless on Android) removed to make room. Image 50 846 208 B (region 53 002 240), IKCONFIG kept.
Boot = `a17_kernel_swap.py` with `payload-bdf.bin` → `AP_A17_boot_wifilog.tar` (sha256 `9815c772…`).
Logs enabled at runtime: `echo <mask> > /sys/module/ath10k_core/parameters/debug_mask` (dmesg, debug level).

## First own build: boot stuck on the logo, missing vendor blobs (2026-12-06)

- Symptom [V]: LineageOS logo for over 20 minutes. With the diagnostic build (`T545_DEBUG=1`) adb works and the crash buffer
  shows `android.hardware.gatekeeper-service.t545` crashing every 5 s with `Check failed: gatekeeper->init()`.
- Cause [V]: `a17_populate_vendor.py` (step 1) listed only 3 files for `fp/lib64`; `hw/gatekeeper.mdfpp.so` was missing.
  The step 2 comparison (extracted release vendor vs the build's `vendor-files.txt`) gives 15 missing blobs:
  - gatekeeper/fingerprint: `hw/gatekeeper.mdfpp.so`, `libcrv300.so`, `libbauthserver.so`, `libbauthtzcommon.so`,
    `libsynaFpSensorTestNwd.so`, `libegis_fp_normal_sensor_test.so`, `libqfp_sensortest.so`;
  - sensors (dependencies of `sensors.ssc.so`): `libssc.so`, `libssc_default_listener.so`, `libqmi_cci.so`,
    `libqmi_common_so.so`, `libqmi_encdec.so`, `libdiag.so`, `libsdsprpc.so`, `vendor.qti.hardware.dsp@1.0.so`.
  The other 3 files of the difference (`etc/boringssl_self_test.{no_zygote,zygote32}.rc`, `firmware_mnt/image`) are
  symlinks, not counted by `vendor-files.txt` (`find -type f`).
- Fix: `SUBDIRS` lists updated in the script.
- Result [V] (2026-12-07, diagnostic build with the 15 blobs): `sys.boot_completed=1` in about 1 minute, empty crash buffer,
  gatekeeper/keymint/fingerprint/sensors/GNSS/NFC/camera/audio/wpa_supplicant running, 15 sensors registered
  (accelerometer, gyroscope, magnetometer, light, proximity, pressure, Qualcomm virtual ones). GMS, GSF and Play Store installed.
  SELinux enforcing, verified boot orange (unlocked bootloader).

## Pixel style from PixelOS, without GMS (2026-12-07)
Source: PixelOS repositories on GitLab (`PixelOS-AOSP/proprietary_vendor_pixel_{gsans,sounds,launcher}`, branch `seventeen`).
`prepare-los24.sh` downloads them into `vendor/pixel/` at pinned commits; `device/samsung/gtactivexl/t545-pixel.mk` picks the pieces.
- Commits: gsans `704c1ad8`, sounds `7e322bfc`, launcher `67ed56a4` [V].
- Google Sans font: `fonts_customization.xml`, the fonts on `product` and a `config_*FontFamily` overlay [V read].
- Pixel sounds: default ringtones, notifications and alarms, plus the Google ringtone picker (`SoundPickerPrebuilt`, non-privileged app) [V read].
- Pixel Launcher tablet version (`NexusLauncherReleaseTablet`): replaces Trebuchet and also becomes the Recents screen (overlay `config_recentsComponentName`) [V read].
  - The file claims to be extracted from the OTA `rango-ota-cp2a.260605.012` (Pixel Tablet) [D]; the same cp2a version as the base.
  - The file's sha1 matches the one pinned in `proprietary-files_tablet.txt` [V].
  - Certificate `O=Google Inc., CN=nexuslauncher`, sha256 `a86bdb05…a574d0` [V read from the APK].
- Excluded:
  - the Weather app at first, because it is privileged and had no permission list (added later, see below);
  - PixelOS's `*.mk` products, because they require `WITH_GMS=true`.
- Launcher privileged permissions: the launcher repo's list is incomplete compared to the requested permissions.
  - The full list Google installs is used instead on Pixels (`privapp-permissions-google-se.xml` from the gms-17 repo), copied into `configs/permissions/`.
  - With privileged-permission enforcement, a missing permission blocks boot [I].
- **Fix 2026-12-09 [V]:** the first build failed with `overriding commands for target .../product/etc/fonts_customization.xml`.
  - LineageOS 24 already installs that file (soong module) and already has Google Sans Flex: the overlay `org.lineageos.overlay.font.googlesansflex` is active on the tablet.
  - So gsans was dropped.
  - Of the sounds only ringtones, notifications and alarms are kept: the `media/audio/ui` sounds have the same names as the AOSP ones and risk the same conflict [I].
- **Note [V]:** the previous build had completely ignored `t545-custom.mk`, because the `inherit-product` line was missing in `lineage_gtactivexl.mk`. Now `build-los24.sh` adds it.
- **Second fix 2026-12-09 [V]:** `gen_build_prop: found duplicate sysprop assignments` on `ro.config.ringtone`, `ro.config.notification_sound` and `ro.config.alarm_alert`.
  - LineageOS already sets them (Orion, Argon, Hassium), so the duplicates were removed.
  - The Pixel sounds stay installed and can be picked by hand.
- **Result on the tablet (2026-12-10) [V]:**
  - Pixel Launcher (`NexusLauncherActivity`) is the home screen and handles Recents (`config_recentsComponentName`).
  - Installed: Google SoundPicker, Pixel ringtones in `/product/media/audio`, keylayouts in `/vendor/usr/keylayout`, launcher privileged permission list.
  - No crashes and no privileged-permission errors at boot.

## Pixel style, part two: Wallpaper & style, clocks, At a Glance (2026-12-10)
- **"Wallpaper & style":** repo `themepicker` @ `28a194eb` [V].
  - Included: `WallpaperPickerGoogleRelease` (replaces Lineage's ThemePicker), `PixelThemesStub2025`, `PixelWallpapers2025` and the Framework/PixelLauncher/Settings overlays.
  - Excluded, because heavy or meant for Tensor chips: AI, emoji, live and Magic Portrait wallpapers, plus the SystemUI overlay pointing at Magic Portrait.
  - Dropped `PixelLauncherOverlay`: it sets Lineage's wallpaper picker, conflicting with the themepicker overlay.
- **Clocks:** repo `clocks` @ `ac4dbf81`, 7 SystemUI plugins signed with the build's platform key, plus `SystemUIResPixelClocks` (`config_pluginAllowlist`) [V read].
- **At a Glance:**
  - Android System Intelligence, `DevicePersonalizationAiAiPrebuiltPixel2025` from gms-17 @ `7feb3322`: Git LFS object `e3cc000b…`, 120 MB, downloaded by `pixel-los24.sh` with sha256 check [V].
  - Pixel Weather app from the launcher repo.
- **Signatures [V read from the APKs]:** all `O=Google Inc.` (ASI `CN=Android` `3af39ab9…`, Weather `7751c458…`, picker `CN=wallpaper_picker` `c991989a…`).
- **Privileged permissions:** Google's full lists, from the `privapp-permissions-google-{p,se}` xmls.
  - ASI has 36 permissions, Weather 3, picker 9, split by partition (product and system_ext).
  - ASI also asks for permissions outside the list (e.g. `DUMP`), like the launcher. The launcher starts anyway with enforcement on [V], so the risk is low [I].
- **Space:** the system partition is 4.6 GiB (`BOARD_SYSTEMIMAGE_PARTITION_SIZE`); the EROFS image currently takes 1.6 GiB. About 280 MB are added.

## Basic Google apps and density (2026-12-10)
- **Google apps instead of the LineageOS ones**, from the gms-17 repo @ `7feb3322`: regular files, not LFS, downloaded by `pixel-los24.sh` with pinned sha256 [V].
  - Calculator (`afc22ea6…`, cert `CN=calculator_google`): `overrides` ExactCalculator.
  - Clock (`71db2982…`, privileged, 3 permissions from `privapp-permissions-google-p.xml` plus notifications): `overrides` DeskClock.
  - Calendar (`251af16a…`): `overrides` Etar.
  - Google signatures [V]; they update from the Play Store.
- **Density:** `build-los24.sh` sets `ro.sf.lcd_density` (klarnet's 240) from `T545_DENSITY`. It also scales `lock_icon_padding` of the SystemUI overlay: 26 px at 240, 30 px at 280.
- **Pixel boot animation:** not in the PixelOS repositories. It is only in the Pixel factory images (product). A custom one replaces it (below).

## ROM build of 2026-12-10: contents and checks
- **Kernel:** `boot-a17-usbphy.img` (#13), with patches 0103 (USB keeps the tablet awake while connected), 0104 (gadget LPM off) and 0105 (board HS PHY tuning).
- **Pixel style:**
  - tablet launcher, sounds, Wallpaper & style, clocks, At a Glance (ASI + Weather);
  - Google Calculator, Clock and Calendar instead of ExactCalculator, DeskClock and Etar.
- **Density:** `T545_DENSITY=280`. The lock icon padding is scaled to 30 px.
- **Custom boot animation:**
  - original, generated by `scripts/bootanim/gen-bootanimation.py` (600x600, 60 fps, 138 frames, uncompressed zip); preview in `docs/bootanimation-preview.gif`;
  - LineageOS uses it instead of its own via `TARGET_BOOTANIMATION` (official variable, `prebuilt_file` of the `gen-bootanimation.zip` genrule): no duplicate target.
  - **If the build fails on `gen-bootanimation.zip`:** remove the `TARGET_BOOTANIMATION` line from `t545-pixel.mk` to go back to the Lineage animation.
- **New checks in `build-los24.sh`, before building:**
  - the boot.img exists and is an Android boot image;
  - the animation zip is valid and uncompressed;
  - `t545-custom.mk` is hooked exactly once;
  - density and padding were really applied.
- **Review [V]:**
  - no duplicate PRODUCT_COPY_FILES destinations and no duplicate packages in the custom .mk files;
  - TARGET_COPY_OUT_PRODUCT = system/product, so system and vendor are enough;
  - the overrides of the Google apps are the same as PixelOS's.
- **After flashing:** `adb shell wm density reset`, because the density forced by hand (280) is no longer needed.
