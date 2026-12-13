#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Regression checks for the three a17-n52r / #15b builds in t545-build."""
import gzip
import hashlib
import re
import struct
import subprocess
import sys
import zlib
from pathlib import Path

if not __debug__:
    sys.exit('Run without Python optimization to enable assertions')
repo = Path(__file__).resolve().parents[2]
fw = repo / 'firmware'
ref = fw / 'a17-n52r/unpacked'
out = repo / 'kernel/out/boot-a17'
rd = (ref / 'initramfs.cpio.gz').read_bytes()
assert gzip.decompress(rd) == (ref / 'initramfs.cpio').read_bytes()


def sorted_tree(path):
    return subprocess.check_output(['dtc', '-q', '-I', 'dtb', '-O', 'dts', '-s', path])


for mode in ('release', 'custom', 'probe'):
    folder = out / mode
    subprocess.run(['sha256sum', '-c', 'boot.img.sha256'], cwd=folder, check=True)
    img = (folder / 'boot.img').read_bytes()
    assert len(img) == 64 << 20 and img[:8] == b'ANDROID!'
    size, = struct.unpack_from('<I', img, 8)
    kernel = img[4096:4096 + size]
    assert not any(img[4096 + size:])
    digest = hashlib.sha1(kernel + struct.pack('<I', size) + bytes(16 if mode == 'release' else 12))
    assert img[576:596] == digest.digest()
    stream = zlib.decompressobj(31)
    payload = stream.decompress(kernel)
    assert stream.eof and stream.unused_data == (ref / 'ok_dtb0.dtb').read_bytes()
    stub = payload[:0x20000]
    assert struct.unpack_from('<Q', stub, 16)[0] == len(payload)
    dtb = (folder / 'board.dtb').read_bytes()
    tree = sorted_tree(folder / 'board.dtb')
    original = sorted_tree(ref / 'board.dtb')
    if mode == 'release':
        assert img == (ref / 'boot_release.img').read_bytes()
        assert payload == (ref / 'payload.bin').read_bytes()
    if mode == 'custom':
        with gzip.open(fw / 'per-pc/boot-a17-gruppoA-b.img.gz') as f:
            assert img == f.read()
    if mode != 'probe':
        assert tree == original and dtb == (ref / 'board.dtb').read_bytes()
        assert stub == (ref / 'stub.bin').read_bytes()
    else:
        assert re.sub(rb'^\s*t545,layout-test = [^;]+;\n', b'', tree, flags=re.M) == original
        assert stub != (ref / 'stub.bin').read_bytes()

    image = (ref / 'Image' if mode == 'release' else repo / 'kernel/out/a17/Image').read_bytes()
    assert payload[0x20000:0x32ac000] == image.ljust(0x328c000, b'\0')
    roff = 0x32c2000 if mode == 'probe' else 0x32c1000
    assert payload[0x32ac000:roff] == dtb.ljust(roff - 0x32ac000, b'\0')
    assert payload[roff:] == rd.ljust(0x4af000, b'\0')
    # In this pinned chain2, x26 = base + KSZ. Decode ADD x1,x26,#imm,LSL #12.
    insn, = struct.unpack_from('<I', stub, 0x14a4)
    assert insn & 0xffc003ff == 0x91400341
    assert 0x328c000 + ((insn >> 10) & 4095) * 4096 == roff
    for name, value in [('start', 0x84b00000), ('end', 0x84b00000 + len(rd))]:
        cells = subprocess.check_output(['fdtget', '-tx', folder / 'board.dtb',
                                         '/chosen', 'linux,initrd-' + name]).split()
        assert [int(x, 16) for x in cells] == [0, value]
    groups = (folder / 'groups.h').read_text()
    offsets = re.search(r'goff\[50\] = \{([^}]+)', groups)[1]
    positions = [int(x, 16) for x in offsets.split(',')]
    assert struct.pack('<50I', *positions) in stub
    assert all(dtb[n:n+9] == b'disabled\0' for n in positions)
    print(f'{mode} verified, DTB {len(dtb)} bytes, initrd at {roff:#x}')
