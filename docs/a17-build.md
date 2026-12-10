# Build Android 17 da sorgente (avviata 2026-12-05)

Legenda: **[V]** verificato da noi · **[D]** dichiarato · **[I]** ipotesi.

## Corrispondenza sorgenti ↔ release a17-n52r
| Elemento | Esito |
|---|---|
| Base kernel | `gitlab.com/sdm670-mainline/linux` tag `sdm670-v6.19.10` = commit `f82d19cf0dc9`, lo stesso che compare nella stringa di versione del kernel della release (`6.19.10-t545-poc-gf82d19cf0dc9-dirty`) [V] |
| Configurazione kernel | `kernel/config/t545.config` **identica** a `/proc/config.gz` del kernel in esecuzione (0 differenze nelle righe `CONFIG_`) [V] |
| Compilatore release | Android clang 20 (r547379); noi usiamo clang 18 di Ubuntu [V] → binari non identici, funzioni uguali [I] |
| Immagine boot | formato "stage-1": `boot.img` stock-compatibile con dentro uno stub (128 KiB) che carica kernel + DTB + initramfs propri [V] |

## Immagine boot: file mancanti nel repository [V]
`boot/stage1/build_stage1_a17.sh` usa file **non pubblicati**:
`t545-usb.dtsi`, `t545-emmc.dtsi`, `t545-memory.dtsi`, `t545-disable.k.dtsi`, `t545-gcc-static.dtsi`,
`t545-mic.dtsi`, `t545-headset.dtsi`, `t545-misc.dtsi`, `t545-venus.dtsi`, `t545-otg.dtsi` (inclusi dal DTS),
`stage0/stage0.ld`, `stage0/gen_font.py`, `stage0/ok_dtb0.dtb`, `stage0/cmdline_ok.txt`, busybox, `km/` dell'initramfs.

Ricostruibili da noi:
- `ok_dtb0.dtb` e `cmdline_ok.txt`: dal `boot.img` (stock o release) [V estratti].
- DTB della scheda e initramfs: estratti dal `boot.img` della release (`firmware/a17-n52r/unpacked/`, git-ignored) [V].
- `stage0.ld`: da riscrivere (lo stub deve stare all'inizio del payload) [I].
- File `.dtsi`: si possono ricavare decompilando il DTB della release, ma vanno riscritti a mano [I].
→ Da chiedere all'autore (issue) prima di reinventarli.

## Nota di sicurezza [V]
L'initramfs della release contiene `km/adb_keys` (una chiave pubblica adb dell'autore), che uno script rc copierebbe in
`/data/misc/adb/adb_keys`. Sul nostro tablet quel file contiene **solo la chiave del nostro Mac**: la chiave dell'autore
non è attiva. Nella nostra build va comunque rimossa.

## Kernel
Script: `scripts/orb/build-kernel-a17.sh` (VM OrbStack `t545-build`, clang 18, patch 0001-0024, 18 moduli).
Modalità `debug-wifi`: aggiunge solo `ATH10K_DEBUGFS` (vedi sotto).

