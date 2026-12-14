#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Check the freshly assembled Android 17 boot image before publishing it."""
import gzip
import struct
import subprocess
import sys
import zlib
from pathlib import Path


def check(ok, item):
    if not ok:
        sys.exit(f'boot image check failed: {item}')


def chosen(prop):
    cells = subprocess.check_output(['fdtget', '-tx', 'board.dtb', '/chosen', prop]).split()
    check(len(cells) == 2, prop)
    return int(cells[0], 16) << 32 | int(cells[1], 16)


img = Path('boot.img').read_bytes()
check(len(img) == 64 << 20 and img[:8] == b'ANDROID!', 'boot header')
size, = struct.unpack_from('<I', img, 8)
stream = zlib.decompressobj(31)
payload = stream.decompress(img[4096:4096 + size])
check(stream.eof and len(stream.unused_data) == 364392, 'stock dt0 boundary')
check(struct.unpack_from('<Q', payload, 16)[0] == len(payload), 'stub payload length')
check(payload == Path('payload.bin').read_bytes(), 'payload round trip')
dtb = Path('board.dtb').read_bytes()
rd = Path('initramfs.cpio.gz').read_bytes()
start = chosen('linux,initrd-start')
check(start == 0x84b00000 and chosen('linux,initrd-end') == start + len(rd), 'initrd range')
offset = len(payload) - ((len(rd) + 4095) // 4096 * 4096)
board = offset - ((len(dtb) + 4095) // 4096 * 4096)
check(payload[board:board + len(dtb)] == dtb, 'board DTB')
check(payload[offset:offset + len(rd)] == rd, 'ramdisk placement')
cpio = gzip.decompress(rd)
names = subprocess.check_output(['cpio', '--quiet', '-it'], input=cpio).decode().splitlines()
expected = {'.', 'bin', 'dev', 'proc', 'sys', 'tmp', 'km', 'km/regdb', 'init', 'bin/reboot2',
            'bin/busybox', 'bin/init_first_stage', 'km/regdb/regulatory.db', 'km/regdb/regulatory.db.p7s'}
check(len(names) == len(expected) and set(names) == expected, 'ramdisk allowlist')
first = subprocess.check_output(['cpio', '--quiet', '-i', '--to-stdout', 'bin/init_first_stage'], input=cpio)
check(first == Path(sys.argv[1]).read_bytes(), 'first-stage init')
print(f'Verified {len(names)} entries, {len(rd)} compressed bytes, initrd at {offset:#x}')
