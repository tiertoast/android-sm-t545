# Ricerca preliminare (aggiornata al 2026-12-04)

Legenda: **[V]** verificato direttamente (API GitHub, file letti) · **[D]** dichiarato dall'autore, non verificato da noi · **[I]** ipotesi.

## 1. Scoperta principale: esiste già un port Android 16/17 per SM-T545

Autore: **klarnet2009** (account GitHub creato 2024-10, 24 repo pubblici, 1 follower, 0 stelle sui repo) [V].
Tutto il lavoro è degli **ultimi 50 giorni**, l'ultima release è di **ieri (2026-12-03)** [V].

### 1a. `klarnet2009/android_kernel_samsung_gtactivexl` — kernel stock 4.9 "pulito"
- URL: https://github.com/klarnet2009/android_kernel_samsung_gtactivexl
- Creato/pushato 2026-10-15; release `v1.0` con `boot.img` precompilati (enforcing e permissive) [V].
- Primo commit = drop Samsung `SM-T545_EUR_RR_Opensource.zip` non modificato (sha256 dichiarato
  `9131bdeb…a735`), poi 5 commit piccoli e leggibili [V: lista commit].
- Modifiche [D]: DEFEX/KDP/RKP/UH disattivati, `cpuset_v2_mode` (necessario da Android 12+), build con clang,
  stub BPF per evitare crash di `system_server` su Android 16 con kernel 4.9.
- Dichiara: GSI / LineageOS 23 (Android 16) + MindTheGapps sopra il **vendor stock Android 11**, SELinux enforcing,
  Wi-Fi, BT, camera, audio, GPS, sensori funzionanti [D].
- **Valore per noi:** dimostra che la **Strategia A (GSI + kernel stock modificato)** è praticabile, e documenta
  i due ostacoli concreti (protezioni Samsung nel kernel, mappe BPF su 4.9).

### 1b. `klarnet2009/linux-sm-t545` — Android 17 nativo su Linux mainline 6.19
- URL: https://github.com/klarnet2009/linux-sm-t545
- Creato 2026-10-28, ultimo push 2026-12-03 [V].
- Release [V]: `lkm935-preview`, `lkm937-rc` (Android 16 GSI, 2026-10-28), `a17-n41r` (2026-12-01),
  **`a17-n52r` (2026-12-03): `T545_A17N52R_AP.tar` 1,39 GiB** + guida, note di rilascio, SHA256SUMS.
- Contenuto sorgenti [V: README e albero]: 25 patch kernel sopra `gitlab.com/sdm670-mainline/linux`
  tag `sdm670-v6.19.10` (il repo base esiste, HTTP 200 [V]), `.config`, 18 moduli out-of-tree GPL
  (Venus, IPA/RmNet, Q6Voice, NFC, ISP camera, QSEECOM, fingerprint), **device tree LineageOS 24
  `device/samsung/gtactivexl`**, HAL AIDL propri (fingerprint, gatekeeper, radio, GNSS, thermal), sepolicy,
  patch a LineageOS/Mesa/libcamera, ricette di build.
- Stato dichiarato [D]: Android 17 / LineageOS 24, SELinux enforcing, Wi-Fi, BT A2DP, audio, entrambe le
  fotocamere, GPU Adreno 615 via **Mesa freedreno/turnip (Vulkan 1.3)**, decodifica HW Venus, GPS, NFC,
  sensori, impronta, USB OTG, FBE v2. Non testati: SIM reale (LTE/SMS/voce), VoLTE non supportato,
  S Pen tasto laterale, dock POGO, flash LED, Odin 3.14, partenza da stock.
- Limiti dichiarati [D]: niente Keymaster TEE (KeyMint software, niente Widevine L1, FRP non armato),
  crash firmware Venus che interrompe i video, nessuna GApps.
- Il README stesso avverte: **"non è ancora una build turnkey"** — script con percorsi del server dell'autore
  (`/build2/...`), blob proprietari da estrarre dal proprio dispositivo.
- Requisito di base [D]: firmware stock **OS4 `T545XXS4CWJ1` (Android 11, ottobre 2023)** — bootloader,
  modem e ADSP restano quelli stock.

### Valutazione di affidabilità
- **Positivo:** storia commit coerente, sorgenti GPL pubblicati, base kernel su progetto comunitario reale
  (sdm670-mainline, nato dal lavoro su Pixel 3a), limiti dichiarati con onestà, checksum pubblicati.
- **Rischi:** autore singolo, zero revisione esterna, nessuna discussione pubblica trovata (XDA/Reddit),
  binari firmati con chiavi private dell'autore → **non verificabili rispetto ai sorgenti**. Un AP tar da
  1,4 GiB di provenienza non verificata è un rischio di sicurezza (ROM non adatta a dati personali finché
  non ricostruita da sorgente).
- **Conclusione:** fonte di altissimo valore tecnico; da trattare come **riferimento e base di partenza**,
  non come prodotto fidato. Vedi `roadmap.md`.

## 2. Altre fonti
| Fonte | Esito |
|---|---|
| LineageOS ufficiale | Nessun supporto per gtactivexl [V: nessuna pagina device trovata] |
| XDA – Galaxy Tab Active Pro | Solo thread su root senza esito (https://xdaforums.com/t/galaxy-tab-active-pro-root.4147833/) |
| TweakDroid (SM-T547/T545) | Guide generiche/SEO, nessun contenuto tecnico specifico: **non affidabili** |
| SamMobile | Ultimo firmware SM-T545: `T545XXS4CWJ1`, Android 11 (https://www.sammobile.com/samsung/galaxy-tab-active-pro-lte/firmware/) |
| sdm670-mainline (GitLab) | Kernel mainline per SDM670 (Pixel 3a & co.), base del port 6.19 [V esistenza] |
| Samsung Open Source | Pacchetto kernel `SM-T545_EUR_RR_Opensource.zip` citato da klarnet2009 [D]; da scaricare noi da opensource.samsung.com |

## 3. Strumenti
| Strumento | Note |
|---|---|
| Android Platform Tools (adb) | Installato su macOS (37.0.3) [V] |
| Bifrost (`brew install --cask bifrost`) | Downloader firmware Samsung (server FUS) multipiattaforma [V cask] |
| Odin 3.14 | Flasher Samsung, **solo Windows** → PC desktop |
| wuotan (`nickelc/wuotan`, Rust) | Flasher protocollo Odin multipiattaforma, usato da klarnet2009 (versione patchata) [V esistenza] |
| Heimdall | Non più in Homebrew core; affidabilità su dispositivi recenti da verificare |

⚠️ La ricerca GitHub restituisce molti repo-esca del tipo "SamFirm Pro 2026", "Odin tool all versions"
creati di recente: **pattern tipico di malware. Non scaricarli.**

## 4. Domande aperte
- ✅ Firmware: già OS4 `T545XXS4CWJ1` (Android 11), verificato il 2026-12-04.
- ✅ Download mode: KG STATUS non bloccante, flash riusciti (vedi `firmware.md`, `flash-plan.md`).
- ✅ Bootloader binario 4 (RP SWREV B4): restare su firmware con binario 4.
