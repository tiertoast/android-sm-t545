# Stato Android 17 — release a17-n52r (Flash 4, 2026-12-05)

**Flash con Odin riuscito** (AP + USERDATA in una sessione, partendo da GSI A16 su vendor stock): primo caso noto
con Odin e con questo punto di partenza, entrambi "non testati" dall'autore [V].

`LineageOS 24.0-20261203-UNOFFICIAL-gtactivexl`, Android 17 `CP2A.260605.016`, `userdebug` con `release-keys`,
kernel `6.19.10-t545-poc-gf82d19cf0dc9-dirty`, **SELinux Enforcing**, `/data` cifrata FBE (`ro.crypto.type=file`),
`sys.boot_completed=1` [V].

Legenda: ✅ verificato via adb · 👆 da verificare a mano · ❓ non testabile ora

| Area | Stato | Evidenza |
|---|---|---|
| Avvio / SELinux | ✅ | enforcing, 0 crash di app/processi nel log del primo avvio |
| Display | ✅ | 1200×1920, 240 dpi, 60 Hz |
| GPU | ✅ | RenderEngine Vulkan (Ganesh), dispositivo Vulkan inizializzato |
| Touch / S Pen | ✅/👆 | `fts1ba90-t545` e `w9019-t545` registrati; uso reale da verificare |
| Wi-Fi | ✅ | abilitato |
| Bluetooth | ✅ | acceso |
| Batteria | ✅ | 39 %, in carica via USB, 40,0 °C |
| Sensori | ✅ | 21 sensori hardware attivi |
| Fotocamere | ✅/👆 | 2 dispositivi; scatto da verificare |
| Audio | ✅/👆 | uscita speaker attiva; ascolto da verificare |
| Jack cuffie | 👆 | `SM-T545 Headset Jack` registrato |
| Modem | ✅/❓ | baseband `EN_PACK-1.587836.9` letto; nessuna SIM inserita |
| Impronta, NFC, GPS, video HW | 👆 | dichiarati funzionanti [D] |

## Denial SELinux al primo avvio [V]
Solo 40, tutti di componenti del port, nessuno critico:
- 38 × `t545_setup` (`t545-setup.sh`, `mkdir`, `touch`, `rm`) → `capability dac_override/dac_read_search`:
  lo script di setup del port tocca file di altri utenti senza il permesso. Correzione candidata da proporre upstream.
- `vendor_init` → `getattr` su `/mnt/vendor/t545cache`; `e2fs` (`make_f2fs`) → `search` su `sysfs_devices_block`.

`dmesg` non leggibile da `shell` in enforcing (atteso). Log: `diagnostics/a17-n52r-20261205/` (git-ignored).

## Wi-Fi lento (segnalato dall'utente, 2026-12-05)
Stessa rete 5 GHz, stesso test (download 25 MB da Cloudflare, ping al router):

| | Mac | Tablet A17 |
|---|---|---|
| Download | ~46 MB/s | **~2,1-2,4 MB/s** |
| Ping router, ogni 0,2 s | 3,8 ms medi | **72-83 ms** medi (min 1,7, max 211) |
| Ping router, ogni 1 s | — | **147 ms** medi (max 300) |

[V] Driver mainline `ath10k_snoc` (WCN3990), 802.11ac a 5220 MHz, RSSI -64, Rx link 433 Mb/s, Tx link non riportato (-1).
Firmware [V]: `firmware-5.bin` ath10k + `WLAN.HL.2.0.1.c12-00006` (build 2019-03-14), `board_id 0xff`, file `cal`.

### Prove con adb root (tutte ripristinate al termine) [V]
| Prova | Ping router (medio) | Download |
|---|---|---|
| Normale | 84 ms | 2,5 MB/s |
| `cmd wifi force-low-latency-mode enabled` | 88 ms | 2,5 MB/s |
| `iw dev wlan0 set power_save off` (verificato `off` prima e dopo) | 78 ms | 2,6 MB/s |
| cpuidle profondo disattivato (solo WFI) | 100 ms | 2,5 MB/s |
| Bluetooth spento | 100 ms | 2,3 MB/s |

→ **Esclusi**: power save lato host, stati di idle della CPU, coesistenza Bluetooth.

Ritardo per pacchetto, con power save spento: `205 206 104 4 3 3 4 97 206 205 103 4 2 3 2` ms. Anche Mac → tablet
mostra lo stesso andamento (fino a 820 ms). Ritardi **multipli di ~100 ms (intervallo beacon)** che si ripetono a
cicli di ~1,6 s: i pacchetti restano fermi e vengono rilasciati a blocchi.
[I] Cause candidate: (1) il firmware WCN3990 entra comunque in risparmio energetico o va fuori canale periodicamente
(es. scansioni/roaming del firmware; `chan info: invalid frequency 0` ogni ~20-40 s nel dmesg); (2) interrogazioni
periodiche delle statistiche di collegamento da parte del framework che bloccano la coda di trasmissione;
(3) dati di calibrazione/board non adatti (`board_id 0xff`). Da approfondire nella build propria (debugfs ath10k
disattivato in questo kernel: `kconfig debug 0 debugfs 0`), e da segnalare a klarnet2009.
