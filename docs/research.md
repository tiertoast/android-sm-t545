# Preliminary research (updated 2026-12-04)

Legend: **[V]** verified directly (GitHub API, files read) · **[D]** declared by the author, not verified here · **[I]** hypothesis.

## 1. Main finding: an Android 16/17 port for the SM-T545 already exists

Author: **klarnet2009** (GitHub account created 2024-10, 24 public repos, 1 follower, 0 stars on the repos) [V].
All the work is from the **last 50 days**, the latest release is from **yesterday (2026-12-03)** [V].

### 1a. `klarnet2009/android_kernel_samsung_gtactivexl`: "clean" stock 4.9 kernel
- URL: https://github.com/klarnet2009/android_kernel_samsung_gtactivexl
- Created/pushed 2026-10-15; release `v1.0` with prebuilt `boot.img` (enforcing and permissive) [V].
- First commit = unmodified Samsung drop `SM-T545_EUR_RR_Opensource.zip` (declared sha256
  `9131bdeb…a735`), then 5 small, readable commits [V: commit list].
- Changes [D]: DEFEX/KDP/RKP/UH disabled, `cpuset_v2_mode` (needed from Android 12+), clang build,
  BPF stub to avoid `system_server` crashes on Android 16 with a 4.9 kernel.
- Claims: GSI / LineageOS 23 (Android 16) + MindTheGapps on top of the **stock Android 11 vendor**, SELinux enforcing,
  Wi-Fi, BT, camera, audio, GPS, sensors working [D].
- **Value for this project:** shows that **strategy A (GSI + modified stock kernel)** is viable, and documents
  the two concrete obstacles (Samsung protections in the kernel, BPF maps on 4.9).

### 1b. `klarnet2009/linux-sm-t545`: native Android 17 on mainline Linux 6.19
- URL: https://github.com/klarnet2009/linux-sm-t545
- Created 2026-10-28, last push 2026-12-03 [V].
- Releases [V]: `lkm935-preview`, `lkm937-rc` (Android 16 GSI, 2026-10-28), `a17-n41r` (2026-12-01),
  **`a17-n52r` (2026-12-03): `T545_A17N52R_AP.tar` 1.39 GiB** + guide, release notes, SHA256SUMS.
- Source contents [V: README and tree]: 25 kernel patches on top of `gitlab.com/sdm670-mainline/linux`
  tag `sdm670-v6.19.10` (the base repo exists, HTTP 200 [V]), `.config`, 18 GPL out-of-tree modules
  (Venus, IPA/RmNet, Q6Voice, NFC, camera ISP, QSEECOM, fingerprint), **LineageOS 24 device tree
  `device/samsung/gtactivexl`**, own AIDL HALs (fingerprint, gatekeeper, radio, GNSS, thermal), sepolicy,
  patches to LineageOS/Mesa/libcamera, build recipes.
- Declared state [D]: Android 17 / LineageOS 24, SELinux enforcing, Wi-Fi, BT A2DP, audio, both
  cameras, Adreno 615 GPU via **Mesa freedreno/turnip (Vulkan 1.3)**, Venus HW decoding, GPS, NFC,
  sensors, fingerprint, USB OTG, FBE v2. Not tested: real SIM (LTE/SMS/voice), VoLTE not supported,
  S Pen side button, POGO dock, flash LED, Odin 3.14, starting from stock.
- Declared limits [D]: no Keymaster TEE (software KeyMint, no Widevine L1, FRP not armed),
  Venus firmware crash that stops videos, no GApps.
- The README itself warns: **"not a turnkey build yet"**: scripts with paths of the author's server
  (`/build2/...`), proprietary blobs to be extracted from your own device.
- Base requirement [D]: stock firmware **OS4 `T545XXS4CWJ1` (Android 11, October 2023)**: bootloader,
  modem and ADSP stay stock.

### Reliability assessment
- **Positive:** coherent commit history, GPL sources published, kernel base on a real community project
  (sdm670-mainline, born from the Pixel 3a work), limits declared honestly, checksums published.
- **Risks:** single author, zero external review, no public discussion found (XDA/Reddit),
  binaries signed with the author's private keys → **not verifiable against the sources**. A 1.4 GiB AP tar of
  unverified origin is a security risk (ROM not suitable for personal data until rebuilt from source).
- **Conclusion:** a source of very high technical value; to be treated as **reference and starting point**,
  not as a trusted product. See `roadmap.md`.

## 2. Other sources
| Source | Outcome |
|---|---|
| Official LineageOS | No support for gtactivexl [V: no device page found] |
| XDA – Galaxy Tab Active Pro | Only root threads without results (https://xdaforums.com/t/galaxy-tab-active-pro-root.4147833/) |
| TweakDroid (SM-T547/T545) | Generic/SEO guides, no specific technical content: **not reliable** |
| SamMobile | Latest SM-T545 firmware: `T545XXS4CWJ1`, Android 11 (https://www.sammobile.com/samsung/galaxy-tab-active-pro-lte/firmware/) |
| sdm670-mainline (GitLab) | Mainline kernel for SDM670 (Pixel 3a & co.), base of the 6.19 port [V exists] |
| Samsung Open Source | Kernel package `SM-T545_EUR_RR_Opensource.zip` cited by klarnet2009 [D]; to be downloaded from opensource.samsung.com |

## 3. Tools
| Tool | Notes |
|---|---|
| Android Platform Tools (adb) | Installed on macOS (37.0.3) [V] |
| Bifrost (`brew install --cask bifrost`) | Cross-platform Samsung firmware downloader (FUS servers) [V cask] |
| Odin 3.14 | Samsung flasher, **Windows only** → desktop PC |
| wuotan (`nickelc/wuotan`, Rust) | Cross-platform Odin-protocol flasher, used by klarnet2009 (patched version) [V exists] |
| Heimdall | No longer in Homebrew core; reliability on recent devices to be checked |

⚠️ GitHub search returns many recently created bait repos such as "SamFirm Pro 2026", "Odin tool all versions":
**a typical malware pattern. Don't download them.**

## 4. Open questions
- ✅ Firmware: already OS4 `T545XXS4CWJ1` (Android 11), verified 2026-12-04.
- ✅ Download mode: KG STATUS not blocking, flashes succeeded (see `firmware.md`, `flash-plan.md`).
- ✅ Bootloader binary 4 (RP SWREV B4): stay on firmware with binary 4.
