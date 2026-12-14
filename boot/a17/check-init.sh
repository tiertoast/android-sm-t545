#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Inspect the ELF without executing it on the build host.
set -euo pipefail
export LC_ALL=C
elf=$(readelf -Whld "$1" 2>/dev/null) || elf=
if ! grep -Eq 'Machine: +AArch64' <<<"$elf" ||
   ! grep -Eq 'Type: +(EXEC|DYN)' <<<"$elf" ||
   grep -Eq 'INTERP|\(NEEDED\)' <<<"$elf" ||
   ! grep -aqF 'first_stage_init.cpp' "$1"; then
    echo "Expected a static arm64 init_first_stage from the LineageOS ramdisk. See docs/boot-from-source.md" >&2
    exit 1
fi
