# Current state (2026-12-13)

Legend: **[V]** verified on the tablet or by the stated offline check · **[I]** expected, not yet verified.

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
3. `android/patches/frameworks_base/0001-frameworks_base-gms-pixel-identity.diff`: Play services reports a Pixel
   (main process Pixel Tablet, background processes Pixel 5a, Play Integrity process untouched), like PixelOS.

After flashing, check: weather card in At a Glance (may take a while after the first sync), Updater still absent,
clock still restored without network.

## Build flow (Windows PC, WSL2 Ubuntu)

[V] Git supplies the device tree, patches, scripts and animation generator.
Keep the existing `~/los24` source sync and `~/t545/out`. The old scripts,
device overlay and old port checkout under `~/t545` can stay in place.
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

### Prepare and build

[V] Copy `firmware/per-pc/vendor-gtactivexl.tar.gz` from the Mac into
`C:\T545-transfer` on Windows. The commands reuse the existing #15b boot
image. If missing, also transfer `firmware/per-pc/boot-a17-gruppoA-b.img.gz`.
Keep these files outside Git. No device tar or animation zip is needed.

```bash
(
  set -e
  cd ~/t545/android-sm-t545
  transfer=/mnt/c/T545-transfer
  boot=~/t545/boot-a17-gruppoA-b.img
  if [ ! -s "$boot" ]; then
    gzip -dc "$transfer/boot-a17-gruppoA-b.img.gz" > "$boot.tmp"
    mv "$boot.tmp" "$boot"
  fi
  bash scripts/wsl/prepare-los24.sh "$transfer/vendor-gtactivexl.tar.gz"
)
```

[V] Wait for `Preparation complete`. Only the two supplemental minigbm
patches can report `NOT APPLICABLE` after the cumulative patch succeeds.
Preparation generates the boot animation and removes any prior debug key
from the target tree. For the existing diagnostic build, verify that
`~/t545/adb_keys` contains only your own public key(s), then run

```bash
(
  set -e
  cd ~/t545/android-sm-t545
  test -s ~/t545/adb_keys || { echo "Missing diagnostic public key file"; exit 1; }
  install -m 0644 ~/t545/adb_keys ~/los24/device/samsung/gtactivexl/rootdir/etc/adb_keys
  T545_DEBUG=1 bash scripts/wsl/build-los24.sh ~/t545/boot-a17-gruppoA-b.img
)
```

[V] The diagnostic output path is `~/t545/out/T545_A17_custom_debug_AP.tar`.
For a normal build without the diagnostic key, skip the diagnostic block and use

```bash
cd ~/t545/android-sm-t545 && bash scripts/wsl/build-los24.sh ~/t545/boot-a17-gruppoA-b.img
```

[V] The checkout pins this project's inputs. LineageOS sync, MindTheGapps,
PixelOS downloads, the vendor archive and boot image remain separate inputs.
See [offline verification](own-sources.md).

[V] For a new Android 17 boot image, export the matching static init
from WSL after building the system and follow the
[boot build instructions](boot-from-source.md#build-the-android-17-image).
The #15b commands above reuse the previous boot image.

## Later
- Monthly LineageOS updates (repo sync + prepare + build) and signing with own release keys instead of test-keys.
- DTB work (PMIC ADC/thermal alarm, cover Hall sensor, rpmh-stats), see `a17-kernel-review.md` section C.
- Final build with wipe: eMMC CQE and ICE encryption, `/metadata`, debug cleanup (section D).
