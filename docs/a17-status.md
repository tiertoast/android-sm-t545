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
[I] La latenza che **peggiora quando il traffico è più rado** è la firma del risparmio energetico Wi-Fi (power save):
la radio dorme tra un beacon e l'altro. Verifica: `cmd wifi force-low-latency-mode enabled` (richiede root: da `shell`
dà `SecurityException`) e confronto delle misure. `iw` non è presente nell'immagine.
