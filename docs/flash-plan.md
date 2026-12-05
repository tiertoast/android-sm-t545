# Piano del primo flash

Stato: **Fase 1 completata il 2026-12-04** (root + backup). **Fase 2 pronta per il flash** (2026-12-05). Ogni passo con ⚡ scrive sul tablet e va confermato esplicitamente in chat.
Legenda: **[V]** verificato · **[D]** documentato da terzi · **[I]** ipotesi da confermare sul campo.

## Fatti alla base del piano
- Firmware sul tablet = firmware scaricato: `T545XXS4CWJ1`, bootloader S4, rollback B4 [V].
- Download mode: OEM LOCK OFF (U), FRP OFF, nessun KG STATUS, WARRANTY VOID 0x0 [V].
- `boot.img` stock ha **ramdisk = 0 byte**; `recovery.img` ha ramdisk (11,9 MB) [V, analisi header].
  → Magisk va installato in **modalità Recovery** (si avvia con root solo entrando con la combinazione tasti recovery).
- L'AP stock contiene anche `persist.img.ext4.lz4` e `userdata.img.ext4.lz4` [V]: un flash dell'AP completo
  **sovrascrive `persist`** (calibrazioni sensori/camera/Wi-Fi). Per questo il primo flash usa un AP *senza* `persist`.
- `vbmeta.img` stock: AVB, flags = 0 [V]. `scripts/vbmeta_disable.py` produce la versione flags = 3 (1 byte cambiato) [V].
- Magisk: ultima release **v31.1** (2026-10-25), github.com/topjohnwu/Magisk [V]. Procedura Samsung ufficiale:
  patch dell'intero AP, flash BL + AP patchato + CP + **CSC** (non HOME_CSC), wipe dati obbligatorio [D: docs Magisk].
- Il primo flash non ufficiale porta **WARRANTY VOID a 0x1 in modo permanente** [D]. Accettato: tablet dedicato.

---

## Fase 1 — Root con Magisk (scopo: backup di efs/persist)

### 1.1 Preparazione (nessuna scrittura sulle partizioni) — ✅ completata 2026-12-04
Risultato [V]: `firmware/patched/magisk_patched-31100_ExtLv.tar` (3,99 GB, sha256 `934a1114…1fd240c`, copia
verificata col checksum calcolato sul tablet). Contenuto: `boot.img`, `recovery.img`, `vbmeta.img` modificati;
system, vendor, dtbo, meta-data invariati; **nessun persist/userdata**.
- `recovery.img`: ramdisk Magisk (12,1 MB) + kernel patchato.
- `boot.img`: ancora senza ramdisk, kernel patchato (Magisk rimuove le protezioni Samsung).
- `vbmeta.img`: flags = 3, **identico byte per byte** a quello prodotto da `scripts/vbmeta_disable.py` (sha256 `b3bb6f48…`).

1. Sul Mac: scaricare `Magisk-v31.1.apk` **solo** da https://github.com/topjohnwu/Magisk/releases e installarlo:
   `adb install Magisk-v31.1.apk`
2. ✅ AP stock senza `persist` e `userdata` già pronto (`scripts/make-ap-nopersist.sh` → `firmware/patched/AP_nopersist.tar`):
   l'AP risultante contiene boot, recovery, system, vendor, dtbo, vbmeta, meta-data.
3. Copiarlo sul tablet **via adb, non MTP** (MTP corrompe i file grandi):
   `adb push firmware/patched/AP_nopersist.tar /sdcard/Download/`
4. App Magisk → Installa → **spuntare "Modalità Recovery"** → "Seleziona e patcha un file" → l'AP.
5. Recuperare il risultato: `adb pull /sdcard/Download/magisk_patched-31100_XXXXX.tar firmware/patched/`
6. Verificare sul Mac il contenuto del tar patchato (`tar -tvf`): deve contenere `recovery.img` modificato e `vbmeta.img`.

### 1.2 ⚡ Flash 1 (Windows, Odin 3.14)
- Opzioni Odin: Auto Reboot **sì**, Re-Partition **no**, F. Reset Time **sì**.
- Slot: **BL** = `BL_…CWJ1…`, **AP** = `magisk_patched….tar`, **CP** = `CP_…CWJ3…`, **CSC** = `CSC_OMC_OXM…` (non HOME_CSC).
- A fine flash il tablet si riavvia: **subito** tenere premuti **Power + Volume Su** fino al logo [I: combinazione
  recovery dei tablet Samsung senza Bixby], poi rilasciare. Si entra in Android con Magisk attivo.
- Primo avvio: configurazione minima, niente account. Riabilitare Debug USB. Aprire Magisk → completa la configurazione
  (riavvio automatico: anche questa volta con Power + Volume Su).
- Senza la combinazione tasti il tablet avvia Android **senza** root: è normale con Magisk in recovery.

### 1.2-bis Esito del Flash 1 [V, 2026-12-04]
- Primo tentativo Odin: `FAIL` a `SetupConnection` → nessuna scrittura. Risolto con **porta USB-C posteriore
  della scheda madre** + Odin avviato **come amministratore**. Secondo tentativo: `PASS`.
