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

### Kernel nostro con debugfs ath10k (2026-12-05, `AP_A17_boot_wifidebug2.tar`) [V]
- Avvio regolare (SELinux enforcing). `fw_stats`: su ~205 MPDU in coda **235 "Excessive retries"** e 67 scartati per
  troppi tentativi → il problema è la **trasmissione**. ANI e power save non cambiano nulla.
- `/dev/t545fw/ath10k/WCN3990/hw1.0/board.bin` → `/vendor/firmware_mnt/image/bdwlan.bin` (`9bdf7859…`), cioè la board
  data **generica Qualcomm** della partizione modem (creato da `t545-modem.sh`).
- Lo stock Samsung usa invece la **sua** board data: `/vendor/firmware/wlan/qca_cld/bdwlan.bin` (`5c4057ba…`), diversa,
  più `WCNSS_qcom_cfg.ini` con `gSetTxChainmask1x1=1`, `gSetRxChainmask1x1=1`, `TxPower2g=10`, `TxPower5g=10` (ignorato da ath10k).
- Ricaricare la board data a caldo (`simulate_fw_crash assert`) **non si può**: il firmware Wi-Fi gira nel modem, il
  riavvio del modem fallisce (`port failed halt`) e resetta il SoC → riavvio del tablet. Nessun danno.
