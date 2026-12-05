# Hardware SM-T545

Legenda: **[V]** verificato sul nostro tablet · **[D]** da fonti esterne · **[?]** da verificare.

| Voce | Valore | Stato |
|---|---|---|
| Modello | SM-T545 (LTE) | [D] |
| Codename | `gtactivexl` (`ro.product.device`) | [V] |
| SoC | Qualcomm SDM670 (`soc0/machine`); `ro.board.platform=sdm710` è il nome di famiglia | [V] |
| CPU | 2× Kryo 360 Gold (part 0x802) + 6× Kryo 360 Silver (0x803) | [V] |
| GPU | Adreno 615 | [D] |
| RAM | 4 GB (3,56 GiB visibili al kernel) | [V] |
| Batteria | 7600 mAh, fuel gauge SM5705 | [D klarnet2009] |
| Display | pannello HX8279, 10,1" 1920×1200 | [D klarnet2009] |
| Touch / penna | FTS1BA90 / Wacom W9019 (S Pen) | [D klarnet2009] |
| Wi-Fi/BT | WCN3990 (ath10k in mainline) | [D klarnet2009] |
| Fotocamere | posteriore S5K3L6 13 MP, anteriore S5K4HA 8 MP | [D klarnet2009] |
| NFC | NXP PN80T/PN553 | [D klarnet2009] |
| Impronta | Goodix GW32J1 (via QSEECOM/TrustZone) | [D klarnet2009] |
| Android di lancio | 9 (`first_api_level=28`); installato: 11, `T545XXS4CWJ1`, CSC ITV | [V] |
| Kernel stock | `4.9.227-23809241` (16 ott 2023) | [V] |

Dati da `diagnostics/summary-20261204-192958.md`. Le righe [D] richiedono root o i sorgenti per essere verificate.

## Parentela con Pixel 3a / 3a XL
Stesso SoC (SDM670), ma PMIC, pannello, touch, audio codec, fotocamere e partizioni sono diversi.
Riutilizzabile: kernel mainline SDM670 (sdm670-mainline), DTS di base SoC, Mesa freedreno.
Non riutilizzabile direttamente: device tree Android dei Pixel, blob vendor Google, HAL specifici.
