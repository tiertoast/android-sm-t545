# Milestone 2: Android 17 (plan, 2026-12-05)

Legend: **[V]** verified by us · **[D]** declared by klarnet2009 · **[I]** hypothesis.

## Why not continue with the Android 16 GSI
- SELinux enforcing fails with the vanilla GSI (`netbpfload-missing`, see `bringup-status.md`) [V].
- Kernel 4.9 is too old for Android 16/17 (BPF, `system_server` crashes on uninstalls [D]).
- klarnet2009's Android 17 port uses **mainline Linux 6.19** and a rebuilt vendor: it fixes both at the root [D].

## State of the port (release `a17-n52r`, 2026-12-03)
| Item | Detail |
|---|---|
| Files | `T545_A17N52R_AP.tar` 1.39 GiB (boot + system + vendor, EROFS) and `T545_A17_userdata_wipe.tar` 1 MiB [V] |
| SHA-256 AP | `885d73f7b7085752f767eee3eb140a47627e7eedfa304f409f731300509f920f` [D: from INSTALL.md/SHA256SUMS] |
| Working [D] | SELinux enforcing, Wi-Fi, BT A2DP, audio, both cameras, GPU Vulkan 1.3, GPS, NFC, 21 sensors, fingerprint, OTG, FBE v2 |
| Not tested [D] | real SIM (LTE/SMS/voice), VoLTE not supported, **Odin 3.14**, **starting from stock OS4**, S Pen side button, POGO dock, flash LED |
| Limits [D] | no Keymaster TEE (software KeyMint, FRP not armed, no Widevine L1), Venus firmware crash that stops videos, no Google apps |
| Signing | APKs and APEXes signed with the **author's private keys** [D] → future updates only from him; not verifiable against the sources |
| Popularity | 0 stars, 0 forks, 1-2 downloads per file [V] → no independent verification |

## Two paths (both can be done, in order)

### 2a: Test the release (quick, tablet without data)
Goal: measure what really works on **this** tablet before investing weeks in the build.
1. Download the release and `SHA256SUMS`, verify the hash (ask first: 1.4 GiB download).
2. Odin (a single Download mode session): `T545_A17N52R_AP.tar` in the **AP** slot, `T545_A17_userdata_wipe.tar`
   in the **USERDATA** slot; Auto Reboot on. The flags-3 `vbmeta` is already on the tablet (Flash 1) [V].
3. First boot: encrypted `/data` gets formatted, LineageOS setup wizard. **Never** `adb shell tradeinmode evaluate`.
4. Test: hardware list of `bringup-status.md` + S Pen, SIM, jack.
- Risks: Odin not tested by the author (standard Samsung tar format, [I] should work); unverifiable binaries →
  **no personal accounts** on this build.
- Way back: Odin with the full stock firmware (`firmware/odin-rescue/`: BL, AP_nopersist, CP, CSC) [V files present];
  then the GSI again if needed. After 3 failed boots the release shows a black screen (`18d1:4ee0`) → Download mode with
  Vol Down + Vol Up for 60-90 s.

### 2b: Build from source with our own keys (long)
- Sources: `klarnet2009/linux-sm-t545` (`android/`, `boot/`, `kernel/`, `build-recipes/`) [V structure].
- Kernel 6.19 + 18 modules + stage-1 boot: OrbStack VM on the Mac (arm64, like the 4.9 kernel).
- LineageOS 24 + Mesa + libcamera: **Windows PC with WSL2 x86_64**, ~300+ GB, 32 GB RAM with swap.
- Work: make the recipes portable (`/build2/...` paths), generate our own keys, compare the result
  with the release (same file list / same functions).

## Google apps (owner requirement)
- Release `a17-n52r` has **no** Google apps [D] and they can't be added afterwards: `system` is EROFS (read-only,
  compressed) and no custom recovery exists for this tablet to install zip packages [I].
- MindTheGapps has an Android 17 branch (`cinnamonbun`) in `MindTheGapps/vendor_gapps`, updated 2026-11-27 [V].
  → Google apps come from **integrating them into our LineageOS 24 build** (2b).
- [I] With an unlocked bootloader Play Integrity doesn't pass: Play Store works (possibly registering the device
  as "uncertified"), some banking/streaming apps may refuse to run.

## Flash 4: release a17-n52r (prepared 2026-12-05)
- Download verified: 5/5 files `OK` against `SHA256SUMS` [V]. AP tar: `boot.img` (ANDROID!, 64 MiB), `system.img.ext4`
  (sparse, 1.19 GiB expanded ≤ 4704 MiB), `vendor.img.ext4` (sparse, 136 MiB ≤ 896 MiB); wipe tar: only
  `userdata.img.ext4` (1 MiB of zeros) [V].
- Odin, **a single session**: AP = `T545_A17N52R_AP.tar`, USERDATA = `T545_A17_userdata_wipe.tar`, Auto Reboot on.
- Way back: full stock firmware from `firmware/odin-rescue/` (BL, AP_nopersist, CP, CSC), then the GSI if needed.