- Prova: `scripts/orb/a17-initramfs-bdf.sh` mette la board data Samsung nell'initramfs e la fa usare da `t545-modem.sh`
  (toglie anche la chiave adb dell'autore e 42 file `*.before_*`): `AP_A17_boot_wifidebug_bdfsamsung.tar`.

### Esito prova board data Samsung + antenne (2026-12-05) [V]
- Il flash di `AP_A17_boot_wifidebug_bdfsamsung.tar` non ha effetto sul Wi-Fi: in Android 17 il link `board.bin` lo crea
  `/vendor/bin/t545-setup.sh modem` (riga 38, → `/vendor/firmware/apnhlos/image/bdwlan.bin`), non `t545-modem.sh`
  dell'initramfs (quello vale per la GSI A16). Lo script initramfs-bdf resta utile solo per togliere la chiave adb.
- Prova a caldo **riuscita senza riavvio**: copiata la board data Samsung in `/dev/t545fw/.../board.bin`
  (tmpfs, contesto `t545_fw_file`), poi `unbind`/`bind` di `ath10k_snoc` (18800000.wifi) e Wi-Fi spento/acceso da
  `cmd wifi`. Il modem non si resetta (a differenza di `simulate_fw_crash`). Tutto si annulla al riavvio.

| Configurazione (5 GHz ch44 80 MHz, -68/-74 dBm) | download | ping gateway medio | Excessive retries fw |
|---|---|---|---|
| board generica, 2 antenne (riferimento) | 2,1–2,3 MB/s | 84 ms, 5% persi | molto alti |
| board Samsung, 2 antenne | 2,1–2,3 MB/s | 80 ms | +15 500 in ~70 s |
| board Samsung, 1 antenna (`iw phy set antenna 1 1`, come `gSetTxChainmask1x1`) | 2,2 MB/s | 93 ms | +10 700 |
| idem + `power_save off` | 2,4–2,5 MB/s | 72 ms | +9 700 |
| board Samsung, 1 antenna, 2,4 GHz ch6 | 1,3–1,5 MB/s | 85 ms | +13 100 |

Conclusione: **né la board data, né il numero di catene, né il power save spiegano la lentezza.** Il ping al gateway
resta a gradini di ~100 ms (= intervallo beacon) e il firmware conta migliaia di ritrasmissioni, mentre mac80211
vede `tx retries 0 / tx failed 0`. Ipotesi rimaste [I]: interazione driver mainline ↔ firmware
`WLAN.HL.2.0.1.c12-00006` (2019) sul percorso TX/HTT, o gestione delle code/credit nel modem. Da segnalare all'autore.

### Indagine latenza (2026-12-05, dopo) [V salvo dove indicato]
- Il ritardo c'è **in entrambi i versi**: ping tablet→router e Mac→tablet a gradini di ~103/206 ms (il Mac→router: 3–10 ms).
- Le risposte arrivano su una griglia di ~100 ms (= intervallo beacon 102,4 ms), con schema periodico regolare.
- Non cambia con: potenza TX 10 dBm, rate fissi (VHT MCS 0–4, legacy 6–24), 1 antenna, `power_save off`,
  modalità aereo (niente SIM: LTE non c'entra), nessuna scansione in corso (`iw event` vuoto).
- Regolatore 3.3 V ch0 (ldo19) a 3,0 V: stesso valore che sceglierebbe lo stock (`qcom,vdd-3.3-ch0-config` 3,0–3,312 V).
- Ipotesi principale [I]: il firmware WCN3990 resta in power save verso l'AP (l'AP trattiene i frame fino al beacon)
  anche quando ath10k chiede `WMI_STA_PS_MODE_DISABLED`. Da verificare con i log WMI di ath10k (serve `ATH10K_DEBUG`,
  ma il margine nella regione kernel è ~1,5 KB: va liberato spazio togliendo altro dalla config).
- Da verificare anche [I]: board data Samsung caricata a freddo (al boot) invece che a caldo, via `t545-setup.sh`.

### Log driver (kernel `AP_A17_boot_wifilog.tar`, ATH10K_DEBUG) — causa trovata [V]/[I]
- `iw set power_save off` → ath10k manda `WMI psmode disable` [V], ma il ritardo resta.
- Log HTT di un ping (1 s di intervallo): invio → `tx completion` (status ACK) dopo **~102 ms** in metà dei casi, e
  risposta ricevuta **~103 ms** dopo in altri: entrambi i versi aspettano un intervallo di beacon [V].
- Il firmware dichiara `WMI_SERVICE_QPOWER` (power save Qualcomm a PS-Poll) [V]; ath10k mainline non lo configura mai [V].
  Lo stock Samsung usa `gEnablePowerSaveOffload=2` (power save in firmware con QPower) e qcacld lo spegne/accende
  insieme al power save [D, codice qcacld].
- Ipotesi [I]: QPower resta attivo con `psmode disable` → il chip si sveglia solo ai beacon.
- Patch nostra `kernel/patches-t545/0101-ath10k-wcn3990-qpower-param.patch`: manda `WMI_STA_PS_ENABLE_QPOWER`
  (id 6) a ogni cambio di power save; parametro `ath10k_core.qpower` (0 off predefinito, 1 on, -1 come upstream).
  Kernel di prova `AP_A17_boot_qpower.tar` (sha256 `8aaf0437…`).

### Prova QPower (kernel `AP_A17_boot_qpower.tar`, 2026-12-05) — esclusa [V]
- Il comando `WMI_STA_PS_ENABLE_QPOWER` parte senza errori (log `mac vdev 0 qpower 0`), ma ping e velocità non cambiano:
  QPower off+PS off 2,4–2,7 MB/s con gradini 0/103/206 ms; QPower on 2,1–2,3 MB/s. Patch lasciata con default -1
  (comportamento upstream) e parametro `ath10k_core.qpower` per prove future.
- Interrupt WLAN_CE (campionati da `/sys/kernel/irq/N/per_cpu_count`): a riposo arrivano **a raffiche ogni ~102 ms**
  (= beacon) e attorno a un ping non ce n'è uno a +5 ms: il pacchetto arriva al processore in ritardo perché è il
  **firmware/modem** a consegnarlo solo al risveglio periodico, non il driver Linux a leggerlo tardi [V, risoluzione 10 ms].
- Nessun errore A-MSDU/`rx_confused` durante i download [V].
- Ipotesi successive [I]: il Q6 del modem (che esegue il firmware WLAN) va in power collapse tra un beacon e l'altro
  per mancanza di un voto (CX/XO/interconnect) che il driver downstream `icnss` faceva; serve un confronto con il
  kernel Samsung (GSI A16 con kernel 4.9) sullo stesso router per avere un riferimento hardware.

### Ripresa indagine (2026-12-10, build con kernel 6.19 `#9`) [V salvo dove indicato]
- **Router di casa (5 GHz, ch44, 80 MHz, -71 dBm):** ping al gateway 156 ms medi (min 2,5, max 818), sempre a gradini di ~100 ms.
- **U-APSD esclusa:** in mainline `IEEE80211_DEFAULT_UAPSD_QUEUES` vale 0 e ath10k la usa solo se mac80211 la chiede.
- **Clock RF escluso:** `rf_clk2` è acceso (contatore 1, consumatore `18800000.wifi`), come nei DT sdm845/sdm670 mainline. Il DT Samsung non vota nessun clock RF.
- **Hotspot iPhone (2,4 GHz, HT20, -39 dBm), power save del tablet attivo:** ping 20 ms medi (min 6, max 45), **nessun gradino da 100 ms**.
  → Il chip e il firmware possono andare veloci. Il problema compare solo con il router di casa.
- Il router  è **Wi-Fi 6 (HE)**, annuncia **u-APSD** e 802.11k, e fa band steering tra 2,4 e 5 GHz. L'hotspot iPhone è HE ma senza u-APSD.
- Ipotesi [I]: incompatibilità tra il firmware WCN3990 (2019, Wi-Fi 5) e questo router. Gli indizi sono le migliaia di "Excessive retries" e le conferme di trasmissione dopo ~102 ms già viste: il router riceve male o tardi le trasmissioni del tablet.
- **Prove da fare sul router:** disattivare temporaneamente Wi-Fi 6 (802.11ax), WMM power save/U-APSD, band steering. Poi provare con un altro router o AP Wi-Fi 5.

## Da fare in futuro (rimandati, 2026-12-05)
- **Wi-Fi lento**: **messo da parte su decisione dell'utente (2026-12-10).** Sull'hotspot iPhone il Wi-Fi va bene; la lentezza
  compare solo col router di casa (Wi-Fi 6). Da riaprire solo se ricapita con altre reti (ufficio, fuori casa).
- **Schermate di avvio** (richiesta utente):
  1. schermata del bootloader sbloccato in cui bisogna premere per proseguire;
  2. schermata "Samsung Galaxy…" con le frasi rosse sulla sicurezza al centro.
  Da studiare [I]: grafica in `up_param` (immagini jpg del bootloader) e/o firma `SEANDROIDENFORCE` in coda al boot.img
  (assente sia nella release sia nei nostri boot.img [V]). `up_param` è una partizione del bootloader: niente modifiche
  senza analisi, backup verificato e conferma esplicita.

## Riavvio improvviso durante lo sblocco con impronta (2026-12-07)

- Sintomo [V]: durante lo sblocco il tablet si resetta senza panic; stage1 mostra "previous boot did not end in a clean
  reboot". Console ramoops: nessun errore del kernel prima del reset. pmsg ramoops (logcat del boot precedente): ultime
  righe = autenticazione impronta (`bauth_TLC_Communicator: Call FP cmd 0x6`, `onAcquired(7, 9002)`).
- Indizio [V]: ~5 min prima, `t545-qseecom: TA (app_id=17) non-listener INCOMPLETE: res=1 type=0x0 data=0x0`.
- Codice [V]: `qsee_handle_listener_loop()` di `t545-qseecom.c` restituisce `-EIO` su INCOMPLETE con `resp_type` diverso
  da `QSEOS_LISTENER_ID`, senza rispondere a TZ. Il qseecom stock 4.9 (`__qseecom_process_incomplete_cmd`) usa sempre
  `resp->data` come id listener e, se il listener non esiste, risponde comunque a TZ con
  `QSEOS_LISTENER_DATA_RSP_COMMAND` + `QSEOS_RESULT_FAILURE`.
- Ipotesi [I]: la TA resta bloccata in TrustZone; la chiamata impronta successiva blocca il secure world e il watchdog
  APSS (`17980000.watchdog`, alimentato dal kthread `watchdogd`) o TZ resettano il SoC.
- Correzione: `kernel/patches-t545/modules/0201-t545-qseecom-answer-non-listener-incomplete.patch` (comportamento stock).
  Da provare: sblocchi ripetuti con impronta; nel log deve comparire "answering TZ with FAILURE" e nessun reset.
- Prova dal vivo della patch 0201 (modulo sostituito a caldo, 2026-12-07) [V]: il caso si ripete spesso (app_id 17 e 21,
  irq_retries 12 e 7, sempre > 0). TZ **rifiuta** la risposta listener id 0 (`SMC failed ... cmd=3 a0=-2`, EINVAL_ARG):
  INCOMPLETE con type=0/data=0 non è una richiesta di listener. La patch 0201 non risolve; esito pratico uguale a prima.
- Osservazioni per la prossima analisi [V]: il loop SMC su `QCOM_SCM_INTERRUPTED` è identico a `__scm_call_armv8_64` stock;
  in tutti i casi visti `irq_retries > 0`; l'HAL impronta carica/scarica la TA securefp a ogni operazione (app_id crescenti).
  Da confrontare: serializzazione stock (`app_access_lock` globale per tutta l'operazione, `app_block_wq`) vs
  `app_lock`/`scm_lock` del modulo nostro; gestione stock di load/unload concorrente con una send in corso.
- Patch 0201 disattivata (`.patch.off`): TZ la rifiuta, non va nelle build finché il caso non è capito.
- Effetto collaterale della prova a caldo [V]: riavviare `vendor.gatekeeper-t545` da solo perde la SharedSecret concordata
  al boot (SoftSharedSecret), il PIN viene rifiutato fino al riavvio. Prove future sul gatekeeper: solo con riavvio completo.
- Separato [V]: la connessione USB al Mac cade da sola più volte (tablet acceso, nessun riavvio); da indagare
  (`t545-usb-recover`, runtime PM USB).

### Causa trovata: chiamate SMC sovrapposte (2026-12-07) [V]
- kprobe su `__scm_smc_call` (qcom_scm) e `qsee_smc_raw` (t545-qseecom): l'unico INCOMPLETE della prova (irq_retries=56)
  arriva 4 ms dopo una SMC del kworker GPU (`svc=6 cmd=1` is_call_available + `svc=12 cmd=27`
  `qcom_scm_set_gpu_smmu_aperture`) partita su un'altra CPU mentre la chiamata securefp era in corso; quella SMC GPU dura
  2,7 ms invece di 0,2 (TZ occupato).
- Stock 4.9: tutte le SCM (qseecom compreso) sotto un unico `scm_lock` globale. Mainline: `qcom_scm_lock` in
  `qcom_scm-smc.c`, ma t545-qseecom usa solo il suo `scm_lock` privato → SMC sovrapposte.
- Prova a caldo con il modulo che prende `qcom_scm_lock` (indirizzo da kallsyms): 0 INCOMPLETE in ~200 s di sblocchi,
  8 SMC GPU arrivate durante una chiamata securefp hanno atteso (max 145 ms). La prova a caldo però manda in confusione
  biometria/keyguard (lockout continuo, PIN rifiutato) → riavvio. Le prove sui servizi di sicurezza si fanno solo da build.
- Correzione definitiva: `kernel/patches-t545/0102-qcom-scm-export-smc-lock-for-t545-qseecom.patch` (esporta
  `qcom_scm_smc_lock/unlock`) + `kernel/patches-t545/modules/0202-t545-qseecom-share-qcom-scm-lock.patch`.
  Il modulo richiede il kernel con 0102: `boot.img` e vendor vanno flashati insieme.
  Boot: `boot-a17-scmlock.img` (sha256 `d10d8857…`), modulo `t545-qseecom.ko` (sha256 `5129971c…`).

### Prova della correzione nella build (2026-12-10) [V]
Build di diagnosi con kernel `#9 Dec 7 11:35` (patch 0102) e `t545-qseecom.ko` `5129971c` (patch 0202). L'utente ha fatto circa 20 blocchi/sblocchi con l'impronta, anche ravvicinati.
- **Nessun riavvio:** stesso `boot_id` prima e dopo la prova.
- **Nessun `INCOMPLETE`** nei log.
- **Sblocchi registrati con successo:** almeno 11, tra 06:40 e 06:41. Gli altri sono fuori dal log: la USB è caduta allo spegnimento dello schermo e il buffer di logcat si è riempito.
- **Unici errori:** tre `code 5` (CANCELED), quando il PIN ha annullato l'autenticazione in corso. È un comportamento normale.
- **Esito:** la causa (SMC sovrapposte) è confermata dal fatto che con il lock condiviso il riavvio non si presenta. Da tenere d'occhio nell'uso quotidiano.

## USB che si scollega a schermo spento (2026-12-10)
- **Causa [V]:** a schermo spento Android manda il tablet in sospensione s2idle (`PM: suspend entry (s2idle)` ogni ~0,4 s) anche col cavo collegato al Mac.
  - dwc3 si sospende (`dwc3-qcom-legacy a6f8800.usb: port-1 HS-PHY not in L2`) e il Mac vede sparire il dispositivo.
  - Il driver downstream `dwc3-msm` tiene un wakeup source finché c'è una sessione USB; mainline no.
  - `t545-usb-recover` (klarnet2009) recupera solo le connessioni bloccate, non impedisce la sospensione.
  - `/sys/power/wake_lock` non c'è (`CONFIG_PM_WAKELOCKS` spento), quindi niente soluzione lato userspace.
- **Patch `0103-usb-gadget-hold-wakeup-while-configured.patch`:** in `udc/core.c` un wakeup source `usb_gadget_configured` resta attivo solo finché l'host ha configurato il gadget.
  - Un caricatore da muro non arriva mai a CONFIGURED; un host sospeso passa a SUSPENDED e rilascia.
  - Kernel di prova `firmware/odin-flash6/AP_A17_boot_usbwake.tar`, con solo boot.img. Ripristino: `AP_A17_boot_ripristino_scmlock.tar`.
- **Esito [V] (kernel `#10 Dec 10 21:20`):** il wakeup source `usb_gadget_configured` è attivo col Mac collegato. Con lo schermo spento (`mWakefulness=Asleep`) per oltre un minuto ci sono 0 `PM: suspend entry` e adb resta sempre collegato.
  - Da verificare: col cavo staccato la sospensione deve tornare. Basta controllare `dmesg | grep "suspend entry"` al ricollegamento.

### Trasferimenti USB grandi che si bloccano (2026-12-10) [V]/[I]
- **Sintomo [V]:** `adb pull` e `adb exec-out` si fermano dopo ~180 KB. adbd registra `UsbFfs: connection terminated: read N failed with error Broken pipe`, cioè l'host resetta l'endpoint. Poi l'adb del Mac non vede più il tablet finché non si riavvia il server (`adb kill-server`). Comandi brevi e logcat funzionano. Il collegamento è high-speed (USB 2).
- **Confronto col DT Samsung [V]:** il nodo `dwc3@a600000` downstream ha `tx-fifo-resize`, `snps,has-lpm-erratum`, `snps,hird-threshold` e `qcom,dwc-usb3-msm-tx-fifo-size`. Il nostro ha solo `dis_u2_susphy`/`dis_enblslpm`.
- **Prova:**
  - Al DTB scheda della release abbiamo aggiunto `tx-fifo-resize` e `snps,usb2-gadget-lpm-disable` con `scripts/orb/a17-dtb-usb.sh` (fdtput, diff = solo 2 righe).
  - `a17_kernel_swap.py --dtb` sostituisce il DTB nel payload; lo spazio è 86 016 byte e il nuovo DTB ne occupa 84 932.
  - Kernel di prova: `AP_A17_boot_usbfifo.tar`.
  - **Attenzione:** il boot.img usa il DTB *della release*, non quello compilato dal sorgente. Il DTB compilato da noi differisce in bootargs, nodo goodix-fp e phandle, quindi le modifiche DT vanno fatte con fdtput sul DTB della release. La patch `0104` sul .dts tiene il sorgente allineato ma da sola non entra nel boot.img.
- **Esito [V]: NON avvia.**
  - Con `AP_A17_boot_usbfifo.tar` lo stub salta in Linux, poi più nulla: il ramoops della console resta vuoto, quindi il blocco avviene prima di qualsiasi messaggio.
  - Il caricatore conta i fallimenti: run 3, poi schermo nero di emergenza; l'initramfs al boot #4 va in Download mode.
  - Ripristinato `AP_A17_boot_usbwake.tar` (kernel #10): avvio regolare.
  - Patch `0104` rimossa. Causa del blocco non ancora capita [I]: forse lo stub modifica il DTB a offset fissi (seriale), oppure `tx-fifo-resize` blocca dwc3.
  - Il problema dei trasferimenti grandi resta [V]: `exec-out` si ferma a 86 KB anche dopo un avvio pulito.
  - Prossimo passo: capire che cosa fa lo stub al DTB prima di ritentare, una proprietà alla volta.
- **Perché la prova DTB non avviava [V]:**
  - Lo stub stage-1 di klarnet (`boot/stage1/stage1.c` + `groups.h`) scrive nel DTB a **offset fissi**: status dei gruppi (`goff[]`), `PROT_OFF`, `BISECT_OFF` e numero di serie.
  - fdtput, aggiungendo proprietà, sposta quegli offset, quindi lo stub corrompe il DTB.
  - **Regola:** il DTB della release non si modifica. Le impostazioni si forzano nel codice del kernel (`of_machine_is_compatible("samsung,gtactivexl")`).
- **Diagnosi [V]**, con la traccia dwc3 (tracefs) e il log adb del Mac:
  - Le IN bulk da 16 KB si completano regolarmente (~44 MB/s), poi il controller smette di servire le richieste IN in coda subito dopo un pacchetto OUT da 24 byte.
  - 50 ms dopo il Mac fa reset/clear-halt e il suo log dice `usb_read failed with status: device not responding`. Succede anche con `ADB_LIBUSB=1`, quindi non dipende dal backend adb.
  - FIFO non sospette: ep1in 3104 byte.
  - DCFG = 0x00cc0810, cioè LPMCAP attivo: il dispositivo dichiara LPM USB2 e i Mac usano L1.
  - Il DT Samsung segnala `snps,has-lpm-erratum` su questo core.
- **Prova 2 [I]:** patch `0104-usb-dwc3-t545-disable-gadget-lpm.patch`, che imposta `usb2_gadget_lpm_disable` solo su gtactivexl. DTB invariato.
  - Kernel #12: `AP_A17_boot_usblpm.tar`, che include anche la 0103 (wakeup).
  - Da verificare: DCFG bit 22 = 0 ed `exec-out` da 8 MB completo.
- **Esito prova 2 [V]:**
  - Kernel #12 avvia; DCFG = 0x008c0810, cioè LPM effettivamente spento.
  - Ma `exec-out` si blocca ancora, a 40 KB: **LPM non è la causa.** La 0104 resta, perché è innocua e coerente con l'erratum Samsung.
- **Ipotesi 3, segnale elettrico HS [I]:**
  - Il DT Samsung della scheda (`sdm670-sec-gtactivexl-eif-r01`, qusb-phy-init-seq) usa IMP_CTRL1 0x1e e TUNE1 0x67, cioè pre-enfasi livello 3 a mezza larghezza.
  - Il mainline usa TUNE1 0x30 (nessuna pre-enfasi) e IMP_CTRL1 0. L'HSTX_TRIM resta quello del fuse in entrambi.
  - Il sintomo è coerente: solo le IN lunghe (TX del tablet) falliscono, e il Mac non riceve handshake ("device not responding").
  - Patch `0105-phy-qusb2-t545-board-hs-tuning.patch`: override via `of_machine_is_compatible`. Kernel `AP_A17_boot_usbphy.tar`.
- **Esito prova 3 [V]: RISOLTO** con il kernel #13 (`AP_A17_boot_usbphy.tar`: 0103 + 0104 + 0105).
  - `exec-out` da 8 MB completato 3 volte su 3.
  - `adb pull` di framework.jar (44,7 MB) a 35,4 MB/s, con sha256 identico tra Mac e tablet.
  - **Causa:** taratura HS del PHY QUSB2 generica del mainline (niente pre-enfasi, impedenza 0) invece di quella della scheda Samsung.
  - Questo kernel diventa la base per la build ROM (`boot-a17-usbphy.img`).
- **App Google [V]:** le versioni installate dal Play Store di Calcolatrice, Orologio e Calendar hanno lo stesso certificato dei prebuilt PixelOS integrati (calc 90e8b84c…, clock/calendar f0fd6c5b…). Il Play Store le aggiornerà come app di sistema.

## Build ROM 2026-12-10 (kernel #13, densità 280, animazione nostra) [V]
- Funzionano:
  - animazione di avvio in `/product/media/bootanimation.zip` (600x600, nostra);
  - Calcolatrice e Orologio Google da system/product, mentre Calendar è già aggiornata dal Play Store in /data;
  - ASI, Meteo, Sfondo e stile, Pixel Launcher come HOME;
  - ExactCalculator, DeskClock ed Etar assenti; nessun errore privapp;
  - `ro.sf.lcd_density=280`, override `wm density` tolto.

### Spegnimento improvviso (2026-12-11 ~00:00, Play Store in uso) [V]/[I]
- **Nessuna traccia software:** niente tombstone, crash di system_server o watchdog in dropbox. Il ramoops dell'avvio successivo ha solo le righe dello stub, quindi c'è stato un avvio a freddo.
- **Registri PON del PMIC** (regmap debugfs, letti subito dopo la riaccensione):

  | PMIC | Registri | Significato |
  |---|---|---|
  | PM660 (SID0) | PON_REASON1 0x80 (accensione col tasto), OFF_REASON 0x40 (sequenza di FAULT), FAULT_REASON2 0x08 | **FAULT_N**: guasto esterno, segnalato da un altro PMIC |
  | PM660L (SID2) | OFF_REASON 0x40, FAULT_REASON1 0x02 | **GP_FAULT1** |

- **Lettura:** è una protezione hardware dell'alimentazione su PM660L, non un crash di Android o del kernel.
- **Significato di GP_FAULT1 [I]:** non documentato pubblicamente. Un log pm8998 lo associa a una protezione da sovracorrente (OCP) di un regolatore. Il governor CPU è schedutil, non performance.
- **Prossimi passi:**
  - se si ripete, rileggere subito `0-00` e `0-02` 0x8C0..0x8CA e annotare cosa stava facendo il tablet (carica sì/no, app, schermo);
  - candidati da verificare: limiti/modi dei regolatori PM660L nel DT mainline (BoB, LAB/IBB/WLED del display, buck dei core) rispetto a Samsung.

### Schermata di blocco solo in verticale (2026-12-11) [V]
- `config_enableLockScreenRotation` è già true per sw600dp (framework, sw686dp a 280 dpi) e `lockscreen.rot_override` non basta.
- Il SystemUI di Lineage (`NotificationShadeWindowControllerImpl.shouldEnableKeyguardScreenRotation`) richiede anche l'impostazione Lineage `lockscreen_rotation`, il cui default (`config_lockScreenRotationEnabledByDefault`) è false. Risultato: finestra NotificationShade con `or=SCREEN_ORIENTATION_NOSENSOR`.
- **Prova dal vivo:** `content insert --uri content://lineagesettings/system --bind name:s:lockscreen_rotation --bind value:s:1`, poi `or=SCREEN_ORIENTATION_USER` e schermata di blocco in orizzontale.
- **Build:** overlay lineage-sdk con `config_lockScreenRotationEnabledByDefault=true`.

### At a Glance mostra solo la data (2026-12-11) [V]/[I]
- **Verificato [V]:**
  - la data in alto è `bc_smartspace_view` del Pixel Launcher (At a Glance); la sessione smartspace con ASI funziona, ma arriva solo `date_card_*`;
  - il widget "Riepilogo" dell'app Google invece funziona;
  - ad ASI mancavano posizione e notifiche (concesse a mano) e Private Compute Services (installato dal Play Store); dopo il riavvio arriva ancora solo la data;
  - i dex di ASI controllano `com.google.android.feature.PIXEL_EXPERIENCE` e `PIXEL_2024_EXPERIENCE`, assenti nel sistema (`pm list features`).
- **Build [I]:** `configs/sysconfig/t545-pixel-experience.xml` in product/etc/sysconfig, con PIXEL_EXPERIENCE e PIXEL_2017..2025(_MIDYEAR) come PixelOS. Sono solo flag, niente servizi in più.
- **Build:** `default-permissions-t545-asi.xml` (posizione + notifiche ad ASI, revocabili: Google non li mette nei suoi default-permissions, sui Pixel arrivano in altro modo).
- **Analisi successiva (2026-12-11) [V]/[I]:**
  - Linux non pilota quasi niente di PM660L: nel DT ci sono solo gpio@c000 (SID2) e il codec analogico (SID3). WLED, LAB/IBB, flash e BoB restano nella configurazione del bootloader/RPMh.
  - Rail PM660L: S1 = mx.lvl, S2 = gfx.lvl, S3 = cx.lvl, più BoB 3,312 V (Samsung).
  - GPU mainline al massimo a 430 MHz, come i livelli bassi Samsung; CPU 1,708 / 1,997 GHz, come lo stock. Nessun overclock evidente.
  - Causa non determinabile da un solo evento [I].
- **Strumenti per il prossimo evento:**
  - patch `0106-power-qcom-pon-t545-log-poweroff-reason.patch`: a ogni avvio stampa in dmesg i registri PON 0xC0..0xCA di PM660 (SID0) e PM660L (SID2), con il motivo decodificato. Esempio: `t545 PMIC SID2: ultimo spegnimento per FAULT: GP_FAULT1`. Kernel #14 = usbphy + 0106 (`AP_A17_boot_pon.tar`);
  - logcat persistente attivato sul tablet: `persist.logd.logpersistd=logcatd`, dimensione 64, tutti i buffer, in /data/misc/logd. Per spegnerlo: `setprop persist.logd.logpersistd ""`.

- Revisione generale del kernel (11/12/2026): rapporto completo con priorità in `docs/a17-kernel-review.md` (conclusione in fondo). Urgenti: carica a 4,35 V invece di 4,22 V, nessuna sospensione a cavo staccato, nessuna protezione termica in carica.
- Gruppo A della revisione (11/12/2026), dettagli in `docs/a17-kernel-review.md` ("Stato del gruppo A"):
  - kernel #15 = #14 + patch 0107–0110 (caricatore 4,22 V e temperatura, fuel gauge, sospensione a cavo staccato, luminosità Samsung) e tre opzioni di config: `AP_A17_boot_gruppoA.tar` (solo boot), non ancora flashato;
  - ROM: `device-nostro.tar.gz` e `prepare-los24.sh` nuovi (orologio RTC, thread RT, fstab senza nobarrier, noise gate), per la prossima build su WSL con `T545_DEBUG=1 bash build-los24.sh boot-a17-gruppoA-b.img` (kernel #15b; il #15 non avvia).
