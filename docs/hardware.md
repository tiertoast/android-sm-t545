# SM-T545 hardware

Legend: **[V]** verified on the test tablet · **[D]** from external sources including the [original port](../README.md#credits) · **[?]** to be checked.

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

## Radio addresses

[V] The default Android 17 board DTB has six zero bytes each for
`local-bd-address` and `local-mac-address`. Stage 1 reads the last valid
`androidboot.serialno=` token in the bootloader's `/chosen/bootargs`.
The parser accepts 4–24 ASCII letters, digits, hyphens or underscores.
It returns the number of bytes copied. Only a successful copy triggers
derivation. Missing or invalid input leaves both zeros and the serial
fallback `1234567`. The stub never hashes that fallback on its own.

[V] In `boot/stage1/radio.h`, each SHA-256 input is the ASCII domain,
one zero byte and the exact case-sensitive serial bytes without padding.

| Radio | Domain | Mapping [V] |
|---|---|---|
| Bluetooth | `t545-bt-v1` | First six digest bytes in display order. Skip all-zero or all-FF groups in six-byte steps. Reverse the chosen bytes for the little-endian DT property. |
| Wi-Fi | `t545-wifi-v1` | First six digest bytes in display order. Set byte 0 to `(byte0 & 0xfc) \| 0x02` for local unicast. |

[V] The same token produces the same pair across builds. These are derived
identifiers, not a recovery of factory addresses. A repeated serial gives
the same pair and truncation permits collisions. The stub traces the action
without logging the token or either address.

### Zero-address handling in the kernel

[V] Source inspection of the patched `sdm670-v6.19.10` tree at base
`f82d19cf0dc95063d6f7fb557099cd6fa6eadcd0` in t545-build found the following paths.

- [V] `drivers/bluetooth/hci_qca.c:1973–1981,2023,2067–2071,2392–2393`
  sets up WCN3990 and selects the address writer. The board does not request
  the broken-byte-order quirk. `drivers/bluetooth/btqca.c:427–431,717–742,998`
  compares the controller address with the NVM tag when there is no public
  override. A match requests the DT property. A different controller address
  can remain in use even when a DT value exists.
- [V] `net/bluetooth/hci_sync.c:3593–3608,5003–5041` ignores an all-zero
  property. If the invalid-address condition remains, the controller starts
  with `HCI_UNCONFIGURED`. Zero does not cause automatic Bluetooth randomization.
- [V] `drivers/net/wireless/ath/ath10k/core.c:3452` uses `device_get_mac_address`.
  `net/ethernet/eth.c:559–570,595–617` checks firmware properties then NVMEM.
  `include/linux/etherdevice.h:205–210` rejects zero and multicast.
  The separate `of_get_mac_address` path also rejects zero and tries NVMEM
  (`net/core/of_net.c:50–59,88,126–145`).
- [V] Under `drivers/net/wireless/ath/ath10k/`, `wmi-tlv.c:760` dispatches
  the ready event. If the address is still zero, `wmi.c:5770–5771` copies
  the firmware value. Only a remaining invalid value triggers a random local
  unicast address in `mac.c:10029–10033` and `include/linux/etherdevice.h:237–242`.
  [I] Such a fallback may change on reboot. Actual controller behavior still
  needs the [owner checks](current-state.md#radio-checks-after-installation).

[V] The kernel build compiles a separate board DTB but exports the raw
`Image` and modules. The boot builder compiles its own board from `boot/a17/`
and appends stock dt0 for the bootloader. The vendor manifest contains no
kernel DTB. The imported patch 0001 therefore remains unchanged.
