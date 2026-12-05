# Firmware originale e procedura di ripristino

## Firmware di riferimento
**Stato del tablet [V, 2026-12-04]:** `T545XXS4CWJ1_B2BF`, Android 11, patch 2023-10-01, CSC `ITV` (Italia),
binario bootloader **S4**, bootloader sbloccato (`orange`), `warranty_bit=0`.

- **`T545XXS4CWJ1`** — Android 11 (One UI 3 / "OS4"), ottobre 2023: ultimo firmware noto, ed è la base
  richiesta dai port di klarnet2009. Fonte elenco: SamMobile.
- Regione/CSC: **ITV** → scaricare con Bifrost `SM-T545` / `ITV`.
- Il quinto carattere dopo `T545XX` (es. `S4`) è il **binario del bootloader**: non si può tornare a un
  binario inferiore. Annotare quello attuale da `ro.bootloader`.

## Download (macOS)
```bash
brew install --cask bifrost
```
Bifrost scarica direttamente dai server Samsung (FUS). Inserire modello `SM-T545`, regione CSC.
Salvare in `firmware/` (git-ignored) e annotare qui nome file + SHA-256:

| File | SHA-256 |
|---|---|
| `SM-T545_2_20231024162211_d83z1rp00l_fac_T545XXS4CWJ1_B2BF_T545OXM4CWG4_B2BF_T545XXS4CWJ3_B2BF_T545XXS4CWJ1_B2BF_ITV.zip` (5,2 GB, scaricato 2026-12-04 con Bifrost 2.1.4, `unzip -t` OK) | `26d414dac290bc44d4da1dd1aadaba3fb411a9af3b323ed5edb15a3c2b21fe1c` |

Contenuto [V]:

| Slot Odin | File | Versione | Dimensione |
|---|---|---|---|
| BL | `BL_T545XXS4CWJ1_B2BF_…tar.md5` | bootloader S4, CWJ1 | 58 MB |
| AP | `AP_T545XXS4CWJ1_B2BF_…_meta_OS11.tar.md5` | Android 11, CWJ1 | 5,3 GB |
| CP | `CP_T545XXS4CWJ3_B2BF_…tar.md5` | modem CWJ3 | 43 MB |
| CSC | `CSC_OMC_OXM_T545OXM4CWG4_B2BF_…tar.md5` | multi-CSC OXM (include ITV), **ripristino pulito** | 368 MB |
| CSC | `HOME_CSC_OMC_OXM_T545OXM4CWG4_B2BF_…tar.md5` | stesso, **conserva i dati** | 368 MB |

Build del 24-10-2023, changelist 23809241 (coincide con il suffisso del kernel stock `4.9.227-23809241`).

Contenuto atteso: `AP_*.tar.md5` (boot, system, vendor, vbmeta, recovery…), `BL_*` (bootloader),
`CP_*` (modem), `CSC_*` / `HOME_CSC_*`.

## Flash di ripristino
- **Windows + Odin 3.14** (metodo standard Samsung): BL + AP + CP + CSC (non HOME_CSC per ripristino pulito).
- **macOS**: `wuotan` (Rust, protocollo Odin) è l'unica opzione moderna nota; Heimdall non è più mantenuto
  in Homebrew. Da testare solo dopo avere un ripristino Odin funzionante come piano B.
- Ingresso Download mode: tablet spento, Volume Giù + Volume Su collegando il cavo USB.
  Uscita: Volume Giù + Power ~10 s.

## Download mode osservato [V, 2026-12-04]
| Voce | Valore | Significato |
|---|---|---|
| CURRENT BINARY | Samsung Official | nessuna immagine custom flashata finora |
| FRP LOCK | OFF | nessun account Google che blocchi il ripristino |
| OEM LOCK | OFF (U) | bootloader sbloccato |
| WARRANTY VOID | 0x0 | Knox intatto (diventerà 0x1 al primo flash non ufficiale) |
| QUALCOMM SECUREBOOT | ENABLE | normale: la catena di avvio Qualcomm resta firmata, si sostituiscono solo boot/system/vendor |
| RP SWREV | B4(1,1,1,4,1,1) K4 S4 | indice anti-rollback bootloader 4: non si può flashare firmware con binario < 4 |
| SECURE DOWNLOAD | ENABLE | normale per Samsung |
| KG STATUS | assente | nessun blocco Knox Guard |

Il `DID` mostrato a schermo è un identificativo del dispositivo: non va riportato nel repository.

## Prima di QUALSIASI flash (checklist)
- [x] Firmware stock completo scaricato e checksum annotato (2026-12-04).
- [x] Odin funzionante sul PC Windows: driver USB Samsung installati, Odin rileva il tablet (`ID:0/005 Added!`).
- [x] Download mode: `OEM LOCK: OFF (U)`, `FRP LOCK: OFF`, nessuna riga `KG STATUS` (Knox Guard assente).
- [x] Annotati: binario bootloader, versione firmware, CSC.
- [x] (2026-12-04) backup di `efs` e `persist` + altre 49 partizioni, verificato — vedi `flash-plan.md` §1.3.
- [x] Procedura di uscita da bootloop scritta (`flash-plan.md`) e già messa alla prova (factory reset da recovery).
