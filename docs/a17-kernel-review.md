# Revisione generale del kernel A17 (11/12/2026)

Revisione in sola lettura: niente flash e tablet non collegato. Ho confrontato il kernel 6.19.10 (DT, driver t545, `.config`, patch klarnet) con il kernel Samsung 4.9 (`kernel/src/gtactivexl-4.9`) e con il DTB/cmdline realmente in uso (`firmware/a17-n52r/unpacked/board.dtb`).

Legenda: [V] verificato nel codice o nel DTB, [I] ipotesi da verificare sul tablet.

## Priorità alta: caricatore e batteria

### 1. Nessuna protezione per temperatura durante la carica a 5 V [V]

**Stock** (`sdm670-sec-gtactivexl-battery-common.dtsi`):

| Condizione | Comportamento |
|---|---|
| Batteria oltre 50 °C o sotto 0 °C | Carica ferma (riprende a 45 °C / 5 °C) |
| Batteria oltre 41 °C (swelling alto) | 1575 mA e tensione di fine carica 4,05 V |
| Batteria sotto 15 °C (swelling basso) | 1050 mA |
| Caricatore (`chg_therm`) oltre 80 °C | Ingresso limitato a 1000 mA |

**Nostro driver** (`sm5705-chg-t545.c`):
- Usa la temperatura solo per decidere se usare 9 V.
- Con l'alimentatore a 5 V carica sempre a 2100 mA e 4,22 V, a qualunque temperatura.
- `sm5705-fg-t545.c` riporta HEALTH sempre GOOD, quindi Android non avvisa mai di surriscaldamento.

**Correzione:** nel ciclo di polling del caricatore (ogni 2 s) applicare le soglie stock. Significa fermare la carica, ridurre la corrente e abbassare la tensione di fine carica, e far riportare a `fg` lo stato OVERHEAT/COLD. Solo codice del kernel, nessun DT.

### 2. Inizializzazione del caricatore incompleta [V codice, I valori reali]

Lo stock `sm5705_charger_initialize()` (sm5705_charger.c:1782) scrive questi registri all'avvio:
- tensione di fine carica (BATREG) 4,22 V
- corrente di fine carica (TOPOFF) 300 mA, timer 45 min, AUTOSTOP
- soglia AICL 4,5 V con AICL attivo
- limite di corrente del boost (IQ3LIMIT) 3,5 A
- OVPSEL

Il nostro driver scrive solo correnti, modo e OVPSEL. **Tutto il resto dipende da come il bootloader lascia il chip** (`FLOAT_MV` è definito ma mai scritto).

**Correzione:** replicare l'inizializzazione stock nel probe. Prima va letto sul tablet cosa c'è adesso nei registri (solo lettura i2c).

### 3. Fonte della temperatura batteria [I]

- **Stock:** legge il termistore della batteria dall'ADC del PM660, canale 0x51 (`sec_battery.c:8611`).
- **Nostro:** legge il registro 0x09 del fuel gauge SM5705, che potrebbe essere la temperatura interna del chip e non quella della batteria.

**Verifica:** confrontare il valore sul tablet con quello atteso, per esempio dopo un po' di carica. Il punto 1 dipende da questo.

## Priorità media

### 4. Mancano ADC e allarme termico dei PMIC [V]

Il DT definisce per il PM660 solo rtc, pon e gpio. Mancano:
- `temp-alarm@2400`, l'allarme di temperatura del chip, che registrerebbe un surriscaldamento del PMIC prima di uno spegnimento;
- `adc@3100` e `adc-tm`, cioè i termistori di batteria (0x51), caricatore (0x4e), retro (0x4d), AP (0x50) e PA (0x4f).

I moduli sono già compilati (`QCOM_SPMI_TEMP_ALARM`, `QCOM_SPMI_ADC5`, `ADC_TM5` = m). Manca solo il DT.

**Costo:** è una modifica del DTB, quindi bisogna rigenerare `groups.h` (con `groups.py`) e ricompilare lo stub. Gli offset fissi cambiano. È un lavoro a sé, da provare con attenzione.

**Beneficio:**
- zone termiche reali di batteria e pelle;
- più indizi sullo spegnimento GP_FAULT1;
- la fonte giusta per il punto 3.

### 5. `hung_task_panic=1` sulla riga di comando [V]

