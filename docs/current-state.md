# Current state (2026-12-14)

Legend: **[V]** verified on the tablet or by the stated offline check · **[I]** expected, not yet verified.

## Installed build (2026-12-14, evening update)

[V] Flashed over the morning build without a wipe (same keys, data kept), from commit `00adaab`
after `update-los24.sh` (64 LineageOS projects updated, MindTheGapps `68db0aa` unchanged):
- security patch 2026-12-01; 175 packages re-signed, 31 presigned unchanged; AP sha256 `9651e422…`.
- same boot image `6d90a624…` (the exported `init_first_stage` is identical, `308d7272…`).
- Google Photos, Messages (priv-app), Files (priv-app) and Contacts in `/system/product`;
  Glimpse and AOSP Messaging are gone.
- Private Compute Services is now a system priv-app; the copy installed by adb stays as an update
  of it (`UPDATED_SYSTEM_APP`) with the privileged permissions granted.
- `config_deviceConfiguratorPackageName` = `com.google.android.gms`: Play services holds
  WRITE_DEVICE_CONFIG, no more "Permission denial to mutate flag".
- Live Caption: `SystemCaptionsManagerService` of ASI bound by `system_server`.
- At a Glance weather: not yet at 6 min uptime. The Weather app has data, but
  `device_personalization_services` is still empty and Echo still logs "Filtered by AiAi flag check".
  [I] Play services writes the flags at its next Phenotype sync (periodic); re-check after some hours.
- No crashes in the crash buffer at boot; 3 avc denials.

## Morning build (2026-12-14)

[V] First build made entirely from this repository, installed and booting:
- system + vendor: LineageOS 24 normal variant from commit `88ffd4f`, signed with the owner's
  private keys (178 packages re-signed, 26 presigned left unchanged); vendor archive from
  [stock + VM builds](vendor-sources.md) with the kernel #15b modules.
- boot: [built from source](boot-from-source.md) with the LineageOS `init_first_stage` of this
  build (byte-identical to the reference one: reproducible build), 14-file ramdisk, kernel #15b,
  radio addresses derived at boot (`boot.img` sha256 `6d90a624…`).
