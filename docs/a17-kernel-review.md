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

## Non coperto in questo giro

Le altre tarature di scheda come quella USB (Wi-Fi, audio CS35L41, eMMC, touch): le ho guardate solo in superficie. Vanno confrontate valore per valore con i dtsi Samsung come secondo passaggio.

## Proposta per la prossima build

**Nella prossima build** (solo codice e init, nessun DTB):
- punti 1 e 2: patch al driver del caricatore;
- punto 5: init rc;
- punti 7 e 8: config.

**Prima**, con il tablet collegato e in sola lettura:
- registri del caricatore (punto 2);
- temperatura del fuel gauge (punto 3);
- LMh (punto 10).

**Lavoro separato:** punto 4 (DTB con ADC e allarme termico, più rigenerazione dello stub).