- Un processo bloccato per più di 120 s (per esempio uno stallo lungo dell'eMMC) fa riavviare il tablet. Utile in bring-up, rischioso per l'uso quotidiano.
- **Non riguarda lo spegnimento del Play Store:** lì era un fault PMIC a tablet spento, non un riavvio.

**Correzione senza toccare il DTB:** in un init `.rc` del device, `write /proc/sys/kernel/hung_task_panic 0`. Gli avvisi nel log restano.

### 6. Crittografia inline eMMC spenta [I]

Con `MMC_CRYPTO=n` la cifratura dei file la fa la CPU invece dell'hardware ICE. Il risultato è un costo di batteria e velocità. Prima va verificato che lo `sdhci-msm` mainline supporti ICE su sdm670.

## Priorità bassa (pulizia per build "finale")

- **7. Emergenza termica:** `THERMAL_EMERGENCY_POWEROFF_DELAY_MS=0`. Se lo spegnimento ordinato per temperatura critica si blocca, nessuno forza lo spegnimento. Proposta: 5000.
- **8. Sicurezza:**
  - `HARDENED_USERCOPY=n` e `INIT_ON_ALLOC_DEFAULT_ON=n`: Android GKI li ha attivi, al costo di poche prestazioni.
  - Restano opzioni da debug: `PM_DEBUG`, `DEBUG_INFO`, `DEVMEM`, versione `-t545-poc`. Da rimuovere nella build con le nostre chiavi.
- **9. Patch klarnet, tutte innocue con la nostra riga di comando** [V]:
  - 0006 (ogni riavvio va in Download) si attiva solo con `t545.dl` diverso da 0. Noi usiamo `t545.dl=0`.
  - 0004 si attiva solo con `pd_ignore_unused`, che non c'è.
  - `t545-dltimer` alimenta il watchdog ogni 4 s insieme a `qcom_wdt`. È innocuo.
- **10. Cosa è già a posto** [V DTB]:
  - zone CPU con soglie a 85 e 95 °C;
  - GPU con soglia passiva a 95 °C e critica a 125 °C;
  - LMh spento nel DTB ma acceso dallo stub (gruppo `cpufreq`) [I: da confermare in `/proc/interrupts`].
- **11. Governor all'avvio:** `cpufreq.default_governor=performance` fino a quando Android imposta schedutil, che è stato verificato. Nessuna azione.

## Secondo giro: tarature di scheda (11/12/2026)

Confronto valore per valore tra i dtsi Samsung e il DTB in uso.

### 12. eMMC: configurazione DDR diversa da Samsung [V valori, I effetto]

- **Samsung:** `qcom,ddr-config = <0xC3040873>` (`sdm670.dtsi`, sdhc_1).
- **Il nostro DTB** non ha la proprietà, quindi `sdhci-msm` usa il valore generico `0x80040873`.

È lo stesso tipo di differenza dell'USB: un registro di taratura della scheda sostituito da un valore generico. Riguarda la temporizzazione HS400. Con il valore sbagliato potrebbero comparire errori CRC o nuove calibrazioni sotto carico.

**Correzione senza DTB:** in `sdhci-msm.c`, per `samsung,gtactivexl`, impostare `ddr_config = 0xC3040873` (come la patch 0105 per l'USB).

**Prima, sul tablet:** cercare in dmesg errori `mmc0` (CRC, timeout, retune).

### 13. eMMC: coda comandi (CQE) spenta [V]

- **Samsung:** usa la coda comandi hardware (`cmdq_mem`, latenze `pm-qos-cmdq`).
- **Il nostro DTB:** ha il registro `cqhci`, ma non `supports-cqe`. Effetto: più lento in letture e scritture miste.

**Correzione:** forzarla nel codice come al punto 12. È da provare con attenzione, perché CQE su alcune eMMC ha avuto problemi.

### 14. eMMC: la cifratura hardware è descritta nel DTB [V]

Il DTB contiene il registro e il clock `ice` di sdhc_1, e Samsung usa ICE (`sdhc-msm-crypto`). Basta quindi `CONFIG_MMC_CRYPTO=y` per passare la cifratura dalla CPU all'hardware: il punto 6 diventa concreto.

Attenzione: cambia il modo in cui Android cifra i file nuovi. Va valutato insieme alla build "finale" con wipe, non a metà.

### 15. Amplificatori altoparlanti CS35L41 [V valori, I effetto]

- Stesso indirizzo, reset, interrupt e corrente di picco del boost (4100 mA) di Samsung.
- **Induttanza e condensatore del boost diversi da Samsung:**
  - noi impostiamo 1000 nH e 15 µF;
  - Samsung non li scrive nel DT, e la taratura arriva dal firmware DSP Cirrus.

  Con valori sbagliati il driver mainline sceglie coefficienti del boost non adatti.
- **Protezione altoparlanti assente:** Samsung carica il firmware DSP con protezione (temperatura e escursione dell'altoparlante), noi no.
- **Rischio:** con volume alto e a lungo, gli altoparlanti non sono protetti.

**Da fare:** leggere i registri del boost dall'amplificatore. Ricavare induttanza e condensatore dal firmware Samsung (`/vendor/firmware`) o dallo schema, se lo troviamo.

Ipotesi da tenere presente [I]: due amplificatori con picco di 4,1 A ciascuno tirano molta corrente dalla batteria. Un calo di tensione può far scattare un fault del PMIC, ma non ci sono prove che c'entri con lo spegnimento.

### 16. Regolatori di tensione [V]

- Tutte le tensioni coincidono con Samsung.
- L4 di PM660L va a 2,944–2,96 V invece di 2,96 V fissi: irrilevante.
- **Unica differenza:** Samsung tiene sempre acceso L1 di PM660 (1,2 V, `pm-common.dtsi`), noi no. Da noi lo usano solo display e fotocamera, quindi si spegne a schermo spento.
  - Funziona da settimane, quindi probabilmente innocuo [I].
  - Da tenere presente se compaiono problemi alla riaccensione dello schermo.

### 17. Wi-Fi [V]

Rail e tensioni coincidono con l'`icnss` Samsung. Nessuna differenza rilevante.

### Non coperto

- **Touch e display:** il pannello e il touch sono pilotati dai driver klarnet con sequenze copiate dallo stock. Non ho confrontato i tempi di accensione uno per uno.
- **Durante questo giro** la VM di build ha smesso di rispondere, quindi alcuni controlli sul sorgente mainline (firmware DSP del CS35L41) restano da fare.

## Terzo giro: verifiche sul tablet (11/12/2026, kernel #13, 7 h 41 min di uptime)

Solo letture: dmesg, sysfs/debugfs e `i2cget` su singoli registri del caricatore. Nessuna scrittura.

### 18. NUOVO, il più grave: la batteria viene caricata a 4,35 V invece di 4,22 V [V]

- `i2cget -f -y 0 0x49 0x12` = `0x64`. BATREG (bit 5:0) = 0x24, che secondo la formula stock (`(offset - 2) * 10 + 4010`, sm5705_charger.c:130) vale **4350 mV**.
- **Samsung:** carica a **4220 mV**, poi 4190 mV dopo 70 cicli e 4160 mV dopo 140 (`battery,age_data`). La ricarica riparte a 4120 mV.
- **Noi:** il driver non scrive mai BATREG, quindi resta il valore di reset del chip, e ogni carica arriva 130 mV sopra il limite Samsung.
- **Conseguenze:**
  - usura più rapida della batteria e rischio di rigonfiamento, soprattutto da calda (vedi punto 1);
  - la percentuale mostrata è sbagliata, perché il fuel gauge si aspetta il "pieno" a 4,22 V.

**Correzione (punto 2):** scrivere BATREG 4220 mV nel probe e a ogni collegamento, come lo stock.

### 19. Gli altri registri del caricatore [V]

| Registro | Valore | Rispetto allo stock |
|---|---|---|
| AUTOSTOP | 1 | uguale |
| Timer topoff | 45 min | uguale |
| AICL | attivo, soglia 4,5 V | uguale |
| OVPSEL | 1 | uguale |
| Corrente di topoff | 350 mA | stock 300 mA, poco importante |
| Limite boost IQ3 | 2,0 A | stock 3,5 A: incide solo su torcia e OTG |

Il punto 2 si riduce quindi a BATREG, più topoff e IQ3 per allinearsi allo stock.

### 20. NUOVO: a batteria il tablet non va mai in sospensione dopo aver staccato il cavo dal PC [V]

- Stanotte, dalle 00:41 alle 07:50 circa, il tablet è rimasto a batteria e non è mai andato in sospensione:
  - in dmesg non c'è nessun `PM: suspend entry` prima della ricollegata;
  - i consumi sono stati 35–45 mA continui, con il log di healthd ogni 60 s;
  - la batteria è scesa dall'81 % al 78 %.
- **Causa:** il wakeup source `usb_gadget_configured` (patch 0103) è rimasto attivo per 27 643 s, cioè dall'avvio fino alla ricollegata.
  - Quando si stacca il cavo, `s2mm005-t545` imposta il ruolo `none`, ma dwc3 torna al ruolo predefinito "periferica" e il gadget resta `CONFIGURED`.
  - Nessuno avvisa il gadget che la VBUS è sparita, quindi la patch 0103 non rilascia mai il wakeup source.
- **Correzione:** al distacco, `s2mm005-t545` (o il ramo `USB_ROLE_NONE` di dwc3, solo per gtactivexl) chiama `usb_udc_vbus_handler(gadget, false)`. Il gadget si disconnette, lo stato lascia CONFIGURED e la 0103 rilascia il wakeup source.
- **Da verificare dopo il fix:** che a cavo staccato compaia `PM: suspend entry (s2idle)` e che il consumo a riposo scenda.

### 21. Punti precedenti ridimensionati o confermati [V]

- **Punto 3 (temperatura batteria):** il fuel gauge dà 27,9 °C in carica, con il SoC a 25 °C. Durante la notte è sceso fino a 20 °C insieme all'ambiente: valori credibili per la batteria. Resta [I] se sia il termistore o il chip, ma non è urgente.
- **Punto 5 (hung task):** già neutralizzato. Android (`llkd`, `khungtask.enable=false`) mette `hung_task_panic=0` e il timeout a 0 [V]. Resta `softlockup_panic=1`, il comportamento normale da debug. Nessuna azione.
- **Punto 10 (LMh):** attivo, `lmh-irq` registrati e mai scattati [V].
- **Punto 12 (eMMC):** HS400 a 192 MHz, nessun errore `mmc0` in 7,7 ore. La taratura DDR resta una differenza da Samsung, ma non dà sintomi: priorità bassa.
- **Punto 13 (CQE):** confermato spento (caps2 `0x28020`, senza `MMC_CAP2_CQE`).
- **Punto 15 (amplificatori):** i registri boost (picco `0x42` = 4,1 A, coefficienti `0x2424`) corrispondono ai valori del nostro DT. Sul tablet non c'è firmware Cirrus. I valori Samsung vanno cercati nel `vendor.img` stock.
- **Temperature:** zone CPU e GPU con soglie 85/95 °C. Il Thermal HAL riporta "skin" uguale alla batteria, perché manca un sensore pelle (punto 4).

### 22. Minori [V]

- **`qcom_stats` non parte** (`-EBUSY` su `0xc3f0000`): la regione è già occupata. Senza statistiche di sonno non si può misurare la sospensione profonda. Il nodo `sram@c3f0000` si sovrappone a un altro: da sistemare insieme al lavoro sul DTB (punto 4).
- **KASLR disattivato** ("lack of seed"): il bootloader non passa il seed. Solo sicurezza, nessun effetto pratico.
- **Errori all'avvio innocui:** `DSI PLL lock failed` una volta a 0,9 s durante il passaggio dallo splash, e firmware GPU e ADSP caricati al secondo tentativo.

## Quarto giro: prestazioni, consumi, memoria e driver minori (11/12/2026, sul tablet)

### 23. I thread in tempo reale spingono la CPU al massimo [V]

- `/proc/sys/kernel/sched_util_clamp_min_rt_default` vale 1024, il default Linux. Ogni thread RT (audio, parti di SurfaceFlinger) chiede quindi la frequenza massima ogni volta che gira.
- I Pixel lo azzerano nel loro init.

**Correzione (ROM, init rc):** `write /proc/sys/kernel/sched_util_clamp_min_rt_default 0`. Effetto atteso: meno consumo con audio e animazioni. Nessun rischio noto.

### 24. `/data` con `fsync_mode=nobarrier` [V]

- In `fstab.qcom` (ROM), `fsync` non forza lo svuotamento della cache dell'eMMC.
- Anche Samsung stock lo usa [D: fstab Samsung tipici], quindi non è un errore di porting.
- Però abbiamo già avuto uno spegnimento improvviso per fault del PMIC. Con `nobarrier` un'interruzione di corrente può perdere dati appena "salvati" dalle app.

**Proposta:** togliere `fsync_mode=nobarrier`. Il costo è un po' di velocità nelle scritture con fsync. Non richiede wipe.

### 25. `/metadata` è un tmpfs [V]

Non c'è una partizione metadata, quindi niente cifratura dei metadati né checkpoint di f2fs (rollback degli aggiornamenti). Va deciso insieme alla build "finale" con wipe e chiavi nostre, come i punti 13 e 14.

### 26. Controllati e a posto [V]

- **Frequenze CPU:** il cluster piccolo non scende sotto 748,8 MHz e quello grande sotto 825,6 MHz. Il motivo è che l'Energy Model segna 300/576 e 300/652,8 MHz come "inefficienti": stessa tensione, quindi conviene finire prima e dormire. È il comportamento voluto dal mainline, non un errore.
- **GPU:** 180–430 MHz con `simple_ondemand`, a riposo a 180 MHz.
- **Interrupt a schermo spento:** circa 110 al secondo in tutto, nessuna tempesta.
- **Stati di riposo:** il cluster CPU è spento l'82 % del tempo (`power-domain-cluster` S0). Nessun dispositivo in attesa (`devices_deferred` vuoto).
- **Wi-Fi:** risparmio energetico attivo, `qpower` al default del firmware.
- **RAM e memoria:** zram lz4 da 1,8 GB (rapporto circa 3:1), MGLRU attivo, swappiness 100 (Android), pressione su memoria e I/O a zero, eMMC con `mq-deadline`.
- **Sensori:** accelerometro, giroscopio, magnetometro, luce/prossimità e pressione funzionano tramite l'ADSP.
- **Ingressi:** touch, penna, tasti e jack cuffie sono registrati.

### 27. Minori [V]

- **Sensori SAR (SX9360, bus `i2c-gpio-sar0/1`) senza driver.** Servono a ridurre la potenza radio quando il corpo è vicino. Oggi non c'è SIM né RIL, quindi non contano. Diventano obbligatori se si attiva l'LTE.
- **`sram@c3f0000` (rpmh-stats) senza driver:** è lo stesso problema del punto 22.

### Non coperto

Touch e display funzionano, ma non ho confrontato le loro sequenze di accensione con lo stock riga per riga. È a bassa priorità finché non danno problemi.

## Quinto giro: PMIC, display e touch (11/12/2026, sul tablet)

### 28. Retroilluminazione oltre il massimo Samsung [V]

**Samsung** (`dsi_panel_HX8279_TV101WUM_WUXGA_video.dtsi`, `candela_map_table_revA`, `tft_pwm_tx_cmds`):
- La scala è 0–306 e passa per una tabella prima di arrivare al registro PWM `0xB8` del pannello.
- Livello 252 (massimo normale) corrisponde a PWM 199. Livello 296 (luce esterna, sopra 255) corrisponde a PWM 224, e 306 a circa 232.
- Quindi **Samsung non scrive mai 255**.

**Noi** (`panel-t545-hx8279.c`):
- `max_brightness = 255` e scriviamo il valore così com'è in `0xB8`.
- Al massimo il LED riceve PWM 255: circa +28 % sul massimo normale stock e oltre anche il massimo "esterni".
- **Conseguenze:** più consumo e calore alla massima luminosità, e più stress sui LED.

**Correzione:** nel driver, convertire con la tabella Samsung, che è quasi lineare (`pwm ≈ livello × 0,79`). In alternativa limitare a 232.

### 29. Tensioni del pannello (ISL98608) [V]

- Lo stock scrive `0x06=0x08` (VBST), `0x08=0x08` (VN −5,8 V) e `0x09=0x08` (VP +5,8 V) prima di ogni accensione.
- Sul tablet, letti via `i2cget` sul bus 2 a schermo spento: `0x06/0x08/0x09` = `0x08`, cioè gli stessi valori.
- I registri restano anche con EN basso, quindi non serve riscriverli. Nessuna azione.

### 30. Tempi del pannello [V]

- Porch, impulsi di sincronismo e 60 Hz sono identici allo stock: h 111/10/40, v 16/4/18, clock 159,9 MHz.
- Sequenza di accensione:
  - stock: reset `<1 10>`, LP11 prima dell'init, ISL abilitato 10 ms prima del reset;
  - noi: 7 ms dopo VDD l'ISL, 10 ms, poi reset 10 ms + 20 ms.

  È compatibile con lo stock.

### 31. Accensione e reset dei PMIC (registri PON) [V]

Letti via regmap debugfs. I valori sono quelli impostati dal bootloader Samsung, ed equivalenti allo stock.

| Impostazione | PM660 (SID0) | PM660L (SID2) |
|---|---|---|
| Reset con pulsante di accensione o volume giù da soli | spento | spento |
| Accensione + volume giù | arresto dopo circa 6,7 + 2 s; S3 su KPDPWR AND RESIN | — |
| PS_HOLD | warm reset, abilitato | shutdown, non abilitato (segue il PM660) |
| SMPL (ripartenza dopo un calo momentaneo) | attivo | spento, normale per il secondario |
| Allarme di temperatura (`0x2400`) | acceso in hardware | acceso in hardware |

L'allarme di temperatura è acceso in hardware ma Linux non lo legge (punto 4).

Il blocco che ha dato `GP_FAULT1` non è identificabile. I regolatori di PM660L non sono leggibili da Linux, perché li possiede l'AOP/RPMh. Serve un nuovo episodio con il kernel #14.

### 32. Touch [V funzionante]

FTS1BA90 è a posto. Rail avdd 3,0–3,3 V e dvdd 1,8 V come lo stock, segue il pannello. Non ho trovato tarature del controller nel DT stock: le tiene il firmware del touch.

## Sesto giro: fuel gauge, codice dei driver t545, periferiche (11/12/2026)

### 33. Percentuale batteria: SOC grezzo del fuel gauge [V codice]

- **Noi:** `sm5705-fg-t545` riporta `SOC/10` così com'è. `CHARGE_FULL` è fisso a 7600 mAh e non c'è `CHARGE_COUNTER` (Android mostra "Charge counter: 0").
- **Samsung:** riscala il SOC (`capacity_max` 1000 con margine 70, `capacity_calculation_type` 0x1F). Usa 7040 mAh come capacità piena, che è circa il 93 % della nominale, coerente con il limite a 4,22 V.
- **Effetti:**
  - con la carica a 4,35 V (punto 18) il "100 %" arriva tardi;
  - senza contatore di carica le stime di autonomia di Android sono meno precise.

**Correzione, dopo il punto 18:**
- esporre `CHARGE_COUNTER` (SOC × capacità);
- valutare la riscalatura Samsung, da verificare con una carica completa a 4,22 V.

### 34. Codice dei driver t545

Ho riletto per intero `sm5705-chg-t545`, `sm5705-fg-t545`, `s2mm005-t545`, `t545-vibrator` e `t545-dltimer`.

**Nessun errore di programmazione trovato** (blocchi, sequenze di uscita, errori I2C) [V]:
- **Caricatore:** il lavoro periodico è sotto mutex, l'OTG si spegne correttamente e allo spegnimento torna a 5 V.
- **PD e AFC:** seguono passo passo lo stock, con i riferimenti alle righe.
- **S2MM005:** l'interrupt è sorgente di risveglio (`power/wakeup` = enabled, GPIO 38). Se si collega il cavo durante la sospensione il tablet si sveglia e il caricatore aggiorna le correnti.
- **Vibrazione:** stesso regolatore dello stock (L8 di PM660L).

**Limiti di progetto, non errori:**
- Il caricatore legge lo stato ogni 2 s invece di usare il suo interrupt.
- Mancano le protezioni dei punti 1 e 18.

### 35. Cover a libro: il sensore di Hall non è gestito [V]

- **Stock:** il nodo `hall` usa TLMM 124, codice 21 (SW_LID), per accendere e spegnere lo schermo chiudendo la cover. C'è anche un `certify_hall`.
- **Il nostro DT non ha nessuno dei due.** Con una cover a libro lo schermo non reagisce.

**Correzione:** è una modifica del DT (`gpio-keys` con `EV_SW`/`SW_LID`), da fare insieme al punto 4.

### 36. Amplificatori: noise gate spento [V]

- **Stock:** noise gate hardware attivo (`hw-noise-gate-select 0x3F`, delay 2, soglia 6), più quello del DSP.
- **Noi:** `SpkL/SpkR HW Noise Gate Enable` = 0.
- **Effetto:** possibile fruscio a riposo e un po' di consumo. Si attiva dall'HAL audio (mixer_paths) senza toccare il kernel.

### 37. Periferiche controllate e funzionanti [V]

Bluetooth acceso, NFC `mState=on`, impronta (HAL senza crash), due fotocamere (anteriore e posteriore), GPS (`vendor.gnss-t545`, provider gps attivo), scheda audio e mixer degli amplificatori.

## Settimo giro: orologio, memoria riservata, sicurezza, patch, termica Android (11/12/2026)

### 38. L'orologio hardware segna il 1971 [V]

- `rtc-pm8xxx` legge `1971-08-29`, e i nodi in `/dev` nascono con quella data.
- L'RTC del PM660 non è scrivibile da Linux, e non abbiamo l'offset salvato che usano lo stock (`time_daemon`) e i kernel mainline (`nvmem` offset).
- **Effetto:** a ogni avvio il tablet parte con la data sbagliata finché non si collega a internet (non c'è SIM). Possono comparire errori di certificato o di sincronizzazione nei primi secondi, e le date dei file sono sbagliate.

**Correzione:** un piccolo servizio della ROM che salva l'offset tra RTC e ora vera e lo riapplica all'avvio. In alternativa l'offset `nvmem` di `rtc-pm8xxx` (DT, insieme al punto 4).

### 39. Sveglie dalla sospensione: non verificabili oggi [I]

- `alarmtimer` e l'IRQ `pm8xxx_rtc_alarm` sono registrati, ma il conteggio è 0: il tablet non è mai andato in sospensione (punto 20).
- healthd scrive "read wakealarm fd failed" ogni 10 minuti, ma i suoi aggiornamenti arrivano lo stesso.

**Da verificare dopo il fix del punto 20:** che una sveglia di Android svegli il tablet dalla sospensione.

### 40. Memoria riservata [V]

- Le aree riservate valgono 341 MB. MemTotal è 3,58 GB su 4.
- **Recuperabili circa 43 MB:**
  - `framebuffer-region` (35 MB, lo splash Samsung, inutile dopo l'avvio di DRM);
  - `cdsp` (8 MB, il CDSP non viene avviato).
- **Da lasciare:** mpss, adsp, tz, qseecom e le aree Samsung (`tima-rkp`, `sec-debug`) che bootloader e hypervisor possono usare.
- Serve un DTB, quindi va con il punto 4. Guadagno piccolo.

### 41. Sicurezza [V]

**A posto:**
- SELinux enforcing; negli ultimi log solo i rifiuti standard AOSP (`isolated_app` → `content_capture`).
- `ro.adb.secure=1`, quindi adb richiede l'autorizzazione del PC.
- Permessi dei nodi corretti: `qseecom`, `goodix_fp`, `pn547` e `fastrpc` sono accessibili solo a system, nfc e camera.
- `kptr_restrict=2`, ASLR 2.

**Da sistemare nella build finale:**
- `perf_event_paranoid` vale -1, origine non trovata [I]. SELinux limita comunque perf per le app.
- `dmesg_restrict` vale 0.
- `init.t545.debug.rc` forza adb (root) all'avvio.

### 42. Patch rilette per intero [V]

| Patch | Esito |
|---|---|
| klarnet 0003 (GPI DMA) | Se un comando non riceve l'interrupt, legge lo stato dal registro e prosegue invece di dare `-EIO`. Funziona, ma un guasto reale del DMA verrebbe nascosto. Restano dump `t545dbg` (dev_err) solo in caso di timeout. |
| klarnet 0007 (ashmem) | Lo shim risponde agli ioctl ashmem su tutti i file shmem/tmpfs, non solo sui memfd. `GET_PROT_MASK` dichiara RWX. Innocuo, come lo shim di Android common. |
| klarnet 0008 (msm_gem) | Pulizia della cache corretta sui buffer CACHED. Costo di prestazioni solo su quei buffer. |
| klarnet 0013 (fastrpc) | Risolve il doppio invio durante la sospensione. Un segnale normale interrompe ancora l'attesa e può ripetere la chiamata al DSP (caso raro). |
| klarnet 0018 (audio) | Prefill e XRUN corretti. |
| klarnet 0020 (GPU) | Valore coerente con SDM670. |
| Nostre 0101–0106 | Nessun problema. 0104 (LPM) non era la causa del problema USB, ma è innocua. |
| Nostra 0202 | Allineata allo stock. |

### 43. Termica di Android [V]

Il thermal HAL t545 espone CPU, GPU, batteria e "skin" (= batteria):
- soglie CPU/GPU: 70, 80, 88, 95, 105 e 115 °C;
- soglie batteria: 42, 45, 48, 52, 56 e 60 °C;
- alla soglia di spegnimento (batteria a 60 °C) Android spegne il tablet.

È una buona protezione di ultima istanza. Non sostituisce il punto 1: la carica continua anche a schermo spento e sotto i 60 °C.

## Conclusione: elenco completo, in ordine di priorità

### A. Prossima build (codice e init, nessun DTB, niente wipe)

1. **Tensione di carica 4,22 V** (BATREG), più topoff 300 mA e IQ3 3,5 A come stock (punti 18, 19). Sicurezza della batteria.
2. **Sospensione a cavo staccato:** al distacco, `usb_udc_vbus_handler(gadget, false)` (punto 20). Autonomia.
3. **Protezione termica della carica:** stop oltre 50 °C e sotto 0 °C, corrente ridotta oltre 41 °C e sotto 15 °C, HEALTH OVERHEAT/COLD (punto 1).
4. **Luminosità massima come Samsung:** tabella PWM, 255 → circa 201 (punto 28).
5. **Ora all'avvio:** servizio che salva e riapplica l'offset dell'RTC (punto 38).
6. `sched_util_clamp_min_rt_default 0` (punto 23).
7. Togliere `fsync_mode=nobarrier` da `/data` (punto 24).
8. `CHARGE_COUNTER` nel fuel gauge (punto 33).
9. Noise gate degli amplificatori (punto 36).
10. Config del kernel: `THERMAL_EMERGENCY_POWEROFF_DELAY_MS`, `HARDENED_USERCOPY`, `INIT_ON_ALLOC` (punti 7, 8).
11. Già pronte: kernel #14 (registro degli spegnimenti), schermata di blocco ruotabile, At a Glance.

#### Stato del gruppo A (11/12/2026)

Kernel #15 compilato (patch 0101–0110, opzioni sopra): `Image` 53 000 704 byte nella regione di 53 002 240, `image_size`
54 919 168 = quello della release (il boot #14 aveva 54 853 632: lo swap va fatto sul boot della release, che ha stub, DTB,
initramfs e dtb0 identici a #14 [V]). `firmware/odin-flash7/AP_A17_boot_gruppoA.tar`, sha256 `4d06b1db…`. Da provare
sul tablet [I]: nessuna delle modifiche è ancora stata avviata.

**Prova del kernel #15 (11/12/2026) [V]: non avvia.** Lo stub ha mostrato la coda del log del primo avvio: crash fatale
dell'ADSP a 7,67 s (`qcom_q6v5_pas 62400000.remoteproc: fatal error received`), poi reset senza panic visibile; al
secondo tentativo schermo nero. Ritorno al kernel #14 (`AP_A17_boot_pon.tar`). Sospetto [I]: `HARDENED_USERCOPY` o
`INIT_ON_ALLOC_DEFAULT_ON` (le sole modifiche che toccano tutti i driver; il #15 aveva anche `image_size` esattamente
uguale al limite della release). Kernel #15b = stesse patch 0107–0110 senza le due opzioni (ora solo con
`T545_HARDENING=1`): `firmware/odin-flash7/AP_A17_boot_gruppoA_b.tar`, sha256 `d013b7f6…`, `image_size` 54 853 632.

Lo schermo nero dopo il #15 era il Download mode del boot-loop guard di `t545-dltimer` (pstore: `boot #4 of the test
image, going to Download mode`): nessun avvio del #15 è arrivato a `sys.boot_completed`, quindi il contatore dello stub
non è stato azzerato [V].

**Kernel #15b sul tablet (11/12/2026) [V]: avvia.** ADSP e modem running, 29 sensori, nessun crash, `t545_bootcount`
azzerato. Caricatore all'init: `CHGCNTL4 57` (4,22 V, auto-stop), `CHGCNTL5 08` (300 mA), `CHGCNTL6 0a` (IQ3 3,5 A),
`CHGCNTL7 2c`, `CHGCNTL8 18`, nCHGEN gpio134 preso (out low). Batteria: `health` Good, `charge_counter` 7 600 000
(SOC 100 %, ancora tarato sulle cariche a 4,35 V), `status` Full per il SOC ≥ 99 % mentre il caricatore riporta Charging
(TOPOFF non ancora raggiunto). Da verificare: sospensione a cavo staccato (punto 20), fine carica con il log
`top-off reached`, luminosità. Le modifiche della ROM (RT 1024, noise gate 0) arrivano con la prossima build.
Causa del mancato avvio del #15 non isolata [I]: `HARDENED_USERCOPY`, `INIT_ON_ALLOC_DEFAULT_ON` o `image_size` al limite.

**Punto 20 risolto [V] (11/12/2026, #15b):** cavo staccato a 206 s (`device -> none`), prima `PM: suspend entry (s2idle)`
44 s dopo; in ~22 min di uptime solo ~270 s da sveglio, 28 sospensioni riuscite e 0 fallite. `usb_gadget_configured`
non tiene più il sistema sveglio dopo il distacco. Ultimo risveglio: IRQ 170 = s2mm005 (GPIO 38) al ricollegamento.
Minore: al risveglio `s2mm005-t545: interrupt clear failed` due volte, l'attach funziona lo stesso [I: I2C non ancora
pronto subito dopo il resume].

**ROM con il gruppo A (12/12/2026, `24.0-20261212-UNOFFICIAL`, build di diagnosi, kernel #15b) [V]:**
`sched_util_clamp_min_rt_default` 0; `/data` montata con `barrier` e `fsync_mode=posix` (niente `nobarrier`); noise gate
degli amplificatori SpkL/SpkR a 63/2/6; `vendor.t545_rtc_restore` eseguito a `post-fs-data` (exit 0, al primo avvio
senza offset salvato), `vendor.t545_rtc` in esecuzione, `/data/vendor/t545/rtc_offset` scritto; nessun `avc: denied`
per `t545_rtc`; SELinux enforcing; 17 feature Pixel; ora del tablet uguale a quella del Mac. Restano da provare: riavvio
senza rete (ripristino dell'ora dall'offset), At a Glance a schermo, log `top-off reached`, luminosità, protezione termica.
Già presenti e non nostri [I]: 42 `avc: denied` `dac_override`/`dac_read_search` di `t545_setup` (gli `rm` in
`t545-setup.sh` di klarnet2009 su file di altri utenti).

La build si era fermata due volte senza messaggi: C: del PC pieno (8,5 GB liberi) per tre `swap.vhdx` di WSL da 78 GB
abbandonati in `%LOCALAPPDATA%\Temp` dalle chiusure brusche precedenti. Cancellati e fissato `swapfile=` in `.wslconfig`.

**Prova dell'ora senza rete (12/12/2026) [V]: non funzionava.** Modalità aereo + riavvio: tablet 19,5 min indietro.
`vendor.t545_rtc_restore` usciva con stato 1: toybox `date -D %s N` converte (`-d`) ma come SET dà `bad date`; serve
`date -s @N` (provato da root: exit 0, ora impostata). L'ora sbagliata veniva da system_server, che a ~20 s alza
l'orologio al limite inferiore del time detector (`mAutoSuggestionLowerBound` = mtime di `/system`, cioè la fine della
build). Il ciclo di salvataggio scriveva subito al boot_completed proprio quell'ora, quindi l'offset salvato era già
sbagliato (anche al primo avvio, senza offset). Corretto in `t545-rtc.sh` (prossima build): `date -s "@$t"`, `exit 0`,
primo salvataggio dopo 10 min. Offset sul tablet corretto a mano nel frattempo.

**At a Glance (12/12/2026) [V]/[I]:** è attivo e mostra la data ("Sab 12 dic"), il servizio Smartspace di ASI gira, l'app
Google ha la posizione e un account Google è presente. Il meteo manca perché l'app Google spegne la sua scheda per
Smartspace [V]: `Weather is disabled in TNG via ProactiveDataList producer`, `Weather Smartspace TNG not enabled`,
`Geller AiAi data share is not enabled`. Ipotesi [I]: sono flag lato server che l'app Google accende solo sui Pixel;
le ROM che mostrano il meteo (PixelOS ecc.) fanno passare il tablet per un Pixel solo agli occhi dell'app Google
(PixelPropsUtils/PropImitationHooks in frameworks/base). Da fare: patch equivalente nella prossima build.

**Sfondo e stile (12/12/2026) [V]:** il selettore Pixel (`com.google.android.apps.wallpaper`) funziona. Home: Sfondi,
Colori (colori dallo sfondo + "Altri colori", tema scuro), Contrasto colore, Icone (Stile Predefinito/Minimal, Forma,
Nomi). Schermata di blocco: Orologio (8 stili, Colore, Dimensioni), Scorciatoie, notifiche, altre impostazioni. Minore:
nelle schede di Icone > Stile l'anteprima è un cerchio nero invece delle icone campione. Nessuna voce per la griglia.
Lo stile di At a Glance (Riepilogo) non è configurabile su Pixel Launcher: segue solo i colori del tema.

**App Aggiornamenti di LineageOS tolta (prossima build):** `prepare-los24.sh` toglie `Updater` dai `PRODUCT_PACKAGES`
di `vendor/lineage/config/*.mk` (build non ufficiale, nessun server OTA; aggiorniamo con Odin). Provato in VM su file
di prova: idempotente. Da verificare sul tablet dopo la build: `pm list packages | grep updater` vuoto.

**Meteo in At a Glance: patch pronta (prossima build) [I].** `device/samsung/gtactivexl/patches-nostre/frameworks_base/
0001-frameworks_base-gsa-pixel-tablet-identity.diff`, applicata da `prepare-los24.sh` (le patch nostre non vengono
copiate nel device tree): in `Instrumentation.newApplication()` (entrambe le varianti), solo per
`com.google.android.googlequicksearchbox`, `Build.BRAND/MANUFACTURER/MODEL/DEVICE/PRODUCT` = google / Google /
Pixel Tablet / tangorpro / tangorpro, via riflessione. Le altre app e il sistema restano Samsung. Scritta sul
`Instrumentation.java` di lineage-24.0 (abe81da4adf8): `git apply` e `--reverse` puliti; l'helper compila (javac con
stub). Non provata su ART [I]: dopo la build cercare in logcat `t545: Pixel Tablet identity` e nessun
`t545: cannot set Build.`, poi controllare se compare il meteo (può servire qualche ora o una pulizia dati dell'app Google).

**Build del 12/12/2026 sera (`ro.build.date` 18:58, gruppo A + correzioni) [V]:** `org.lineageos.updater` assente;
`t545: Pixel Tablet identity` in tutti i processi dell'app Google (18 righe), nessun `cannot set` (la riflessione su
`Build` funziona su ART); `vendor.t545_rtc_restore` exit 0. **Ora senza rete risolta:** modalità aereo + riavvio,
tablet 2 s indietro rispetto al Mac, `mLastAutoSystemClockTimeSet=null` (nessuna ora dalla rete). Meteo in At a Glance
ancora assente dopo force-stop di app Google e ASI e 5 min di attesa: `Weather is disabled in TNG` non è ricomparso, ma
nessuna nuova scheda meteo generata [I: flag in cache o assegnati da Play services, che vede ancora Samsung]. Da
ricontrollare dopo qualche ora; poi eventualmente pulizia dati dell'app Google. Sulla schermata di blocco Lineage
avvisa "Questa build è stata firmata con chiavi pubbliche" (chiavi di test AOSP).

**Meteo dopo la pulizia dati dell'app Google (13/12/2026) [V]: ancora assente.** All'avvio dell'app Google:
BRAND/MANUFACTURER/MODEL/DEVICE impostati, ma `Build.PRODUCT` no (`IllegalAccessException: Cannot set public static
final field ... PRODUCT`, solo questo campo su ART). L'app genera la scheda meteo (`weather card has been populated
from the upstream`) ma non la manda ad ASI: `Weather is disabled in TNG via ProactiveDataList producer`,
`Weather Smartspace TNG not enabled`, `Failed to send Smartspace card update to AiAi`. Quindi marca/modello Pixel non
bastano [V]; il blocco sta altrove [I: impronta `Build.FINGERPRINT`, proprietà lette con SystemProperties, oppure flag
assegnati tramite Play services, che vede Samsung]. Effetto collaterale del force-stop di ASI del 12/12: At a Glance era
rimasto fermo su "Sab 12 dic" fino al riavvio di Pixel Launcher (ora mostra la data giusta).

**Meteo in At a Glance: cause trovate (13/12/2026) [V], correzione nella prossima build [I].** Prove dal vivo (bind mount
e `cmd pcc_sandbox`, annullate dal riavvio):
1. Le funzioni Tensor (PIXEL_2021+) non c'entrano: tolte, stesso risultato [V].
2. Android 17 non avvia i componenti Private Compute Core di ASI: `ActivityManager: Denying process start for
   com.google.android.as with PCC UID 30165 as it is not an allowed package` [V]. Ammessi solo i titolari dei ruoli
   SYSTEM_*_INTELLIGENCE o di `config_defaultOnDeviceIntelligenceService` (PccSandboxManagerInternal); in AOSP/Lineage
   le config sono vuote, nessun titolare. `cmd pcc_sandbox add-allowed-package com.google.android.as`: ASI parte con UID
   PCC [V]. `cmd role add-role-holder` rifiutato: SYSTEM_UI_INTELLIGENCE è `static`, solo il pacchetto della config.
3. `google.xml` di MindTheGapps limita le associazioni verso ASI a 11 pacchetti, l'app Google non c'è; col PCC serve
   un'associazione esplicita (`isPccAssociationAllowedBySysConfigLocked`) [V dal codice].
4. Anche con 2 e 3 sbloccati, l'app Google risponde subito `AAOrchestrator: IllegalStateException: AiAi is not
   available` senza tentare il collegamento, e `Unable to retrieve flag snapshot ... using defaults` [V]: decide in base
   ai flag che riceve dai server tramite Play services, che presenta il tablet come Samsung [I]. PixelOS
   (PropImitationHooks, ramo sixteen) fa passare per Pixel Play services (processo principale Pixel Tablet, processi di
   fondo Pixel 5a, `.unstable` escluso) e dal commit 8eee4e2db36c ha smesso di farlo per l'app Google.

Prossima build: `overlay-nostro/T545IntelligenceOverlay` (`config_systemUiIntelligence` = ASI, come sui Pixel; dà ad ASI
i permessi del ruolo), `configs/sysconfig/t545-asi-associations.xml` (app Google e Play services -> ASI), patch
`0001-frameworks_base-gms-pixel-identity.diff` al posto di quella per l'app Google (valori di PixelOS). Patch
applicata e tolta pulita su lineage-24.0; helper compilato. Su ART `Build.PRODUCT` non si è lasciato cambiare.

| # | Dove | Cosa |
|---|---|---|
| 1, 3 | kernel `0107-power-sm5705-chg-t545-stock-init-and-temperature.patch` | Init come `sm5705_charger_initialize`: BATREG 4,22 V (0x12 = 0x57), topoff 300 mA, timer 45 min con auto-stop, AICL 4,5 V, IQ3 3,5 A, OVPSEL. Temperatura con le soglie stock: carica spenta a ≥ 50 °C fino a ≤ 45 °C e a ≤ 0 °C fino a ≥ 5 °C; swelling a ≥ 41 °C (fino a ≤ 39) e < 15 °C (fino a ≥ 20) con 4,05 V e 1575/1050 mA. Spegnimento con nCHGEN (gpio134, preso da codice con una tabella di lookup perché il DTB della release non lo descrive; se manca, modo SUSPEND). Fine carica dai bit TOPOFF/DONE, con il SOC del gauge nel log per la taratura. |
| 3, 8 | kernel `0108-power-sm5705-fg-t545-health-status-charge-counter.patch` | `HEALTH` OVERHEAT/COLD con le soglie stock, `STATUS` FULL o NOT_CHARGING dal caricatore, `CHARGE_COUNTER`. |
| 2 | kernel `0109-usb-dwc3-t545-vbus-off-on-detach.patch` | Ruolo `none` con dwc3 già periferica → `usb_udc_vbus_handler(gadget, false)`; ruolo `device` → `true`. |
| 4 | kernel `0110-drm-panel-t545-hx8279-samsung-pwm-table.patch` | Tabella `candela_map_table_revA`: livello 255 → PWM 202, 128 → 78. |
| 10 | `scripts/orb/build-kernel-a17.sh` | `THERMAL_EMERGENCY_POWEROFF_DELAY_MS=5000`, `HARDENED_USERCOPY`, `INIT_ON_ALLOC_DEFAULT_ON`. |
| 5 | ROM: `t545-rtc.sh`, `init.t545.nostro.rc`, `sepolicy-nostro/` | Salva ogni 30 min "ora di sistema − RTC" in `/data/vendor/t545/rtc_offset` (solo se l'ora è plausibile, dopo nov. 2023) e all'avvio (`post-fs-data`) porta l'orologio avanti a RTC + offset. Dominio SELinux `t545_rtc` con solo `sys_time`. |
| 6 | ROM: `init.t545.nostro.system_ext.rc` | `sched_util_clamp_min_rt_default 0` dal dominio `init` (a `vendor_init` AOSP non permette di scrivere `proc_sched`). |
| 7, 9 | ROM: `prepare-los24.sh` | `sed` su `fstab.qcom` (via `fsync_mode=nobarrier`) e su `t545-setup.sh adsp` (noise gate 63/2/6 su SpkL e SpkR). Provato due volte con GNU sed su una copia: idempotente, `sh -n` ok. |

### B. Verifiche dopo il flash

- A cavo staccato compare `PM: suspend entry` e il consumo a riposo scende. Una sveglia sveglia il tablet (punto 39).
- Carica completa: tensione finale 4,22 V, percentuale coerente (punto 33).
- `dmesg | grep "t545 PMIC"` dopo ogni avvio. Se c'è un nuovo spegnimento, la causa (punto 31).

### C. Lavoro separato sul DTB (stub da rigenerare con `groups.py`)

- ADC e allarme termico dei PMIC, con zone termiche di batteria, caricatore e pelle (punto 4).
- Sensore di Hall della cover (punto 35).
- `rpmh-stats` per misurare la sospensione profonda (punto 22).
- Recupero di circa 43 MB di RAM (punto 40).

### D. Build finale (chiavi nostre e wipe)

- Coda comandi eMMC e cifratura hardware ICE (punti 13, 14).
- Partizione `/metadata` (punto 25).
- Pulizia delle opzioni di debug, `dmesg_restrict`, `perf_event_paranoid`, rimozione di `init.t545.debug.rc` (punti 8, 41).

### E. Da approfondire quando serve

- Taratura DDR dell'eMMC: oggi nessun errore (punto 12).
- Valori originali del boost degli amplificatori e firmware di protezione degli altoparlanti dal `vendor.img` stock (punto 15).
- Sensori SAR, solo se si attiva l'LTE (punto 27).
- Origine di `GP_FAULT1` sul PM660L, al prossimo episodio (punto 31).

## Proposta per la prossima build (stesura precedente, superata dalla conclusione)

**Nella prossima build** (solo codice e init, nessun DTB), aggiornata dopo il terzo giro:
- **punto 18: BATREG a 4,22 V (il più urgente);**
- **punto 20: rilascio del wakeup USB al distacco;**
- punto 23: `sched_util_clamp_min_rt_default 0` (init rc);
- punto 28: luminosità massima come Samsung (tabella PWM);
- punto 33: `CHARGE_COUNTER` nel fuel gauge;
- punto 36: noise gate degli amplificatori (mixer_paths);
- punto 24: togliere `fsync_mode=nobarrier` (fstab);
- punti 1 e 2: patch al driver del caricatore;
- punto 5: init rc;
- punti 7 e 8: config;
- punto 12: DDR eMMC, se dmesg mostra errori o comunque come taratura Samsung.

**Prima**, con il tablet collegato e in sola lettura:
- registri del caricatore (punto 2);
- temperatura del fuel gauge (punto 3);
- LMh (punto 10);
- errori `mmc0` in dmesg (punto 12);
- registri del boost CS35L41 (punto 15).

**Lavori separati:**
- punto 4: DTB con ADC e allarme termico, più rigenerazione dello stub; nello stesso giro il sensore di Hall della cover (punto 35);
- punti 13 e 14: CQE e cifratura hardware, nella build finale con wipe;
- punto 15: protezione altoparlanti con il firmware DSP.
