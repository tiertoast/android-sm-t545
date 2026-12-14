/* SPDX-License-Identifier: GPL-2.0-only */
/* Reconstructed from the reference boot image. Position-independent, offsets from _start. */
ENTRY(_start)
SECTIONS {
  . = 0;
  .text : { *(.text.head) *(.text .text.*) }
  .rodata : { *(.rodata .rodata.*) }
  .data : { *(.data .data.*) }
  .bss : { *(.bss .bss.* COMMON) }
  _image_end = .;
}
ASSERT(_image_end <= 0x20000, "stage1 exceeds reserved area")
