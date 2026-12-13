#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
# Android v1 envelope reconstructed from release a17-n52r and the #15b swap.
import hashlib
import struct
import subprocess
import sys
import zlib
from pathlib import Path

mode, firmware = sys.argv[1:]
stock = Path(firmware) / 'extracted/boot.img'
if stock.is_file():
    with stock.open('rb') as f:
        f.seek(15035248)  # T545XXS4CWJ1
        dt0 = f.read(364392)
else:
    dt0 = (Path(firmware) / 'a17-n52r/unpacked/ok_dtb0.dtb').read_bytes()
if hashlib.sha256(dt0).hexdigest() != '9a8dc09d7d62bb3f295b249c87721bcf4d9ed7de0b4d291492821a26438e3723':
    sys.exit('unexpected stock dt0')

if mode == 'release':
    compressed = subprocess.check_output(['gzip', '-9nc', 'payload.bin'])
    empty_sizes = 4
else:
    # Mac gzip.compress(..., mtime=0) used zlib with OS byte 255.
    stream = zlib.compress(Path('payload.bin').read_bytes(), 9, wbits=31)
    compressed = stream[:9] + b'\xff' + stream[10:]
    empty_sizes = 3

kernel = compressed + dt0
cmdline = (Path(__file__).parents[1] / 'stage0/cmdline_ok.txt').read_bytes().splitlines()[1]
if len(cmdline) >= 512 or len(kernel) + 4096 > 64 << 20:
    sys.exit('command line or image too large')
header = bytearray(4096)
# Android 11.0.0, October 2023. No ramdisk, second stage or recovery DTBO.
struct.pack_into('<8s10I16s512s', header, 0, b'ANDROID!', len(kernel), 0x8000,
                 0, 0, 0, 0, 0x1e00000, 4096, 1, 0x1600017a, b'SRPSE21A004', cmdline)
header[576:596] = hashlib.sha1(kernel + struct.pack('<I', len(kernel)) + bytes(4 * empty_sizes)).digest()
struct.pack_into('<I', header, 1644, 1648)
with open('boot.img', 'wb') as out:
    out.write(header)
    out.write(kernel)
    out.truncate(64 << 20)
