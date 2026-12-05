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
| Wi-Fi | ✅ | connessione reale ok. Nota: `wlan0` presente, scansione trova reti. Il modulo `qca_cld3_wlan.ko` del vendor **non si carica** (`disagrees about version of symbol module_layout`): il driver risulta comunque disponibile (probabilmente incluso nel kernel). Da approfondire |
| Bluetooth | ✅ | servizio ON |
| Audio | ✅ | ascolto verificato dall'utente |
| Batteria | ✅ | livello e stato letti (27 %, in carica) |
| Sensori | ✅ | 23 sensori hardware |
| Fotocamere | ✅ | 2 dispositivi; scatto verificato dall'utente |
| Torcia | ✅ | verificata dall'utente |
| USB / adb | ✅ | adb attivo (richiede autorizzazione RSA) |
| LTE / SIM | ❓ | non testato |
| SELinux enforcing | ❌ (non ancora) | primo avvio in permissive; prossimo passo: raccogliere i denial |

Log del primo avvio: `diagnostics/flash2-20261205/` (git-ignored).

## Prossimi passi
1. ✅ Prove manuali base (touch, audio, Wi-Fi, torcia, fotocamera). Restano: S Pen, jack cuffie, BT con un dispositivo, LTE.
2. Raccogliere i denial SELinux (`dmesg | grep avc`) → regole sepolicy → provare `AP_boot_enforcing.tar`.
3. Indagare il fallimento di `qca_cld3_wlan.ko` (CRC `module_layout`: la nostra config differisce dallo stock).
4. Valutare Android 17 (release klarnet2009 o build da sorgente) — Milestone 2.