- Al primo avvio: ciclo logo → bootloader → logo, poi recovery stock con "Can't load Android system"
  (`integrity_failed`). Risolto con **Factory data reset** dalla recovery (i dati cifrati precedenti non erano
  più leggibili). Poi Android si avvia.
- `ro.boot.warranty_bit=1` (Knox scattato), `verifiedbootstate=orange`, kernel `4.9.227-23809241` patchato da Magisk.
- Avvio normale = **senza root**. Con Power + Volume Su rilasciati alla schermata del bootloader → Magisk 31.1 attivo.
- `su` da adb negato finché in Magisk → Impostazioni → Superuser non si imposta l'accesso **"App e ADB"**
  e si autorizza **Shell**. Dopo: `uid=0(root) … context=u:r:magisk:s0`.

### 1.3 Backup (sola lettura) — ✅ completato
`firmware/backup-20261204-212426/`: 51 partizioni + `efs-files.tar` (121 voci), 640 MB, `SHA256SUMS`.
Confronto hash backup ↔ partizione viva identico per efs, sec_efs, persist, modemst1, modemst2, fsg, param, steady [V].
`persist` è quello **originale** (l'AP flashato non conteneva persist).

```bash
scripts/backup-partitions.sh
```
Copia in `firmware/backup-<data>/` tutte le partizioni piccole (efs, sec_efs, persist, modemst1/2, fsg, param,
steady, boot, recovery, dtbo, vbmeta, …) con SHA-256. Fare una **seconda copia** su NAS/disco esterno.
Il backup contiene IMEI e chiavi: mai nel repository (già escluso dal `.gitignore`).

**Uscita dalla Fase 1:** backup verificato in due posti. Da qui il rischio residuo è solo "reflash", non perdita di dati unici.

---

## Fase 2 — Primo avvio Android 16 (Strategia A: GSI)

### 2.1 Preparazione — ✅ completata 2026-12-05 (tutto sul Mac)
**Ambiente di build:** OrbStack 2.2.5 + VM `t545-build` (Ubuntu 24.04 **arm64**, build nativa, 11 core / 11 GB).
Il sorgente sta sul disco ext4 della VM (`~/t545/kernel`): il disco APFS del Mac non distingue maiuscole/minuscole
e il kernel contiene file che differiscono solo per quello (es. `xt_DSCP.c` / `xt_dscp.c`).

**Kernel** [V] — `klarnet2009/android_kernel_samsung_gtactivexl` @ `a84d69af9`, compilato con `scripts/orb/build-kernel.sh`:
- Revisione dei commit: import Samsung non modificato; commit CRLF = solo fine riga (0 righe di contenuto diverse);
  Makefile (clang diretto); `cpuset_v2_mode` (4 righe); tooling; stub BPF Android 16. Nessuna modifica sospetta.
- Toolchain: clang 18.1.3 Ubuntu, binutils aarch64 native, dtc 1.7.0 (il `tools/dtc` del sorgente è un binario x86_64),
  `mkbootimg.py` AOSP. Build completa ~2 min 40 s; incrementale ~20 s.
- `.config`: UH, UH_RKP, UH_LKM_BLOCK, SECURITY_DEFEX, FIVE, MODULE_SIG_FORCE **disattivati**; BLK_CGROUP, CRYPTO_LZ4 attivi.
- Versione **`4.9.227-23809241`** esatta (vermagic `SMP preempt mod_unload modversions aarch64`): necessaria perché il
  vendor carica `/vendor/lib/modules/qca_cld3_wlan.ko` (Wi-Fi). Un `.scmversion` vuoto evita il suffisso `+`.
- Prova di provenienza contro il tarball Samsung ufficiale: **ancora da fare** (serve scaricare
  `SM-T545_EUR_RR_Opensource.zip` da opensource.samsung.com, con login).
- `boot-permissive.img` (`androidboot.selinux=permissive`) e `boot-enforcing.img`: header identico allo stock
  (verificato da `mkboot.py`), 64 MiB.

**GSI** [V] — `aosp-arm64-ab-vanilla-16.0-20250625.img.xz` (ponces/treble_aosp), sha256 `f3abc15e…6c831` = digest GitHub.
`treble_arm64_bvN-userdebug 16 BP2A.250605.031.A3`, patch 2025-06-05, ext4 2,3 GiB (partizione system 4,6 GiB).
`ro.debuggable=1`, `ro.adb.secure=0`, `persist.sys.usb.config=adb` → **adb attivo e senza autorizzazione già durante il boot**
(utile per leggere logcat anche se l'interfaccia non parte). Convertito in sparse `system.img.ext4` (andata/ritorno verificata).

**Nomi file** verificati contro il PIT `GTACTIVEXL_EUR_OPEN.pit` del CSC: `boot.img`, `vbmeta.img`, `system.img.ext4`,
`product.img.ext4`, `recovery.img`, `userdata.img.ext4` [V].

**Pacchetti Odin** in `firmware/odin-flash2/` (SHA256SUMS nella cartella):
| File | Contenuto | Uso |
|---|---|---|
| `AP_A16GSI_permissive.tar` | boot (permissive) + vbmeta flags=3 + system GSI | **Flash 2** |
| `AP_product_vuota.tar` | `product` ext4 vuoto (64 MB) | solo se il GSI va in bootloop per colpa delle app/overlay Samsung in `product` |
| `AP_boot_enforcing.tar` | boot SELinux enforcing | test enforcing (Flash 3) |
| `AP_boot_permissive.tar` | solo boot permissive (64 MiB) | ritorno rapido dal test enforcing |

### 2.2 ⚡ Flash 2
1. Download mode; Odin come amministratore, porta USB-C posteriore. Solo slot **AP** = `AP_A16GSI_permissive.tar`.
   Re-Partition spento. Auto Reboot acceso.
2. Al riavvio è atteso il passaggio dalla recovery ("Can't load Android system", i dati attuali appartengono ad
   Android 11): scegliere **Factory data reset**, poi Reboot. Se non compare: Power + Volume Su tenuti fino alla recovery.
3. Avvio **senza combinazioni di tasti** (la recovery Magisk non serve più). Primo avvio fino a 10 minuti.
4. Collegare al Mac: `adb devices` dovrebbe rispondere anche durante l'animazione → raccolta log.

### 2.3 Criteri di successo (in ordine)
1. Compare il logo Samsung + avviso bootloader sbloccato → il bootloader accetta boot e vbmeta.
2. `adb` risponde durante il boot (anche se l'interfaccia non parte) → si raccolgono `logcat` e `dmesg`.
3. Avvio dell'interfaccia Android 16.
4. Checklist hardware: display, touch, Wi-Fi, audio, batteria, sensori, fotocamere, BT → `docs/bringup-status.md`.

### 2.4 Se non parte
- Bootloop prima dell'animazione → `AP_product_vuota.tar`, poi factory reset.
- Qualsiasi blocco → ripristino: `firmware/odin-rescue/` (vedi Procedura anti-bootloop). Il backup di efs/persist esiste.

---

## Fase 2-bis (alternativa) — Release Android 17 di klarnet2009
Flash della release `a17-n52r` (`T545_A17N52R_AP.tar` + `T545_A17_userdata_wipe.tar` + vbmeta flags=3) come
**test esplorativo** sul tablet vuoto, per misurare cosa funziona. Binari di terzi non verificabili: niente account
personali finché non è ricostruita da sorgente. Da decidere dopo la Fase 2.

---

## Procedura anti-bootloop (valida in ogni fase)
1. **Entrare in Download mode da qualsiasi stato** (anche schermo nero o bootloop): cavo USB collegato al PC,
   tenere premuti **Volume Giù + Volume Su** a lungo (fino a 60–90 s) senza toccare Power [D klarnet2009].
   In alternativa, durante un riavvio: Volume Giù + Power ~7 s per spegnere/riavviare, poi subito Volume Giù + Volume Su.
2. **Ripristino completo stock** (Odin): BL + AP stock + CP + CSC (`CSC_OMC_OXM…`, wipe dati).
   ⚠️ L'AP stock sovrascrive `persist`: dopo un ripristino stock completo, rimettere il `persist` del backup
   (richiede root) oppure usare l'AP senza persist.
3. **Ripristino parziale** (ROM non parte ma il resto è sano): AP con soli `boot.img` + `vbmeta.img` + `system` stock.
4. Uscita dalla Download mode senza flash: Volume Giù + tasto laterale > 7 s.
5. Mai flashare un vbmeta vuoto, mai immagini raw nello slot di un `.img.ext4` (Download mode si blocca) [D klarnet2009].
6. Mai usare Re-Partition / file PIT in Odin.

## Script
| Script | Stato |
|---|---|
| `scripts/diagnose.sh` | ✅ usato |
| `scripts/vbmeta_disable.py` | ✅ provato sul vbmeta stock (offset 120: 0 → 3) |
| `scripts/backup-partitions.sh` | ✅ sintassi verificata, da eseguire dopo la Fase 1 |
| `scripts/make-ap-nopersist.sh` | ✅ eseguito: `firmware/patched/AP_nopersist.tar` (sha256 `359be74d…7809e`), senza persist/userdata |
| `scripts/orb/build-kernel.sh` | ✅ build kernel + boot.img nella VM OrbStack sul Mac |

## Flash 3 — test SELinux enforcing (preparato 2026-12-05)
- Solo partizione `boot`: system, vendor e dati restano intatti, **nessun factory reset**.
- `AP_boot_enforcing.tar` (boot sha256 `47d4444b…`): stessa cmdline del permissive senza `androidboot.selinux=permissive` [V].
- Odin: solo slot AP, Auto Reboot sì, Re-Partition no.
- Esito atteso: avvio normale, `getenforce` = `Enforcing`; poi raccolta denial e prova delle funzioni.
- Se non avvia (bootloop oltre ~5 min): Power+VolGiù 7 s fino allo spegnimento, poi Power+VolGiù+VolSu con cavo collegato →
  Download mode → `AP_boot_permissive.tar` (boot sha256 `988bf252…`).
