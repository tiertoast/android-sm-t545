# Current state (2026-12-18)

Legend: **[V]** verified on the tablet or by the stated offline check · **[I]** expected, not yet verified.

## Installed build (2026-12-18)

[V] Built entirely from this repository and flashed over the previous build without a wipe
(same private keys, data kept):
- system + vendor: LineageOS 24 (Android 17, `CP2A`), normal variant, commit `ceeeb3f` on the LineageOS
  sync of 2026-12-14 (no new sync: only translations and minor fixes upstream since), MindTheGapps
  `68db0aa`. Security patch 2026-12-01. Adds the Play services identity fix and T545SPen. AP sha256
  `ec8f5fbe…`. Build warnings were only javadoc links and `common.py` notes about partitions this
  device does not have.
- boot (since 2026-12-18 evening): the same boot rebuilt with KernelSU, sha256 `63560929…`, kernel #17 (see
  "Root" below). The previous boot `6d90a624…` stays the rollback (`firmware/per-pc/AP_A17_boot_own.tar`).
- boot `6d90a624…`: [built from source](boot-from-source.md), kernel #15b, 14-file ramdisk with
  the LineageOS `init_first_stage` (`308d7272…`, identical across both builds of the day), radio
  addresses derived at boot from the serial.
- adb checks: `release-keys`, SELinux enforcing, real serial, Bluetooth address equal to the derived
  one, no crashes at boot, 3 avc denials. Normal builds have `ro.debuggable=0`: no `adb root`.

### Root (KernelSU, 2026-12-18)

[V] Magisk cannot patch this boot: the ramdisk is built into the kernel and `/init` is our script (watchdog
feeder, MUIC fix, switch_root to the staged first-stage init). Magisk's patched image adds its own `/init` and
would bypass it (checked by extracting it; not flashed). Magisk was uninstalled and its files deleted.

[V] KernelSU v3.3.2 (`fdd2012b`) is built into the kernel instead: `T545_KSU=1` for `build-kernel-a17.sh` and
`build-boot-a17.sh` writes to `kernel/out/a17-ksu` and `boot-a17/own-ksu`, with `kernel/patches-ksu/0001`
(6.19.10 still has `unsigned long` flags in `shmem_file_setup`). Only `CONFIG_KSU=y` differs from the normal
config and the module vermagic is unchanged, so the installed vendor modules still match. The normal boot
rebuilt from scratch still gives `6d90a624…`. On the tablet: kernel log `welcome to KernelSU version 32767`,
the official manager (`KernelSU_v3.3.2_32767-release.apk`, GitHub digest checked) is crowned, `su` from adb
shell gives `uid=0 context=u:r:ksu:s0` with SELinux enforcing. **Rebuild boot with `T545_KSU=1` to keep root.**

[I] KernelSU keeps module config in `/metadata/ksu`, which is a RAM tmpfs here: KernelSU modules may not
survive a reboot. App root (allow list in `/data/adb/ksu`) is not affected.

### Features

| Area | State |
|---|---|
| Display, touch, S Pen, GPU (Vulkan), audio, cameras, sensors, Wi-Fi, BT, NFC, GPS, fingerprint | working [V] |
| S Pen | position, pressure, tilt, hover and eraser end [V]. Side button: `BTN_STYLUS` in hover and in contact, no bounce; Android receives it as `KEYCODE_STYLUS_BUTTON_PRIMARY` (WindowManager log, 2026-12-15) [V]. Settings > System > Buttons > S Pen button (`spen/`: screenshot, back, home, recents, notifications, assistant, play/pause; default leaves it to apps) works: with "Back" the key handler consumes the press and Settings goes back (2026-12-18) [V] |
| Charging | 4.22 V like Samsung, stock temperature thresholds, `CHARGE_COUNTER` [V] |
| Suspend | suspends (s2idle) with the cable unplugged; with a computer connected adb stays up [V] |
| USB transfers | full speed, large `adb pull` OK (QUSB2 PHY tuning) [V] |
| Fingerprint unlock | no more resets (shared SCM lock) [V] |
| Clock without network | restored from a saved RTC offset [V] |
| Pixel look | Pixel Launcher (tablet), Wallpaper & style, Pixel clocks and sounds, custom boot animation [V] |
| Google apps | Calculator, Clock, Calendar, Photos, Messages, Files, Contacts from `/system/product`, replacing the LineageOS ones; they update from the Play Store [V] |
| Android System Intelligence | Private Compute Services shipped as priv-app; Live Caption service bound [V] |
| At a Glance | date only; weather waits for Play services' flag sync [I], see below |
| LineageOS Updater | removed: unofficial build, updates via Odin [V] |
| SIM / LTE | untested |
| Slow Wi-Fi | only with one specific Wi-Fi 6 router; parked |