- userdata wiped with the zeroed-head tar (the stock recovery reset bootloops, see
  [flash-plan](flash-plan.md#switching-signing-keys)).

[V] adb checks (2026-12-14, 16 min uptime, read-only): `release-keys` tags, SELinux enforcing,
boot completed, real serial (not the fallback); Bluetooth address equals the one derived from the
serial; Wi-Fi connected; NFC on; 2 cameras; 140 sensors; audio output thread; Vulkan RenderEngine;
fingerprint HAL; GNSS, radio, rmtfs, tqftpserv and hexagonrpcd running; no crash buffer entries.
Normal builds have `ro.debuggable=0`, so no `adb root` (kernel log and stub traces not readable).

[V] Regression: Android System Intelligence (`com.google.android.as`, now the SystemUI intelligence
package) uses 1–1.8 CPU cores continuously. It retries binding `com.google.android.as.oss`
(Private Compute Services, `AstreaGrpcService`), which is not installed ("bindService returned false",
hundreds of errors per minute). PixelOS ships it as `DeviceIntelligenceNetworkPrebuiltAstrea`
(gms-17 @ `7feb3322`, product priv-app).
[V] Live test: after `adb install` of that APK (sha256 `71cb6f93…`, version 1.0.release.892738701)
as a normal app, the bind errors dropped from hundreds per minute to 1 and ASI fell to ~0 % CPU.
As a user app it lacks 7 privileged permissions (PROVIDE_PRIVATE_COMPUTE_SERVICES,
READ_RESTRICTED_STATS, WRITE_SECURE_SETTINGS, MANAGE_VIRTUAL_MACHINE, READ_DEVICE_CONFIG,
READ_SYSTEM_GRAMMATICAL_GENDER, PERSONAL_CONTEXT_RECEIVE_INSIGHTS) and a wipe removes it.
[V] Added to the device tree as product priv-app `DeviceIntelligenceNetworkPrebuiltAstrea`
(downloaded by `pixel-los24.sh`) with PixelOS's five privileged permissions; `ro.control_privapp_permissions`
is `enforce`, so the allowlist is required. [I] Takes effect with the next build; no wipe needed.

[V] Responsiveness baseline (2026-12-14, ~35 min after first setup, after `pm bg-dexopt-job`):
`dumpsys gfxinfo` launcher 9 % janky (p50 18 ms, p90 27 ms, GPU p50 9 ms), SystemUI 10 % (p50 18 ms,
p90 36 ms, GPU p50 6 ms); many "high input latency" frames; GPU time is not the limit. CPU busy with
the Google app, SystemUI and launcher after setup; 1.2 GB in zram. No earlier baseline exists, so a
regression is not established. [I] Re-measure after a day of normal use (Play updates, GMS indexing
and overnight compilation done) before changing anything.

[V] At a Glance weather still missing (2026-12-14). The smartspace service is ASI
(`config_defaultSmartspaceService`), Weather and ASI hold location permissions, but ASI's Echo
logs "Filtered by AiAi flag check" and posts 0 targets. The `device_personalization_services`
DeviceConfig namespace is empty: Play services' Phenotype gets "Permission denial to mutate flag"
because `config_deviceConfiguratorPackageName` is LineageOS's `org.protonaosp.deviceconfig`
(SimpleDeviceConfig, platform-signed). PixelOS's `GoogleConfigOverlay_GMS` sets it to
`com.google.android.gms`. Set the same in `T545IntelligenceOverlay` (the current value comes from
framework-res, so the RRO wins). [I] Should let Play services deliver ASI's flags; testable only with
the next build (fabricated overlays need root).

[V] Google Camera (GCam ports) feasibility, 2026-12-14: both cameras are exposed by the libcamera
HAL as `LIMITED` with only the `BACKWARD_COMPATIBLE` capability and only JPEG, PRIVATE and YUV
output streams: no RAW_SENSOR/RAW10, no MANUAL_SENSOR, no reprocessing. [D] GCam's HDR+ and Night
Sight pipeline captures RAW bursts. [I] Ports would at best run in a degraded YUV mode or crash;
making them useful means adding RAW output to the libcamera Android HAL first (a project of its own).
Aperture stays the camera app.

[I] Pending owner checks: the radio checks below, the functions in the table of the previous build,
`release-keys` in Settings, weather in At a Glance (the fixes listed under "Included in the 2026-12-14 build").

## Radio checks after installation

[V] New default images derive Bluetooth and Wi-Fi addresses at boot. The
[VM tests](boot-from-source.md#offline-radio-tests) passed. Installed on 2026-12-14, results pending. Before building, check whether you
intend to use a [private override](boot-from-source.md#radio-identity-and-private-overrides).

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
   writes to the ramoops console, so these may only appear in the saved
   console under `/sys/fs/pstore/` after a subsequent reboot. Missing lines
   in live dmesg alone do not establish failure.
5. Reboot and confirm both device addresses remain stable and paired devices reconnect.

## Previous tablet build (2026-12-13)
Build from source: LineageOS 24 (Android 17, `CP2A`), `ro.build.date` 2026-12-12 18:58, diagnostic variant (`T545_DEBUG=1`),
kernel #15b (mainline 6.19.10 + board patches + 0101–0110 from this repo). SELinux enforcing, FBE. Used daily. [V]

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

## Included in the 2026-12-14 build [I]
Weather/events in At a Glance (root causes in `a17-kernel-review.md`, end of group A):
1. `overlay-custom/T545IntelligenceOverlay`: `config_systemUiIntelligence` = Android System Intelligence (as on Pixels),
   so Android 17's Private Compute Core sandbox lets ASI start.
2. `configs/sysconfig/t545-asi-associations.xml`: Google app and Play services may bind to ASI.
3. `android/patches/frameworks_base/0001-frameworks_base-gms-pixel-identity.diff`: Play services reports a Pixel
   (main process Pixel Tablet, background processes Pixel 5a, Play Integrity process untouched), like PixelOS.

After flashing, check: weather card in At a Glance (may take a while after the first sync), Updater still absent,
clock still restored without network.

## Build flow (Windows PC, WSL2 Ubuntu)

[V] Git supplies the device tree, patches, scripts and animation generator.
Keep the existing `~/los24` source sync and `~/t545/out`. The old scripts,
device overlay and previous checkouts under `~/t545` can stay in place.
Stop running the loose scripts. The new checkout is `~/t545/android-sm-t545`.
Preparation replaces the device and vendor directories **inside ~/los24**.
Save any local edits first. The commands below assume Ubuntu Bash.
[I] Full preparation against synced LineageOS and the ROM build still need PC testing.

### One-time migration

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

[V] The former Google-app-only change conflicts with the new Play services
patch. For an existing PC sync, run this once. It retrieves the old diff
from Git history and reverses it only if Git recognizes the applied change.
A conflict requires checking the local edits before proceeding.

```bash
(
  set -e
  cd ~/t545/android-sm-t545
  old=$(mktemp)
  trap 'rm -f "$old"' EXIT
  git show a79a51b2a146366c9d7efc468e00c138202f756c:device/samsung/gtactivexl/patches-nostre/frameworks_base/0001-frameworks_base-gsa-pixel-tablet-identity.diff > "$old"
  cd ~/los24/frameworks/base
  if git apply --reverse --check "$old" 2>/dev/null; then
    git apply --reverse "$old"
    echo "Old Google app patch removed"
  elif git apply --check "$old" 2>/dev/null || git apply --reverse --check ~/t545/android-sm-t545/android/patches/frameworks_base/*gms-pixel-identity.diff 2>/dev/null; then
    echo "No old patch to remove"
  else
    echo "Stop and inspect frameworks/base changes"
    exit 1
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
**Switching from the installed public test keys requires a one-time data
wipe in this workflow.** Back up personal files and account recovery codes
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

[I] `scripts/wsl/update-los24.sh` replaces `repo sync` on a prepared tree, where the t545 patches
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
