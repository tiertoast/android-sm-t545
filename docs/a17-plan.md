# Milestone 2: Android 17 (plan, 2026-12-05)

Legend: **[V]** verified · **[D]** declared by the [original port](../README.md#credits) · **[I]** hypothesis.

## Why not continue with the Android 16 GSI
- SELinux enforcing fails with the vanilla GSI (`netbpfload-missing`, see `bringup-status.md`) [V].
- Kernel 4.9 is too old for Android 16/17 (BPF, `system_server` crashes on uninstalls [D]).
- The Android 17 implementation uses **mainline Linux 6.19** and a rebuilt vendor: it fixes both at the root [D].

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

## Outcome [V]

The test on an empty tablet is recorded in [Android 17 status](a17-status.md).
The [current build flow](current-state.md#build-flow-windows-pc-wsl2-ubuntu)
uses the kernel, Mesa, camera and boot recipes in this repository on the Mac VM.
The PC builds LineageOS 24 in WSL2 and signs it with [private keys](signing.md) (first build 2026-12-14).

## Google apps (owner requirement)
- The initial test image has **no** Google apps [D] and they can't be added afterwards: `system` is EROFS (read-only,
  compressed) and no custom recovery exists for this tablet to install zip packages [I].
- MindTheGapps has an Android 17 branch (`cinnamonbun`) in `MindTheGapps/vendor_gapps`, updated 2026-11-27 [V].
  → Google apps come from **integrating them into a LineageOS 24 build from source**.
- [I] With an unlocked bootloader Play Integrity doesn't pass: Play Store works (possibly registering the device
  as "uncertified"), some banking/streaming apps may refuse to run.

## Flash 4 archive checks (prepared 2026-12-05)
- Download verified: 5/5 files `OK` against `SHA256SUMS` [V]. AP tar: `boot.img` (ANDROID!, 64 MiB), `system.img.ext4`
  (sparse, 1.19 GiB expanded ≤ 4704 MiB), `vendor.img.ext4` (sparse, 136 MiB ≤ 896 MiB); wipe tar: only
  `userdata.img.ext4` (1 MiB of zeros) [V].
