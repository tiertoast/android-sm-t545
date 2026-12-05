# Stato bring-up — Android 16 GSI (Milestone 1)

**2026-12-05 — PRIMO AVVIO RIUSCITO** ✅
`treble_arm64_bvN-userdebug 16 BP2A.250605.031.A3` (ponces AOSP 16) su kernel `4.9.227-23809241` compilato da noi
(clang 18, VM OrbStack), vendor stock Android 11 (VNDK 30), SELinux **permissive**. `sys.boot_completed=1`, 0 tombstone.

Legenda: ✅ verificato via adb · 👆 da verificare a mano · ⚠️ funziona con riserva · ❌ non funziona

| Area | Stato | Evidenza |
|---|---|---|
| Avvio / kernel | ✅ | animazione AOSP, boot completato |
| Display | ✅ | 1200×1920, 240 dpi, 60 Hz |
| GPU | ✅ | Adreno 615, OpenGL ES 3.2 (driver vendor stock 12/2020) |
| Touch | ✅ | uso reale (2026-12-05) |
| S Pen | 👆 | `sec_e-pen` registrato; penna non disponibile per la prova |
| Wi-Fi | ✅ | connessione reale ok. Nota: `wlan0` presente, scansione trova reti. Il driver CLD3 è **compilato dentro il kernel** (`CONFIG_QCA_CLD_WLAN=y`, come nello stock) [V]: il `qca_cld3_wlan.ko` del vendor è un residuo che non serve, il suo errore `module_layout` è innocuo |
| Bluetooth | ✅ | servizio ON |
| Audio | ✅ | ascolto verificato dall'utente |
| Batteria | ✅ | livello e stato letti (27 %, in carica) |
| Sensori | ✅ | 23 sensori hardware |
| Fotocamere | ✅ | 2 dispositivi; scatto verificato dall'utente |
| Torcia | ✅ | verificata dall'utente |
| USB / adb | ✅ | adb attivo (richiede autorizzazione RSA) |
| LTE / SIM | ❓ | non testato |
| SELinux enforcing | 👆 | denial analizzati (sotto): nessuno sembra bloccare l'avvio; da provare `AP_boot_enforcing.tar` |

Log del primo avvio: `diagnostics/flash2-20261205/` (git-ignored).

## Prossimi passi
1. ✅ Prove manuali base (touch, audio, Wi-Fi, torcia, fotocamera). Restano: S Pen, jack cuffie, BT con un dispositivo, LTE.
2. ✅ Denial SELinux raccolti e analizzati → prossimo: flash di prova di `AP_boot_enforcing.tar` (reversibile).
3. ✅ `qca_cld3_wlan.ko`: non è un problema (driver già nel kernel).
4. Valutare Android 17 (release klarnet2009 o build da sorgente) — Milestone 2.

## Analisi denial SELinux (2026-12-05, 11 min di uptime, permissive)
Raccolta: `dmesg` + `logcat -b all` → `diagnostics/selinux-20261205-1055/` (git-ignored). 1063 combinazioni distinte.

| Gruppo | Peso | Valutazione |
|---|---|---|
| `flags_health_check`, `hal_camera_default` → `open/getattr` su ogni `/dev/__properties__/*` | ~85 % | enumerazione di tutte le proprietà: rumore, in enforcing semplicemente non le vedono [I] |
| `vendor_init` → `set` su proprietà (`ro.adb.secure`, `ro.config.media_sound`, …) | 19 | mismatch tipico vendor 11 / system 16; proprietà non essenziali [I] |
| `hal_health_default` → sysfs `sm5705-charger/power_supply/otg/online`, `fuelgauge/type` | 47 | in enforcing lo stato OTG potrebbe non essere letto; livello batteria da altri nodi [I] |
| `hal_thermal_default` → `/sys/devices/virtual/sec/sec-bk-thermistor/temperature` | 38 | un sensore termico non leggibile [I] |
| `system_server` → `extcon0` (uscita display esterna), `ioctl` su `users/0.xml` | 30 | minori [I] |
| `nfc`, `secure_element` → scritture in `system_data_file` | 5 | NFC potrebbe non salvare lo stato [I] |

Nessun denial su domini indispensabili all'avvio (init, vold, zygote, surfaceflinger) → **ipotesi: l'enforcing avvia**;
la verifica richiede il flash di `AP_boot_enforcing.tar` (solo `boot`, ritorno con `AP_A16GSI_permissive.tar`).

## Differenze config kernel: stock vs nostra [V]
`extract-ikconfig` sul boot stock vs `out/.config`: rimossi solo UH/RKP/KDP/DEFEX/FIVE/PROCA/ICD,
`MODULE_SIG_FORCE`, opzioni di debug (`DEBUG_INFO`, `QCOM_RTB`, `SCHEDSTATS`, evtlog); aggiunti `BLK_CGROUP`,
`CGROUP_WRITEBACK`, LZ4 (necessari ad Android 12+). Nessuna differenza nei driver hardware.
