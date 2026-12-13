# Treble analysis and partition layout

Source: `diagnostics/summary-20261204-192958.md` (real tablet, firmware `T545XXS4CWJ1`). Everything **[V]** unless noted.

| Aspect | Detected value | Notes |
|---|---|---|
| Treble | `ro.treble.enabled=true` | |
| Launch | `ro.product.first_api_level=28` (Android 9) | |
| Current Android | 11 (SDK 30), patch 2023-10-01 | system and vendor from the same build |
| Architecture | `arm64-v8a,armeabi-v7a,armeabi` | `arm64` GSI with 32-bit support |
| A/B | **A-only** (`ro.build.ab_update` empty, no slots) | |
| System-as-root | `ro.build.system_root_image=true`, `/dev/root` on `/` | |
| Dynamic partitions | **No** (no `super`, `ro.boot.dynamic_partitions` empty) | fixed partitions |
| VNDK | **30** | Android 11 vendor |
| SELinux | Enforcing, vendor sepolicy 30.0 | |
| AVB | AVB 1.1, `vbmeta.device_state=unlocked`, `verifiedbootstate=orange` | unlocked bootloader confirmed |
| dm-verity | `veritymode=enforcing` (system/vendor/product on `dm-*`) | needs a vbmeta with verification flags disabled |
| Knox warranty bit | `warranty_bit=0` | **Knox not yet tripped**: the first boot of non-Samsung-signed images sets it to 1, permanently |
| Kernel | `4.9.227-23809241`, built 16 Oct 2023 | same vermagic as klarnet2009's kernel |
| Kernel protections | `UH`, `UH_RKP`, `RKP_KDP`, `UH_LKM_BLOCK`, `SECURITY_DEFEX`, `FIVE`, `PROCA` enabled | must be disabled for a GSI (klarnet2009's kernel does this) |
| /data encryption | FBE (`ro.crypto.type=file`), ext4 | |
| Platform | `ro.board.platform=sdm710` | Qualcomm family name, real SoC `SDM670` (`/sys/devices/soc0/machine`): explains the 670/710 confusion |

## Relevant partitions (eMMC `mmcblk0`)

| Partition | Device | Size | Role for the port |
|---|---|---|---|
| boot | p48 | 64 MiB | kernel + ramdisk → **replaced** |
| recovery | p49 | 69.4 MiB | possible custom recovery |
| dtbo | p47 | 8 MiB | DT overlays (probably untouched) |
| vbmeta | p23 | 0.1 MiB | → patched vbmeta (flags=3) |
| system | p50 | **4704 MiB** | GSI / LineageOS system (enough space) |
| product | p52 | ~581 MiB | Samsung; with a GSI it is emptied or ignored |
| vendor | p51 | 896 MiB | stock (strategy A) or rebuilt (A17 port) |
| cache | p53 | 400 MiB | |
| userdata | p57 | ~51 GiB | must be formatted when changing ROM |

**Never touch:** `efs` (p31), `sec_efs` (p33), `persist` (p30), `modem`/`apnhlos`/`dsp`, `modemst1/2`, `fsg`,
`abl`, `xbl*`, `tz`, `hyp`, `aop`, `keymaster`, `keystore`, `param`, `steady`, `sec`, `devinfo`.

## Consequences
- **Strategy A (GSI):** structurally fully compatible (Treble, SAR, A-only, arm64, 4.6 GiB system).
  Concrete obstacles: stock kernel with UH/RKP/DEFEX (needs a custom kernel) and the jump from VNDK 30 to Android 16/17.
- **klarnet2009's A17 port:** the prerequisite "stock OS4 `T545XXS4CWJ1`" is **already met**: no stock update
  needed before the first test.
