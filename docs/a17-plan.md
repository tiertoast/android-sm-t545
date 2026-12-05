# Milestone 2 — Android 17 (piano, 2026-12-05)

Legenda: **[V]** verificato da noi · **[D]** dichiarato da klarnet2009 · **[I]** ipotesi.

## Perché non continuare con la GSI Android 16
- SELinux enforcing fallisce con la GSI vanilla (`netbpfload-missing`, vedi `bringup-status.md`) [V].
- Il kernel 4.9 è troppo vecchio per Android 16/17 (BPF, crash di `system_server` sulle disinstallazioni [D]).
- Il port Android 17 di klarnet2009 usa **Linux 6.19 mainline** e un vendor ricostruito: risolve entrambi alla radice [D].

## Stato del port (release `a17-n52r`, 2026-12-03)
| Voce | Dettaglio |
|---|---|
| File | `T545_A17N52R_AP.tar` 1,39 GiB (boot + system + vendor, EROFS) e `T545_A17_userdata_wipe.tar` 1 MiB [V] |
| SHA-256 AP | `885d73f7b7085752f767eee3eb140a47627e7eedfa304f409f731300509f920f` [D: da INSTALL.md/SHA256SUMS] |
| Funziona [D] | SELinux enforcing, Wi-Fi, BT A2DP, audio, entrambe le fotocamere, GPU Vulkan 1.3, GPS, NFC, 21 sensori, impronta, OTG, FBE v2 |
| Non testato [D] | SIM reale (LTE/SMS/voce), VoLTE non supportato, **Odin 3.14**, **partenza da stock OS4**, S Pen tasto laterale, dock POGO, flash LED |
| Limiti [D] | niente Keymaster TEE (KeyMint software, FRP non armato, no Widevine L1), crash firmware Venus che interrompe i video, niente app Google |
| Firma | APK e APEX firmati con **chiavi private dell'autore** [D] → aggiornamenti futuri solo da lui; non verificabile rispetto ai sorgenti |
| Popolarità | 0 stelle, 0 fork, 1-2 download per file [V] → nessuna verifica indipendente |

## Due strade (si possono fare entrambe, in ordine)

### 2a — Prova della release (rapida, tablet senza dati)
Scopo: misurare cosa funziona davvero su **questo** tablet prima di investire settimane nella build.
1. Scaricare release e `SHA256SUMS`, verificare l'hash (chiedere conferma: download 1,4 GiB).
2. Odin (una sola sessione Download mode): `T545_A17N52R_AP.tar` nello slot **AP**, `T545_A17_userdata_wipe.tar`
   nello slot **USERDATA**; Auto Reboot sì. Il `vbmeta` con flag 3 è già sul tablet (Flash 1) [V].
3. Primo avvio: formattazione `/data` cifrata, procedura guidata LineageOS. **Mai** `adb shell tradeinmode evaluate`.
4. Test: lista hardware di `bringup-status.md` + S Pen, SIM, jack.
- Rischi: Odin non testato dall'autore (formato tar standard Samsung, [I] dovrebbe funzionare); binari non verificabili →
  **nessun account personale** su questa build.
- Ritorno: Odin con il firmware stock completo (`firmware/odin-rescue/`: BL, AP_nopersist, CP, CSC) [V file presenti];
  poi eventualmente di nuovo GSI. Dopo 3 avvii falliti la release mostra schermo nero (`18d1:4ee0`) → Download mode con
  Vol Giù + Vol Su per 60-90 s.

### 2b — Build da sorgente con chiavi nostre (lunga)
- Sorgenti: `klarnet2009/linux-sm-t545` (`android/`, `boot/`, `kernel/`, `build-recipes/`) [V struttura].
- Kernel 6.19 + 18 moduli + stage-1 boot: VM OrbStack sul Mac (arm64, come il 4.9).
- LineageOS 24 + Mesa + libcamera: **PC Windows con WSL2 x86_64**, ~300+ GB, 32 GB RAM con swap.
- Lavoro: rendere portabili le ricette (percorsi `/build2/...`), generare chiavi nostre, confrontare il risultato
  con la release (stessa lista file / stesse funzioni).

## App Google (requisito dell'utente)
- La release `a17-n52r` **non** ha app Google [D] e non si possono aggiungere dopo: `system` è EROFS (sola lettura,
  compresso) e per questo tablet non esiste una recovery custom per installare pacchetti zip [I].
- MindTheGapps ha un ramo Android 17 (`cinnamonbun`) in `MindTheGapps/vendor_gapps`, aggiornato il 2026-11-27 [V].
  → Le app Google si ottengono **integrandole nella nostra build LineageOS 24** (2b).
- [I] Con bootloader sbloccato Play Integrity non passa: Play Store funziona (eventuale registrazione del dispositivo
  come "non certificato"), alcune app bancarie/streaming potrebbero rifiutarsi.

## Flash 4 — release a17-n52r (preparato 2026-12-05)
- Download verificato: 5/5 file `OK` con `SHA256SUMS` [V]. AP tar: `boot.img` (ANDROID!, 64 MiB), `system.img.ext4`
  (sparse, 1,19 GiB espansa ≤ 4704 MiB), `vendor.img.ext4` (sparse, 136 MiB ≤ 896 MiB); wipe tar: solo
  `userdata.img.ext4` (1 MiB di zeri) [V].
- Odin, **una sola sessione**: AP = `T545_A17N52R_AP.tar`, USERDATA = `T545_A17_userdata_wipe.tar`, Auto Reboot sì.
- Ritorno: firmware stock completo da `firmware/odin-rescue/` (BL, AP_nopersist, CP, CSC), poi se serve GSI.
