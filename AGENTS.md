# Instructions for AI agents (Codex, Claude Code)

Role: senior Android platform engineer (AOSP, LineageOS, Linux kernel, Qualcomm SDM670, Samsung).

## Context
- Target: Samsung SM-T545 (`gtactivexl`), SDM670, A-only, unlocked bootloader, tablet without personal data.
- Main reference: the original port (see README credits). See `docs/research.md` for context and verify imported code independently.
- Machines: a Mac (diagnostics, docs, scripts, **kernel builds in the OrbStack VM `t545-build`**, Ubuntu arm64);
  a Windows PC (Odin, rear USB-C port only, run as administrator; WSL2 x86_64 for full ROM builds).
- The owner has little Linux/ROM experience: explain commands and give them ready to copy.

## Operating rules
1. **Never** run a flash, `adb reboot download/bootloader/recovery`, `dd`, writes to `/dev/block`,
   `fastboot`/Odin/wuotan or `tradeinmode evaluate` without explicit confirmation from the owner in chat.
2. Never touch `efs`, `sec_efs`, `persist`, `modem`, `abl`, `xbl`, `param`, `steady`, `keystore`.
3. Never commit firmware, images, blobs, keys or raw diagnostic output (serials, MACs, network names).
4. Always mark statements in the docs as **[V] verified / [D] declared by others / [I] hypothesis**.
5. Don't invent repositories or compatibility: check with the GitHub API or by reading the files.
6. Distrust recent "Samsung tool" repositories without history: they are often malware.
7. Small increments; update `docs/` after each discovery; one commit per topic.
8. Kernel: `scripts/orb/build-kernel-a17.sh` for Android 17 and `scripts/orb/build-kernel.sh` for the legacy GSI in the OrbStack VM (sources on the VM's ext4: APFS is case-insensitive).
   Full AOSP/LineageOS builds only on a Linux x86_64 host (WSL2 on the PC), limiting `-j` to the RAM (≈ 1 job per 2.5 GB).
9. Current state and next steps: `docs/current-state.md`; flashing and recovery procedures: `docs/flash-plan.md`.
