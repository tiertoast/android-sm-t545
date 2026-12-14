#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""layout.py <Image> <dtb> <initramfs>  -> prints the -D flags the stage1 stub is compiled with.
   assemble.py-style mode:  layout.py --assemble <stub> <Image> <dtb> <initramfs> <out>"""
import struct
import sys

STUB_AREA = 0x20000


def pad(n, a=4096):
    return (n + a - 1) // a * a


def sizes(kimg, dtb, rd):
    k = open(kimg, 'rb').read()
    kimgsz = struct.unpack_from('<Q', k, 16)[0]
    if k[56:60] != b'ARMd' or struct.unpack_from('<Q', k, 8)[0] != 0x80000 or not kimgsz:
        raise ValueError('expected T545 arm64 Image with text_offset 0x80000')
    # Reconstructed from the reference boot image. Keep its slot and cache flush
    # extent for smaller kernels (#15b), allowing either to grow independently.
    ksz = max(pad(len(k)), 0x328c000)
    kimgsz = max(pad(kimgsz), 0x3460000)
    dsz = pad(len(open(dtb, 'rb').read()))
    rsz = pad(len(open(rd, 'rb').read()))
    # Destination windows up to DDEST, RDEST and RELO in stage1.c.
    if max(ksz, kimgsz) > 0x4800000 or dsz > 0x100000 or rsz > 0x500000:
        raise ValueError('stage1 destination overlap')
    koff = STUB_AREA
    doff = koff + ksz
    roff = doff + dsz
    total = roff + rsz
    return dict(STUB_AREA=STUB_AREA, KOFF=koff, KSZ=ksz, KIMGSZ=pad(kimgsz), DOFF=doff, DSZ=dsz, ROFF=roff, RSZ=rsz,
                IMG_SIZE=total), k


if sys.argv[1] == '--assemble':
    stub, kimg, dtb, rd, out = sys.argv[2:7]
    s, k = sizes(kimg, dtb, rd)
    st = open(stub, 'rb').read()
    assert len(st) <= STUB_AREA, 'stub too big: %d' % len(st)
    blob = st + b'\0' * (STUB_AREA - len(st))
    for data, size in ((k, s['KSZ']), (open(dtb, 'rb').read(), s['DSZ']), (open(rd, 'rb').read(), s['RSZ'])):
        blob += data + b'\0' * (size - len(data))
    assert len(blob) == s['IMG_SIZE'], (len(blob), s['IMG_SIZE'])
    open(out, 'wb').write(blob)
    print('payload', len(blob), 'bytes;', ' '.join('%s=%#x' % kv for kv in s.items()))
else:
    s, _ = sizes(*sys.argv[1:4])
    print(' '.join('-D%s=%#xUL' % kv for kv in s.items()))
