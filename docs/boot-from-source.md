# A17 boot from source

[V] Imported klarnet2009/linux-sm-t545 at `f2c65235a45a54496d0a46cb9eff023ccadb9883`.
The original shell scripts under `boot/` are archived as text because they
assume the upstream filesystem and remove directories there. The A17N52R
recipe selects A1718R. The font array is already present in the pinned
source, so no font generator is needed.

[V] The missing includes are embedded in upstream kernel patches. The
prepared VM kernel tree supplies their applied versions, including Venus.
Using the A17 DTS with those includes, the release bootargs and regenerated
initrd bounds produced the exact release DTB. The applied names
`t545-disable.dtsi` and `t545-gcc-protected.dtsi` correspond to the recipe's
disable.k and gcc-static choices.

[V] AArch64 disassembly of stub.bin shows a branch to 0x40, vectors at
0x800, main at 0x1bdc and stack_top at 0xd870. The reconstructed linker
script uses relative origin zero, head first, rodata at 0x4308 and data
at 0x5870 for this build. The code is position independent. The Android
header kernel offset is 0x8000. Instructions at 0x205c and 0x206c load
the low and high halves of BISECT_ID 0x6b11572e. Both BUILD_ID strings
read A1718R. With these values the entire padded stub matches.

[V] The newc manifest records order, modes, inode numbers, ownership,
timestamps and device numbers from the release cpio. All 144 entries
matched the extracted rd/ modes and file bytes. For the archive alone,
remove the added SPDX comment from upstream init. Compile reboot2.c with
Android r547379 build 13290119, identified from the ELF comment. BusyBox,
init_first_stage and the complete km/ file set still come from rd/.
This includes km/adb_keys (709 bytes), copied by init. No key contents
are tracked. [I] Review that trust configuration before any device test.
