# SM-T545 hardware

Legend: **[V]** verified on the test tablet · **[D]** from external sources including the original port (see README credits) · **[?]** to be checked.

| Item | Value | State |
|---|---|---|
| Model | SM-T545 (LTE) | [D] |
| Codename | `gtactivexl` (`ro.product.device`) | [V] |
| SoC | Qualcomm SDM670 (`soc0/machine`); `ro.board.platform=sdm710` is the family name | [V] |
| CPU | 2× Kryo 360 Gold (part 0x802) + 6× Kryo 360 Silver (0x803) | [V] |
| GPU | Adreno 615 | [V] |
| RAM | 4 GB (3.56 GiB visible to the kernel) | [V] |
| Battery | 7600 mAh, SM5705 charger and fuel gauge | [V] |
| Display | HX8279 panel, 10.1" 1920×1200 | [V] |
| Touch / pen | FTS1BA90 / Wacom W9019 (S Pen) | [V] |
| Wi-Fi/BT | WCN3990 (ath10k in mainline) | [V] |
| Cameras | rear S5K3L6 13 MP, front S5K4HA 8 MP | [D] |
| NFC | NXP PN80T/PN553 | [D] |
| Fingerprint | Goodix GW32J1 (via QSEECOM/TrustZone) | [D] |
| Launch Android | 9 (`first_api_level=28`); stock installed: 11, `T545XXS4CWJ1` | [V] |
| Stock kernel | `4.9.227-23809241` (16 Oct 2023) | [V] |

Data from `diagnostics/summary-20261204-192958.md` and later sessions on Android 17.

## Relation to the Pixel 3a / 3a XL
Same SoC (SDM670), but PMIC, panel, touch, audio codec, cameras and partitions differ.
Reusable: mainline SDM670 kernel (sdm670-mainline), base SoC DTS, Mesa freedreno.
Not directly reusable: the Pixels' Android device tree, Google vendor blobs, specific HALs.
