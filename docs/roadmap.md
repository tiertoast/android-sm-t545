# Fattibilità e strategia

## Verdetto (2026-12-04)
**Fattibile, con probabilità alta.** Non per ipotesi: un altro sviluppatore ha pubblicato negli ultimi
50 giorni sia un kernel 4.9 adattato per GSI Android 16, sia un port **Android 17 / LineageOS 24 su Linux
6.19 mainline** per questo esatto modello, con sorgenti GPL/Apache (vedi `research.md`).
Il progetto cambia natura: da "porting da zero" a **riproduzione, verifica e miglioramento** di un lavoro
esistente non ancora revisionato.

## Stato milestone (2026-12-05)
- **M0 Discovery** ✅ — diagnostica, firmware stock, backup partizioni (`firmware.md`, `flash-plan.md`).
- **M1 Proof of Concept** ✅ — Android 16 GSI avviato sul kernel 4.9 compilato da noi (`bringup-status.md`).
- **M2 Hardware bring-up** in corso — SELinux enforcing, modulo Wi-Fi vendor, S Pen, BT, LTE; poi Android 17.

## Confronto strategie

| | A – GSI su kernel 4.9 stock | B – ROM dedicata (device tree LOS 24 di klarnet2009) | C – Kernel mainline 6.19 |
|---|---|---|---|
| Android raggiungibile | 16 (17 incerto) | **17** | 17 (abbinato a B) |
| Lavoro richiesto | basso | alto (build LineageOS ~300 GB, Mesa, libcamera) | già fatto in gran parte |
| Funzionalità hardware | blob vendor stock (camera, modem Samsung) | driver open + HAL custom | idem |
| Sicurezza | kernel compilabile da noi | da noi se ricompiliamo | da noi |
| Rischio | basso | medio | medio |
| Primo avvio | **settimane → giorni** | settimane | — |

## Strada raccomandata

### Fase 0 — Discovery ✅ completata 2026-12-04
1. ✅ Diagnostica eseguita (2026-12-04): Treble, A-only, SAR, VNDK 30, nessuna `super`, `system` 4,6 GiB.
2. ✅ Firmware già `T545XXS4CWJ1` (base richiesta dai port noti), CSC ITV, bootloader sbloccato, `warranty_bit=0`.
   ⚠️ Il primo flash di immagini non Samsung farà scattare Knox in modo permanente (irrilevante per un tablet
   dedicato al progetto, ma da accettare consapevolmente).
3. Scaricare firmware stock (Bifrost) e predisporre Odin sul PC Windows.
4. Clonare (fuori repo, `kernel/src/`) i due repository klarnet2009 e il drop Samsung ufficiale;
   **verificare** che il primo commit del kernel 4.9 corrisponda byte per byte al tarball Samsung.

### Milestone 1 — Primo avvio (PoC)
Opzione consigliata in due tempi:
- **1a, rapida e reversibile:** stock OS4 → vbmeta disabilitato → `boot.img` del kernel 4.9 *compilato da noi*
  → GSI Android 16 di provenienza nota (TrebleDroid). Valida tutta la catena flash/ripristino a basso rischio.
- **1b:** flash della release `a17-n52r` (Android 17) **come test su un dispositivo senza dati**, per
  misurare cosa funziona realmente. Accettabile perché il tablet è vuoto, ma da non usare con account reali
  finché non ricostruita da sorgente.

### Milestone 2+ — Build riproducibile da sorgente
- Kernel 6.19 + 18 moduli: compilabili nella VM OrbStack sul Mac (come il kernel 4.9).
- LineageOS 24 completo: ~300+ GB disco, 32 GB RAM sufficienti con `-j8`…`-j12` + swap/zram 32 GB.
  Lo SSD Windows da 1 TB basta se dedicato; il MacBook (512 GB, ARM) **non** è adatto alla build AOSP.
- Rendere gli script di klarnet2009 portabili (rimuovere percorsi `/build2/...`), poi build e firma con
  **chiavi nostre**.
- Contribuire upstream (issue/PR) le correzioni: il progetto originale ha un solo sviluppatore.

### Milestone 3-5
Seguire le aree "non testate" dichiarate: SIM/LTE reali, S Pen, dock POGO, Keymaster TEE, crash Venus,
autonomia/sospensione.

## Decisioni da prendere con l'utente
- Accettare di flashare binari di terzi (Milestone 1b) o solo build fatte in casa.
- Priorità: Android 17 "il prima possibile" vs. catena interamente verificata.
