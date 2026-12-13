# Stock firmware and recovery procedure

## Reference firmware
**Tablet state [V, 2026-12-04]:** `T545XXS4CWJ1_B2BF`, Android 11, patch 2023-10-01, CSC `ITV`,
bootloader binary **S4**, bootloader unlocked (`orange`), `warranty_bit=0`.

- **`T545XXS4CWJ1`**: Android 11 (One UI 3 / "OS4"), October 2023: the latest known firmware, and the base
  required by klarnet2009's ports. Source of the list: SamMobile.
- Region/CSC: download with Bifrost `SM-T545` and your own CSC.
- The fifth character after `T545XX` (e.g. `S4`) is the **bootloader binary**: you can't go back to a
  lower binary. Note the current one from `ro.bootloader`.

## Download (macOS)
```bash
brew install --cask bifrost
```
Bifrost downloads directly from Samsung's servers (FUS). Enter model `SM-T545` and the CSC region.
Save it in `firmware/` (git-ignored) and note file name + SHA-256 here:

| File | SHA-256 |
|---|---|
| `SM-T545_2_20231024162211_d83z1rp00l_fac_T545XXS4CWJ1_B2BF_T545OXM4CWG4_B2BF_T545XXS4CWJ3_B2BF_T545XXS4CWJ1_B2BF_ITV.zip` (5.2 GB, downloaded 2026-12-04 with Bifrost 2.1.4, `unzip -t` OK) | `26d414dac290bc44d4da1dd1aadaba3fb411a9af3b323ed5edb15a3c2b21fe1c` |

Contents [V]:

| Odin slot | File | Version | Size |
|---|---|---|---|
| BL | `BL_T545XXS4CWJ1_B2BF_…tar.md5` | bootloader S4, CWJ1 | 58 MB |
| AP | `AP_T545XXS4CWJ1_B2BF_…_meta_OS11.tar.md5` | Android 11, CWJ1 | 5.3 GB |
| CP | `CP_T545XXS4CWJ3_B2BF_…tar.md5` | modem CWJ3 | 43 MB |
| CSC | `CSC_OMC_OXM_T545OXM4CWG4_B2BF_…tar.md5` | multi-CSC OXM, **clean restore** | 368 MB |
| CSC | `HOME_CSC_OMC_OXM_T545OXM4CWG4_B2BF_…tar.md5` | same, **keeps data** | 368 MB |

Built 2023-10-24, changelist 23809241 (matches the suffix of the stock kernel `4.9.227-23809241`).

Expected contents: `AP_*.tar.md5` (boot, system, vendor, vbmeta, recovery…), `BL_*` (bootloader),
`CP_*` (modem), `CSC_*` / `HOME_CSC_*`.

## Recovery flash
- **Windows + Odin 3.14** (standard Samsung method): BL + AP + CP + CSC (not HOME_CSC for a clean restore).
- **macOS**: `wuotan` (Rust, Odin protocol) is the only known modern option; Heimdall is no longer maintained
  in Homebrew. To be tested only once a working Odin restore exists as plan B.
- Entering Download mode: tablet off, Volume Down + Volume Up while plugging in the USB cable.
  Exit: Volume Down + Power for ~10 s.

## Download mode as observed [V, 2026-12-04]
| Item | Value | Meaning |
|---|---|---|
| CURRENT BINARY | Samsung Official | no custom image flashed so far |
| FRP LOCK | OFF | no Google account blocking the restore |
| OEM LOCK | OFF (U) | bootloader unlocked |
| WARRANTY VOID | 0x0 | Knox intact (becomes 0x1 at the first unofficial flash) |
| QUALCOMM SECUREBOOT | ENABLE | normal: the Qualcomm boot chain stays signed, only boot/system/vendor are replaced |
| RP SWREV | B4(1,1,1,4,1,1) K4 S4 | bootloader anti-rollback index 4: firmware with binary < 4 can't be flashed |
| SECURE DOWNLOAD | ENABLE | normal for Samsung |
| KG STATUS | absent | no Knox Guard lock |

The `DID` shown on screen is a device identifier: never copy it into the repository.

## Before ANY flash (checklist)
- [x] Full stock firmware downloaded and checksum noted (2026-12-04).
- [x] Odin working on the Windows PC: Samsung USB drivers installed, Odin detects the tablet (`ID:0/005 Added!`).
- [x] Download mode: `OEM LOCK: OFF (U)`, `FRP LOCK: OFF`, no `KG STATUS` line (no Knox Guard).
- [x] Noted: bootloader binary, firmware version, CSC.
- [x] (2026-12-04) backup of `efs` and `persist` + 49 other partitions, verified: see `flash-plan.md` §1.3.
- [x] Bootloop exit procedure written (`flash-plan.md`) and already tested (factory reset from recovery).
