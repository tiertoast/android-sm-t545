# Analisi Treble e layout partizioni

Fonte: `diagnostics/summary-20261204-192958.md` (tablet reale, firmware `T545XXS4CWJ1`). Tutto **[V]** salvo indicazione.

| Aspetto | Valore rilevato | Note |
|---|---|---|
| Treble | `ro.treble.enabled=true` | |
| Lancio | `ro.product.first_api_level=28` (Android 9) | |
| Android attuale | 11 (SDK 30), patch 2023-10-01 | system e vendor stessa build |
| Architettura | `arm64-v8a,armeabi-v7a,armeabi` | GSI `arm64` con supporto 32 bit |
| A/B | **A-only** (`ro.build.ab_update` vuoto, nessuno slot) | |
| System-as-root | `ro.build.system_root_image=true`, `/dev/root` su `/` | |
| Partizioni dinamiche | **No** (nessuna `super`, `ro.boot.dynamic_partitions` vuoto) | partizioni fisse |
| VNDK | **30** | vendor Android 11 |
| SELinux | Enforcing, vendor sepolicy 30.0 | |
| AVB | AVB 1.1, `vbmeta.device_state=unlocked`, `verifiedbootstate=orange` | bootloader sbloccato confermato |
| dm-verity | `veritymode=enforcing` (system/vendor/product su `dm-*`) | serve vbmeta con flag di verifica disattivati |
| Knox warranty bit | `warranty_bit=0` | **Knox non ancora "scattato"**: il primo boot di immagini non firmate Samsung lo porterà a 1, in modo permanente |
| Kernel | `4.9.227-23809241`, build 16 ott 2023 | stessa vermagic del kernel di klarnet2009 |
| Protezioni kernel | `UH`, `UH_RKP`, `RKP_KDP`, `UH_LKM_BLOCK`, `SECURITY_DEFEX`, `FIVE`, `PROCA` attive | vanno disattivate per GSI (è ciò che fa il kernel di klarnet2009) |
| Cifratura /data | FBE (`ro.crypto.type=file`), ext4 | |
| Piattaforma | `ro.board.platform=sdm710` | nome di famiglia Qualcomm, SoC reale `SDM670` (`/sys/devices/soc0/machine`) — spiega la confusione 670/710 |

## Partizioni rilevanti (eMMC `mmcblk0`)

| Partizione | Device | Dimensione | Ruolo per il port |
|---|---|---|---|
| boot | p48 | 64 MiB | kernel + ramdisk → **sostituita** |
| recovery | p49 | 69,4 MiB | eventuale recovery custom |
| dtbo | p47 | 8 MiB | overlay DT (probabilmente intatta) |
| vbmeta | p23 | 0,1 MiB | → vbmeta patchato (flags=3) |
| system | p50 | **4704 MiB** | GSI / system LineageOS (spazio sufficiente) |
| product | p52 | ~581 MiB | Samsung; con GSI va svuotata o ignorata |
| vendor | p51 | 896 MiB | stock (Strategia A) o ricostruita (port A17) |
| cache | p53 | 400 MiB | |
| userdata | p57 | ~51 GiB | va formattata al cambio ROM |

**Da non toccare mai:** `efs` (p31), `sec_efs` (p33), `persist` (p30), `modem`/`apnhlos`/`dsp`, `modemst1/2`, `fsg`,
`abl`, `xbl*`, `tz`, `hyp`, `aop`, `keymaster`, `keystore`, `param`, `steady`, `sec`, `devinfo`.

## Conseguenze
- **Strategia A (GSI):** pienamente compatibile a livello strutturale (Treble, SAR, A-only, arm64, 4,6 GiB di system).
  Ostacoli concreti: kernel stock con UH/RKP/DEFEX (serve kernel custom) e salto VNDK 30 → Android 16/17.
- **Port A17 di klarnet2009:** il prerequisito "stock OS4 `T545XXS4CWJ1`" è **già soddisfatto**: nessun aggiornamento
  stock necessario prima del primo test.
