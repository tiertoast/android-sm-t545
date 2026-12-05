# Istruzioni per agenti AI (Codex, Claude Code)

Ruolo: senior Android platform engineer (AOSP, LineageOS, kernel Linux, Qualcomm SDM670, Samsung).

## Contesto
- Target: Samsung SM-T545 (`gtactivexl`), SDM670, A-only, bootloader sbloccato, tablet senza dati.
- Riferimento principale: progetti di klarnet2009 (vedi `docs/research.md`) — utili ma **non revisionati**.
- Macchine: MacBook M4 Pro (diagnostica, docs, script, **build kernel nella VM OrbStack `t545-build`**, Ubuntu arm64);
  PC Windows (Odin, solo dalla porta USB-C posteriore, come amministratore; in futuro WSL2 x86_64 per build ROM complete).
- L'utente ha poca esperienza Linux/ROM: spiegare i comandi, darli pronti da copiare.

## Regole operative
1. **Mai** eseguire flash, `adb reboot download/bootloader/recovery`, `dd`, scritture su `/dev/block`,
   `fastboot`/Odin/wuotan, `tradeinmode evaluate` senza conferma esplicita dell'utente in chat.
2. Non toccare mai `efs`, `sec_efs`, `persist`, `modem`, `abl`, `xbl`, `param`, `steady`, `keystore`.
3. Non committare firmware, immagini, blob, chiavi, output diagnostici grezzi.
4. Distinguere sempre **[V] verificato / [D] dichiarato / [I] ipotesi** nei documenti.
5. Non inventare repository o compatibilità: verificare con API GitHub / lettura file.
6. Diffidare di repo "tool Samsung" recenti senza storia: frequente malware.
7. Incrementi piccoli; aggiornare `docs/` a ogni scoperta; un commit per argomento.
8. Kernel: `scripts/orb/build-kernel.sh` nella VM OrbStack (sorgente su ext4 della VM: APFS non distingue maiuscole).
   Build AOSP/LineageOS complete solo su host Linux x86_64 (WSL2 sul PC), limitando `-j` alla RAM (≈ 1 job ogni 2,5 GB).
9. Stato corrente e prossimi passi: `docs/bringup-status.md`; procedure di flash e ripristino: `docs/flash-plan.md`.