## Open items

- [V] **Play Integrity (2026-12-16):** basic, device and strong all fail (user's checker app) [V]. Verified boot state is
  `orange` and the build is an uncertified LineageOS userdebug [V]. PosteID asks Play for an express integrity token and its
  server rejects the device ("Errore all'avvio") [V]. Device/strong need hardware attestation with a locked bootloader, so they
  are out of reach without leaked keyboxes, which this project does not use. A basic-only fix would most likely not be enough
  for PosteID [I]. Not pursued for now.

- [I] **At a Glance weather.** After a day the flags arrived (`device_personalization_services`:
  601 entries, `EchoSmartspace__always_send_weather_to_home_screen=true`), but ASI's smartspace dump
  shows `AGSAsettingsRead=false` and "No AGSA Smartspace Cards": the Google app still sends nothing.
  [V] Cause found (2026-12-15): the Pixel identity patch never took effect on Android 17. Capturing
  logcat while Play services restarted shows `t545: cannot set Build.MODEL: IllegalAccessException:
  Cannot set public static final field` for every field. ART (`art_field-inl.h`, lineage-24.0) makes
  static final fields unmodifiable for apps targeting SDK 37, and Play services targets 37. The patch
  now lowers the runtime's target SDK to 36 only while the fields are written, then restores it
  (`VMRuntime.setTargetSdkVersion`). [V] 2026-12-18 build: `t545: Pixel identity for com.google.android.gms`
  and no `cannot set` errors. [I] Right after the flash ASI still shows no AGSA cards; the server flags took
  about a day last time, so check again on 2026-12-19.
- [I] **White screen flashes** (owner report, 2026-12-15): random, sometimes during the boot
  animation, no pattern. No display or HWC errors in the logs that were left; the log buffers were
  only 256 KiB (minutes). Changing the brightness did not raise DSI interrupts. [V] `ro.logd.size=4M` had no
  effect: logd ignores the size properties when `ro.debuggable=0` (`LogSize.cpp`). Next build: T545SPen's
  `LogBufferReceiver` sends `setLogSize` to logd at boot (main 8M, system 4M, kernel 4M, events and crash 1M) [I].
  Until then `adb logcat -b main -G 16M` etc. after each boot. Note the time of the next flash and read
  `logcat -b kernel` and `-b main` around it.
- [I] **Radio checks:** Wi-Fi MAC in Settings (see below), Bluetooth pairing after the address change.
- [I] **Responsiveness:** re-measure against the baseline below after a day of normal use.
- [I] **Live Caption:** turn it on in Settings > Sound and test with a video. ASI holds only the UI
  intelligence role; if captions need the audio role, decide whether to grant it.

## Findings (2026-12-14)

[V] **Stock recovery reset bootloops this ROM.** It formats userdata as ext4; the fstab expects f2fs
and formats only a zeroed partition. Use the wipe tar, see [flash-plan](flash-plan.md#switching-signing-keys).

[V] **ASI used 1–1.8 CPU cores** retrying to bind Private Compute Services (`com.google.android.as.oss`,
"bindService … AstreaGrpcService returned false", hundreds per minute), which was not installed.
Installing it dropped ASI to ~0 % CPU. Now shipped as product priv-app
`DeviceIntelligenceNetworkPrebuiltAstrea` (PixelOS gms-17 @ `7feb3322`) with PixelOS's five
privileged permissions (`ro.control_privapp_permissions` is `enforce`).

[V] **At a Glance filtered the weather on a flag check** because ASI's DeviceConfig namespace was empty:
`config_deviceConfiguratorPackageName` was LineageOS's `org.protonaosp.deviceconfig`, so Play services'
Phenotype could not write flags. `T545IntelligenceOverlay` now sets `com.google.android.gms`, as PixelOS's
`GoogleConfigOverlay_GMS` does; SimpleDeviceConfig keeps its access through the platform signature.
The same overlay sets `config_defaultSystemCaptionsManagerService` to ASI for Live Caption.

[V] **Responsiveness baseline** (~35 min after first setup, after `pm bg-dexopt-job`): `dumpsys gfxinfo`
launcher 9 % janky (p50 18 ms, p90 27 ms, GPU p50 9 ms), SystemUI 10 % (p50 18 ms, p90 36 ms,
GPU p50 6 ms), many "high input latency" frames. GPU time is not the limit; the CPU was busy with the
Google app, SystemUI and the launcher after setup, 1.2 GB in zram. No earlier baseline exists.

[V] **Google Camera ports are not viable.** Both cameras are `LIMITED` with only the
`BACKWARD_COMPATIBLE` capability and JPEG, PRIVATE and YUV streams: no RAW, no MANUAL_SENSOR, no
reprocessing. [D] GCam's HDR+ and Night Sight capture RAW bursts, and community reports describe
crashes or no HDR on RAW-less devices. Making it work would first need RAW output in the libcamera
Android HAL. Aperture stays the camera app.

## Radio checks after installation

[V] Builds from this repository derive Bluetooth and Wi-Fi addresses at boot. The
[VM tests](boot-from-source.md#offline-radio-tests) passed; on the tablet the Bluetooth address
matches the derived one. Before building, check whether you intend to use a
[private override](boot-from-source.md#radio-identity-and-private-overrides).

[I] Owner test plan after installing a matching build. Keep all identifiers
and logs private. **Pair Bluetooth devices again** when the address changes.

1. In a tablet shell, check `getprop ro.serialno`. Expect a real serial,
   not the fallback `1234567`. For a default image compare the addresses
   with the local reference script using that exact serial.
2. Check the device Wi-Fi MAC in Settings and `cat /sys/class/net/wlan0/address`
   with Wi-Fi enabled. A network-specific randomized address can differ.
   Verify association and data transfer.
3. Enable Bluetooth, compare its address in Settings and test pairing and
   reconnection. With an override compare both radios against the private file.
4. Where permitted, check `dmesg | grep 'stub:'` for `stub: serialno patched from ABL`
   and, for the default build, `stub: bt/wifi address derived`. [V] The stub
   writes to the ramoops console, so these lines appear on the stage-1 screen and
   under `/sys/fs/pstore/` after a reboot that did not end cleanly. Missing lines
   in live dmesg alone do not establish failure.
5. Reboot and confirm both device addresses remain stable and paired devices reconnect.

## Build flow (Windows PC, WSL2 Ubuntu)

[V] Git supplies the device tree, patches, scripts and animation generator. The PC keeps the
LineageOS sync in `~/los24`, build outputs in `~/t545/out` and this repository in
`~/t545/android-sm-t545`. Preparation replaces the device and vendor directories **inside ~/los24**:
save any local edits there first. The commands below assume Ubuntu Bash. Used for both builds of
2026-12-14.

### WSL disk space on Windows

[V] 2026-12-18: C: was down to ~40 GB free because of four orphaned WSL `swap.vhdx` files (50–78 GB each, ~236 GB)
in `%LOCALAPPDATA%\Temp\<GUID>\`: WSL creates one per start and leaves it behind after an unclean shutdown. The
`swapfile=` pin from 2026-12-12 was no longer in `.wslconfig`. After `wsl --shutdown` and deleting them, C: had
277.7 GB free. `.wslconfig` now reads `[wsl2]`, `memory=27262976000`, `swap=34359738368` (32 GiB) and
`swapfile=C:\\WSL\\swap.vhdx`, so a single swap file is reused. Check with
`Get-ChildItem "$env:LOCALAPPDATA\Temp" -Recurse -Filter swap.vhdx` if C: shrinks again.

### One-time setup

[V] Run this in Ubuntu on the PC. It installs the animation dependency,
saves the existing diagnostic public key file if present and clones the
public repository with its history. Skip the clone if already present.

```bash
(
  set -e
  sudo apt-get update
  sudo apt-get install -y git rsync python3-pil
  mkdir -p ~/t545
  key=~/los24/device/samsung/gtactivexl/rootdir/etc/adb_keys
  if [ -s "$key" ]; then cp -n "$key" ~/t545/adb_keys; fi
  cd ~/t545
  if [ ! -d android-sm-t545/.git ]; then
    git clone https://github.com/tiertoast/android-sm-t545.git
  fi
)
```

### Select the source revision for each build

[V] On the Mac, in this repository, get the full commit ID of the reviewed
revision **after it has been published**. The PC must be able to fetch it.

```bash
git rev-parse HEAD
```

[V] In Ubuntu, run the block below and paste the 40-character ID when
prompted. This leaves the checkout pinned even if main advances. Check
the printed ID and the offline plan. Stop on any error.

```bash
(
  set -e
  cd ~/t545/android-sm-t545
  read -rp "Paste commit ID: " rev
  [[ $rev =~ ^[0-9a-f]{40}$ ]] || { echo "Expected a full commit ID"; exit 1; }
  git fetch origin
  git switch --detach "$rev"
  test "$(git rev-parse HEAD)" = "$rev"
  git status --short --branch
  bash scripts/wsl/prepare-los24.sh --dry-run
)
```

[V] A new PC without a synced `~/los24` needs
`cd ~/t545/android-sm-t545 && bash scripts/wsl/setup-los24.sh` once.
Skip that step on the existing PC.

### Create and back up signing keys once in WSL

[V] Normal and diagnostic builds both require your private keys.
**Switching from public test keys requires a one-time data wipe** (done on this
tablet on 2026-12-14). Back up personal files and account recovery codes
before installation. Read [the migration procedure](flash-plan.md#switching-signing-keys)
before changing the installed system.

[V] On your first build, after selecting the reviewed commit, run in Ubuntu.
If you have signed a build before, restore your original directory and run
only the check. The generator refuses to replace an existing directory.

```bash
(
  set -e
  cd ~/t545/android-sm-t545
  sudo apt-get install -y openssl zip
  bash scripts/wsl/make-keys-los24.sh
  bash scripts/wsl/make-keys-los24.sh --check
)
```

[V] The default is `~/t545/keys` on the WSL Linux filesystem. It contains
unencrypted private keys. Back up the entire directory, including
`SHA256SUMS`, to encrypted offline storage now. Preserve Linux permissions
(directory 700, files 600). Verify the restored copy with `--check`.
Keep it out of Git, transfer folders and cloud sync. Reuse it for every
update. Loss or replacement means another signing identity and data wipe.

[V] Optional settings go before generation. Set `T545_KEY_SUBJECT` to an
OpenSSL subject such as `/O=Android/CN=Tablet` to change the generic default.
The subject appears in published certificates. For a different location set
`export T545_KEYS="$HOME/private/t545-keys"` in every generation, check and
build shell. Use a Linux path outside both checkouts without spaces.
See [signing design and offline tests](signing.md).

### Build the kernel and vendor inputs on the Mac

[V] Use the same reviewed revision on both machines. From the repository
root, run the following command. It resets the dedicated VM kernel workspace
and replaces the local kernel outputs. Save any changes there first.

```bash
orb -m t545-build bash scripts/orb/build-kernel-a17.sh "$PWD"
```

[V] Follow [Reproduce in t545-build](vendor-sources.md#reproduce-in-t545-build)
to create a private archive using this kernel's modules and the CWJ1 stock zip.
Copy the resulting archive to `C:\T545-transfer` on Windows under the name
`vendor-gtactivexl-current.tar.gz`. Compare the Mac digest with the WSL output
below before proceeding. Keep the kernel Image and VM build tree for boot.

```bash
sha256sum /mnt/c/T545-transfer/vendor-gtactivexl-current.tar.gz
```

### Update LineageOS and MindTheGapps (monthly)

[V] `scripts/wsl/update-los24.sh` (first used on 2026-12-14) replaces `repo sync` on a prepared tree, where the t545 patches
would make the sync fail. It stops if a project has changes that `prepare-los24.sh` did not make,
saves the revisions before and after in `~/t545/out/manifest-*-{before,after}.xml`, undoes the
patches, syncs, moves MindTheGapps to the branch head and runs `prepare-los24.sh` again. Pin the
revision first as in "Select the source revision" (the checkout is detached, `git pull` fails). Then build
as below with the same keys; no wipe is needed. After the build, export `init_first_stage` again:
if its sha256 matches the one inside the current boot image, that `boot.img` can be reused,
otherwise rebuild boot on the Mac.

```bash
cd ~/t545/android-sm-t545 && bash scripts/wsl/update-los24.sh /mnt/c/T545-transfer/vendor-gtactivexl-current.tar.gz
```

### Prepare and build in WSL

[V] Preparation installs the merged device tree and vendor files, applies
patches, generates the animation, prepares Google and Pixel components and
removes any old diagnostic key from the target tree.

```bash
cd ~/t545/android-sm-t545 && bash scripts/wsl/prepare-los24.sh /mnt/c/T545-transfer/vendor-gtactivexl-current.tar.gz
```

[V] When a patch changes in git, the older version stays applied in `~/los24` and preparation stops with
`NOT APPLICABLE` (2026-12-18, Pixel identity patch). The script then lists the files with local changes and the
`git checkout` command that restores them; run it only if no other patch touches those files, then prepare again.
`update-los24.sh` does not have this problem because it resets the patched projects first.

[V] Wait for `Preparation complete`. Only the two supplemental minigbm
patches can report `NOT APPLICABLE` after the cumulative patch succeeds.
Choose **one** build variant. Running without a boot argument produces
system and vendor images. The warning about no AP tar is expected.
Budget extra WSL disk space for target-files and temporary signing work.
Keep the printed **Completed image directory** path for packaging.
Use only the images in that directory. The Android product directory still
contains development intermediates.

For the normal build [V]

```bash
cd ~/t545/android-sm-t545 && bash scripts/wsl/build-los24.sh
```

For the diagnostic variant [V], first verify that `~/t545/adb_keys`
contains only your own public keys.

```bash
(
  set -e
  cd ~/t545/android-sm-t545
  test -s ~/t545/adb_keys || { echo "Missing diagnostic public key file"; exit 1; }
  install -m 0644 ~/t545/adb_keys ~/los24/device/samsung/gtactivexl/rootdir/etc/adb_keys
  T545_DEBUG=1 bash scripts/wsl/build-los24.sh
)
```

[V] For an intentional public-key test only, prefix the chosen build
command with `T545_TEST_KEYS=1`. This skips private signing and records
a warning in the log. It is not a workaround for lost keys. Switching back
to a test build also changes the signing identity. Avoid this on a device
with data to keep.

### Build boot and assemble the AP archive

[V] After a successful build, follow [Build the Android 17 image](boot-from-source.md#build-the-android-17-image).
Export init from this same WSL product, transfer it with its checksum and
build boot in the VM with the matching kernel. Copy the new `boot.img`
and `boot.img.sha256` from `kernel/out/boot-a17/own/` to `C:\T545-transfer`.

[V] In Ubuntu, paste the exact absolute directory printed after signing,
for example a directory beginning with `/home/your-user/t545/out/private-normal.`.
The packer checks the image-set hashes before assembling the AP. Keep the
same build and kernel throughout. Do not sync or rebuild in between.

```bash
(
  set -e
  cd ~/t545/android-sm-t545
  transfer=/mnt/c/T545-transfer
  (cd "$transfer" && sha256sum -c boot.img.sha256)
  read -r -p "Completed image directory: " images
  bash scripts/wsl/pack-ap-los24.sh "$images" "$transfer/boot.img"
)
```

[V] The AP tar and its printed checksum correspond to that directory.
The filenames are `T545_A17_custom_AP.tar` and `T545_A17_custom_debug_AP.tar`.
A test-key set requires the explicit `T545_TEST_KEYS=1` prefix on the
packer too. When a matching boot image is already available, passing its
path to `build-los24.sh` invokes this same packer automatically.

[V] The AP members are boot, system and vendor only. The checkout pins
this project's sources. LineageOS, MindTheGapps and PixelOS are separate
inputs. For updates, select a reviewed revision, record the LineageOS
sync used, repeat preparation and rebuild the matching set. Keep private
transfers and signing keys outside Git.

## Later
- Monthly LineageOS updates with the same backed-up signing keys (`update-los24.sh`).
- DTB work (PMIC ADC/thermal alarm, cover Hall sensor, rpmh-stats), see `a17-kernel-review.md` section C.
- Final build with wipe: eMMC CQE and ICE encryption, `/metadata`, debug cleanup (section D).
