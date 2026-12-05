# android-sm-t545

Progetto sperimentale per portare Android 16/17 sul **Samsung Galaxy Tab Active Pro LTE (SM-T545, `gtactivexl`, SDM670)**.

**Stato:** Android 17 (release a17-n52r di klarnet2009) avviato in SELinux enforcing (2026-12-05) — vedi [docs/a17-status.md](docs/a17-status.md). Prossimo: build da sorgente con app Google.

## Documenti
| File | Contenuto |
|---|---|
| [docs/roadmap.md](docs/roadmap.md) | Verdetto di fattibilità, confronto strategie, piano |
| [docs/research.md](docs/research.md) | Progetti esistenti (verificati/dichiarati), strumenti |
| [docs/hardware.md](docs/hardware.md) | Componenti hardware |
| [docs/treble-analysis.md](docs/treble-analysis.md) | Treble, VINTF, partizioni, AVB |
| [docs/firmware.md](docs/firmware.md) | Firmware stock, ripristino, checklist pre-flash |
| [docs/flash-plan.md](docs/flash-plan.md) | Piano del primo flash: root/backup, primo avvio GSI, anti-bootloop |
| [docs/bringup-status.md](docs/bringup-status.md) | Stato hardware Android 16 GSI, analisi SELinux |
| [docs/a17-plan.md](docs/a17-plan.md) | Milestone 2: Android 17 (release di prova e build da sorgente) |
| [docs/a17-status.md](docs/a17-status.md) | Stato hardware Android 17 (release a17-n52r) |

## Diagnostica
```bash
brew install --cask android-platform-tools   # se manca adb
scripts/diagnose.sh                          # solo letture, nessuna modifica al tablet
```
Produce `diagnostics/summary-<data>.md` (versionabile, identificativi rimossi) e
`diagnostics/<data>/` (grezzo, git-ignored).

## Regole
- Niente firmware, immagini, blob proprietari, chiavi o dump con identificativi nel repository (vedi `.gitignore`).
- Nessun flash senza checklist di `docs/firmware.md` completata.
- Ogni affermazione è marcata come verificata / dichiarata / ipotesi.