### Risultato (2026-12-05) [V]
- Patch 0001-0024 applicate **senza commit** (come l'autore) → versione identica alla release:
  `6.19.10-t545-poc-gf82d19cf0dc9-dirty` (vermagic dei moduli uguale; `MODVERSIONS` e firma moduli disattivati).
- `Image` + 18/18 moduli out-of-tree compilati senza errori con clang 18 (circa 4 min la prima volta, 35 s dopo).
- Kbuild non accetta percorsi con spazi in `M=`: i moduli vengono copiati nella VM prima di compilarli.

## Boot di prova con il nostro kernel ("kernel swap") [V]
`scripts/a17_kernel_swap.py` sostituisce **solo il kernel** nel `boot.img` della release: stub stage-1, DTB della scheda,
initramfs e `dtb0` stock restano quelli della release (così non servono i file mancanti).
- Lo stub ha gli offset compilati dentro → il nuovo `Image` deve stare nella regione della release (53 002 240 byte)
  con `image_size` ≤ 54 919 168. Viene completato con zeri.
- Autotest: rimettendo il kernel della release si ottiene un payload identico byte per byte.
- `mkbootimg` AOSP con i parametri dello script dell'autore ricostruisce il `boot.img` della release identico
  tranne i 20 byte dell'`id` SHA-1 (non verificato dal bootloader sbloccato) [V].
- Kernel debug Wi-Fi: con `ATH10K_DEBUG` + debugfs cfg80211/mac80211 era 129 KiB troppo grande. Togliere `IKCONFIG`
  **non funziona** [V, Flash 5 del 2026-12-05]: Android 17 si blocca in avvio, `system_server` termina con
  `Kernel configs could not be fetched. b/151092221` (il controllo VINTF legge `/proc/config.gz`). Il tablet resta sul logo.
  Soluzione: solo `ATH10K_DEBUGFS`, `IKCONFIG` attivo → 53 000 704 byte, entra (`AP_A17_boot_wifidebug2.tar`).

| File (`firmware/odin-flash5/`) | Contenuto |
|---|---|
| `AP_A17_boot_nostrokernel.tar` | boot release con il nostro kernel, stessa config |
| `AP_A17_boot_wifidebug2.tar` | idem + debugfs ath10k (il primo `wifidebug` senza IKCONFIG non avvia) |
| `AP_A17_boot_release.tar` | boot originale della release (ritorno) |

Rischi: solo partizione `boot`; `/data` e sistema intatti. Se non avvia, dopo 3 tentativi la release entra in modalità
di emergenza (schermo nero) → Download mode (Vol Giù + Vol Su 60-90 s) → `AP_A17_boot_release.tar`.

## Prossimo: LineageOS 24 sul PC Windows (WSL2) [I]
Serve per: app Google (MindTheGapps `cinnamonbun`), chiavi nostre, rimozione `adb_keys` dell'autore, correzioni sepolicy.
1. WSL2 Ubuntu 24.04, disco virtuale sullo SSD da 1 TB (≥ 400 GB liberi), `.wslconfig` con ~24 GB RAM + 32 GB swap.
2. `repo init` LineageOS 24 + `repo sync` (~150 GB di sorgenti, molte ore di download).
3. Device tree e patch da `android/a17/`, MindTheGapps in `vendor/gapps`, blob estratti dal nostro tablet.
4. Mesa 26.2.5 e libcamera v0.7.2 (ricette in `build-recipes/`); chiavi in `vendor/lineage-priv/keys/` (mai su git).
5. `m systemimage vendorimage` → AP tar con `boot` "kernel swap" finché mancano i file dello stage-1.

## Preparazione LineageOS 24 (2026-12-05)
- WSL2 sul PC: Ubuntu 24.04, 16 CPU, 22 GB RAM + 32 GB swap, disco virtuale su C: (SSD, 572 GB reali liberi).
  Download sorgenti `lineage-24.0` avviato con `scripts/wsl/setup-los24.sh` [V].
- File vendor (`vendor/samsung/gtactivexl`): `scripts/a17_populate_vendor.py` legge `device.mk` e copia i file dalla
  vendor della release (estratta con `fsck.erofs`), i 18 `.ko` dalla nostra build kernel. Passo 1: 41 copie + 5 cartelle,
  85 file, nessun mancante [V]. Le cartelle `find-copy-subdir-files` (camera/sensori/impronta) usano elenchi presunti [I]:
  dopo la prima build si confronta `vendor-files.txt` con la vendor della release (passo 2).
  Mesa, libcamera, rmtfs/tqftpserv/hexagonrpcd per ora sono i **prebuilt della release** [D], da ricompilare in seguito.
- `scripts/wsl/prepare-los24.sh`: device tree + patch (commit del port fissato `f2c65235a45a`), toglie `adb_keys`
  dell'autore, aggiunge MindTheGapps `cinnamonbun` (`vendor/gapps/arm64/arm64-vendor.mk`; APK dentro il repo).
- `scripts/wsl/build-los24.sh`: `T545_RELEASE=true`, `userdebug`, `m systemimage vendorimage`, AP tar con il boot
  "kernel swap". Primo passo con **test-keys**; chiavi nostre (incluse quelle APEX) in un secondo momento.

### Kernel con log del driver Wi-Fi (2026-12-05)
`EXTRA_CFG='-e ATH10K_DEBUG -d NFS_FS -d HIBERNATION' build-kernel-a17.sh <repo> debug-wifi`: NFS e ibernazione
(inutili su Android) tolti per fare spazio. Image 50 846 208 B (regione 53 002 240), IKCONFIG mantenuto.
Boot = `a17_kernel_swap.py` con `payload-bdf.bin` → `AP_A17_boot_wifilog.tar` (sha256 `9815c772…`).
Log attivati a runtime: `echo <maschera> > /sys/module/ath10k_core/parameters/debug_mask` (dmesg, livello debug).

## Prima build nostra: boot bloccato sul logo, blob vendor mancanti (2026-12-06)

- Sintomo [V]: logo LineageOS per oltre 20 minuti. Con la build di diagnosi (`T545_DEBUG=1`) adb funziona e il crash buffer
  mostra `android.hardware.gatekeeper-service.t545` in crash ogni 5 s con `Check failed: gatekeeper->init()`.
- Causa [V]: `a17_populate_vendor.py` (passo 1) elencava solo 3 file per `fp/lib64`; mancava `hw/gatekeeper.mdfpp.so`.
  Il confronto passo 2 (vendor della release estratta vs `vendor-files.txt` della nostra build) dà 15 blob mancanti:
  - gatekeeper/impronta: `hw/gatekeeper.mdfpp.so`, `libcrv300.so`, `libbauthserver.so`, `libbauthtzcommon.so`,
    `libsynaFpSensorTestNwd.so`, `libegis_fp_normal_sensor_test.so`, `libqfp_sensortest.so`;
  - sensori (dipendenze di `sensors.ssc.so`): `libssc.so`, `libssc_default_listener.so`, `libqmi_cci.so`,
    `libqmi_common_so.so`, `libqmi_encdec.so`, `libdiag.so`, `libsdsprpc.so`, `vendor.qti.hardware.dsp@1.0.so`.
  Gli altri 3 file della differenza (`etc/boringssl_self_test.{no_zygote,zygote32}.rc`, `firmware_mnt/image`) sono link
  simbolici, non contati da `vendor-files.txt` (`find -type f`).
- Correzione: elenchi `SUBDIRS` aggiornati nello script. Che il gatekeeper fosse l'unico blocco del boot è [I] fino alla prova.
- Esito [V] (2026-12-07, build di diagnosi con i 15 blob): `sys.boot_completed=1` in circa 1 minuto, crash buffer vuoto,
  gatekeeper/keymint/impronta/sensori/GNSS/NFC/camera/audio/wpa_supplicant in esecuzione, 15 sensori registrati
  (accelerometro, giroscopio, magnetometro, luce, prossimità, pressione, virtuali Qualcomm). GMS, GSF e Play Store installati.
  SELinux enforcing, verified boot orange (bootloader sbloccato).

## Stile Pixel da PixelOS, senza GMS (2026-12-07)
Fonte: repository di PixelOS su GitLab (`PixelOS-AOSP/proprietary_vendor_pixel_{gsans,sounds,launcher}`, ramo `seventeen`).
`prepare-los24.sh` li scarica in `vendor/pixel/` a commit fissati; `device/samsung/gtactivexl/t545-pixel.mk` sceglie i pezzi.
- Commit: gsans `704c1ad8`, sounds `7e322bfc`, launcher `67ed56a4` [V].
- Font Google Sans: `fonts_customization.xml`, i font su `product` e un overlay `config_*FontFamily` [V letto].
- Suoni Pixel: suonerie, notifiche e sveglie predefinite, più il selettore suonerie Google (`SoundPickerPrebuilt`, app non privilegiata) [V letto].
- Pixel Launcher versione tablet (`NexusLauncherReleaseTablet`): sostituisce Trebuchet e diventa anche la schermata Recenti (overlay `config_recentsComponentName`) [V letto].
  - Il file dichiara di essere estratto dall'OTA `rango-ota-cp2a.260605.012` (Pixel Tablet) [D]; la stessa versione cp2a della nostra base.
  - Lo sha1 del file corrisponde a quello fissato in `proprietary-files_tablet.txt` [V].
  - Certificato `O=Google Inc., CN=nexuslauncher`, sha256 `a86bdb05…a574d0` [V letto dall'APK]. Non confrontato con una fonte esterna: APKMirror e APKPure bloccano la lettura automatica.
- Esclusi:
  - l'app Meteo, perché è privilegiata e non ha un elenco di permessi;
  - i products `*.mk` di PixelOS, perché richiedono `WITH_GMS=true`.
- Permessi privilegiati del launcher: l'elenco del repo launcher è incompleto rispetto ai permessi chiesti.
  - Usiamo l'elenco completo che Google installa sui Pixel (`privapp-permissions-google-se.xml` del repo gms-17), copiato in `configs/permissions/`.
  - Con l'applicazione obbligatoria dei permessi privilegiati, un permesso mancante blocca l'avvio [I].
- Funzioni che chiedono Android System Intelligence (`com.google.android.as`), cioè "At a glance" e la ricerca: probabilmente non funzionano, perché MindTheGapps non la include [I].
- **Correzione 2026-12-09 [V]:** la prima build ha fallito con `overriding commands for target .../product/etc/fonts_customization.xml`.
  - LineageOS 24 installa già quel file (modulo soong) e ha già Google Sans Flex: l'overlay `org.lineageos.overlay.font.googlesansflex` è attivo sul tablet.
  - Tolto quindi gsans.
  - Dei suoni teniamo solo suonerie, notifiche e sveglie: i suoni `media/audio/ui` hanno gli stessi nomi di quelli AOSP e rischiano lo stesso conflitto [I].
- **Nota [V]:** la build precedente aveva ignorato del tutto `t545-nostro.mk`, perché mancava la riga `inherit-product` in `lineage_gtactivexl.mk`. Ora la aggiunge `build-los24.sh`.
- **Seconda correzione 2026-12-09 [V]:** `gen_build_prop: found duplicate sysprop assignments` su `ro.config.ringtone`, `ro.config.notification_sound` e `ro.config.alarm_alert`.
  - LineageOS li imposta già (Orion, Argon, Hassium), quindi abbiamo tolto i nostri.
  - I suoni Pixel restano installati e si scelgono a mano.
- **Esito sul tablet (2026-12-10) [V]:**
  - Pixel Launcher (`NexusLauncherActivity`) è la home e gestisce le Recenti (`config_recentsComponentName`).
  - Installati: SoundPicker Google, suonerie Pixel in `/product/media/audio`, keylayout in `/vendor/usr/keylayout`, elenco permessi privilegiati del launcher.
  - Nessun crash e nessun errore dei permessi privilegiati all'avvio.

## Stile Pixel, seconda parte: Sfondo e stile, orologi, At a Glance (2026-12-10)
- **"Sfondo e stile":** repo `themepicker` @ `28a194eb` [V].
  - Inclusi: `WallpaperPickerGoogleRelease` (sostituisce ThemePicker di Lineage), `PixelThemesStub2025`, `PixelWallpapers2025` e gli overlay Framework/PixelLauncher/Settings.
  - Esclusi, perché pesanti o pensati per i chip Tensor: sfondi AI, emoji, live e Magic Portrait, più l'overlay SystemUI che punta a Magic Portrait.
  - Tolto `PixelLauncherOverlay`: imposta il selettore sfondi di Lineage, in conflitto con l'overlay del themepicker.
- **Orologi:** repo `clocks` @ `ac4dbf81`, 7 plugin SystemUI firmati con la nostra chiave platform, più `SystemUIResPixelClocks` (`config_pluginAllowlist`) [V letto].
- **At a Glance:**
  - Android System Intelligence, `DevicePersonalizationAiAiPrebuiltPixel2025` da gms-17 @ `7feb3322`: oggetto Git LFS `e3cc000b…`, 120 MB, scaricato da `pixel-los24.sh` con verifica sha256 [V].
  - App Meteo Pixel dal repo launcher.
- **Firme [V letto dagli APK]:** tutte `O=Google Inc.` (ASI `CN=Android` `3af39ab9…`, Meteo `7751c458…`, selettore `CN=wallpaper_picker` `c991989a…`).
- **Permessi privilegiati:** elenchi completi di Google, dagli xml `privapp-permissions-google-{p,se}`.
  - ASI ha 36 permessi, Meteo 3, selettore 9, divisi per partizione (product e system_ext).
  - ASI chiede anche permessi fuori elenco (es. `DUMP`), come il launcher. Il launcher si avvia comunque con l'applicazione obbligatoria attiva [V], quindi il rischio è basso [I].
- **Spazio:** la partizione system è da 4,6 GiB (`BOARD_SYSTEMIMAGE_PARTITION_SIZE`); oggi l'immagine EROFS occupa 1,6 GiB. Si aggiungono circa 280 MB.

## App Google di base e densità (2026-12-10)
- **App Google al posto di quelle di LineageOS**, dal repo gms-17 @ `7feb3322`: file normali, non LFS, scaricati da `pixel-los24.sh` con sha256 fissato [V].
  - Calcolatrice (`afc22ea6…`, cert `CN=calculator_google`): `overrides` ExactCalculator.
  - Orologio (`71db2982…`, privilegiata, 3 permessi da `privapp-permissions-google-p.xml` più le notifiche): `overrides` DeskClock.
  - Calendar (`251af16a…`): `overrides` Etar.
  - Firme Google [V]; si aggiornano dal Play Store.
  - Se il tablet ha già la versione Play installata, diventa l'aggiornamento della versione di sistema. Serve la stessa firma: [I] probabile, non verificato perché il tablet era scollegato.
- **Densità:** `build-los24.sh` imposta `ro.sf.lcd_density` (240 di klarnet) da `T545_DENSITY`. Scala anche `lock_icon_padding` dell'overlay SystemUI: 26 px a 240, 30 px a 280.
- **Animazione di avvio Pixel:** non c'è nei repository di PixelOS. Sta solo nelle immagini di fabbrica dei Pixel (product). Rimandata insieme alle schermate di avvio.

## Prossima build ROM (2026-12-10): contenuto e controlli
- **Kernel:** `boot-a17-usbphy.img` (#13), con le patch 0103 (USB tiene sveglio il tablet quando è collegato), 0104 (LPM gadget spento) e 0105 (taratura PHY HS della scheda).
- **Stile Pixel:**
  - launcher tablet, suoni, Sfondo e stile, orologi, At a Glance (ASI + Meteo);
  - Calcolatrice, Orologio e Calendar Google al posto di ExactCalculator, DeskClock ed Etar.
- **Densità:** `T545_DENSITY=280`. Il padding del lucchetto viene scalato a 30 px.
- **Animazione di avvio nostra:**
  - originale, generata da `scripts/bootanim/gen-bootanimation.py` (600x600, 60 fps, 138 frame, zip senza compressione); anteprima in `docs/bootanimation-anteprima.gif`;
  - LineageOS la usa al posto della sua tramite `TARGET_BOOTANIMATION` (variabile ufficiale, `prebuilt_file` del genrule `gen-bootanimation.zip`): nessun target doppio.
  - **Se la build fallisse su `gen-bootanimation.zip`:** togliere la riga `TARGET_BOOTANIMATION` da `t545-pixel.mk`, si torna all'animazione Lineage.
- **Controlli nuovi in `build-los24.sh`, prima di compilare:**
  - il boot.img esiste ed è un boot Android;
  - lo zip dell'animazione è valido e senza compressione;
  - `t545-nostro.mk` è agganciato esattamente 1 volta;
  - densità e padding sono stati davvero applicati.
- **Revisione [V]:**
  - nessuna destinazione PRODUCT_COPY_FILES e nessun pacchetto doppio nei nostri .mk;
  - TARGET_COPY_OUT_PRODUCT = system/product, quindi bastano system e vendor;
  - gli overrides delle app Google sono gli stessi di PixelOS.
- **Dopo il flash:** `adb shell wm density reset`, perché la densità forzata a mano (280) non serve più.
