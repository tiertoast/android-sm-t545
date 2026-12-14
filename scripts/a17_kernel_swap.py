#!/usr/bin/env python3
"""Historical fixed-layout kernel swap experiment. Build new images with scripts/orb/build-boot-a17.sh.

The input boot.img contains: Android v1 header | gzip(payload) + stock dtb0.
payload = stage-1 stub (128 KiB) | Image (KSZ region) | board DTB | initramfs.
The offsets are compiled into the stub, so the new Image must fit in the same
region (it is zero-padded up to KSZ) and have image_size <= the original kernel's.

Usage: a17_kernel_swap.py <input_boot.img> <new_Image> <out_boot.img> [alternative_payload.bin] [--dtb board.dtb]
(--dtb replaces the payload's board DTB; it must fit in the space between the original DTB and the initramfs.
 WARNING: the stub patches the DTB at fixed offsets, so a modified DTB doesn't boot, see docs/a17-status.md)
(the alternative payload, e.g. with a modified initramfs, replaces the original payload before the kernel swap)
"""
import gzip
import hashlib
import struct
import sys
import zlib

STUB = 0x20000
PAGE = 4096


def main(src, kimg, out, alt_payload=None, dtb=None):
    b = open(src, 'rb').read()
    assert b[:8] == b'ANDROID!'
    ksz_hdr, = struct.unpack_from('<I', b, 8)
    rd_sz, = struct.unpack_from('<I', b, 16)
    sec_sz, = struct.unpack_from('<I', b, 24)
    page, = struct.unpack_from('<I', b, 36)
    hver, = struct.unpack_from('<I', b, 40)
    assert page == PAGE and rd_sz == 0 and sec_sz == 0 and hver == 1, (page, rd_sz, sec_sz, hver)
    dtbo_sz, = struct.unpack_from('<I', b, 1632)
    assert dtbo_sz == 0, dtbo_sz

    d = zlib.decompressobj(16 + zlib.MAX_WBITS)
    payload = d.decompress(b[PAGE:PAGE + ksz_hdr])
    dtb0 = d.unused_data
    assert dtb0[:4] == b'\xd0\x0d\xfe\xed'
    if alt_payload:
        alt = open(alt_payload, 'rb').read()
        assert len(alt) == len(payload) and alt[:STUB] == payload[:STUB], 'incompatible alternative payload'
        payload = alt

    # end of the kernel region = first page-aligned DTB after the stub
    p = STUB
    while True:
        p = payload.find(b'\xd0\x0d\xfe\xed', p + 1)
        assert p > 0
        if p % PAGE == 0:
            break
    old = payload[STUB:p]
    new = open(kimg, 'rb').read()
    assert new[56:60] == b'ARM\x64', 'not an arm64 Image'
    old_isz, = struct.unpack_from('<Q', old, 16)
    new_isz, = struct.unpack_from('<Q', new, 16)
    assert len(new) <= len(old), 'kernel too big: %d > %d' % (len(new), len(old))
    assert new_isz <= old_isz, 'image_size too big: %d > %d' % (new_isz, old_isz)
    assert new[8:16] == old[8:16], 'different text_offset'

    tail = payload[p:]
    if dtb:
        nd = open(dtb, 'rb').read()
        assert nd[:4] == b'\xd0\x0d\xfe\xed', 'not a DTB'
        osz, = struct.unpack_from('>I', tail, 4)
        q = osz
        while tail[q] == 0:
            q += 1
        assert len(nd) <= q, 'DTB too big: %d > %d' % (len(nd), q)
        tail = nd + b'\0' * (q - len(nd)) + tail[q:]
        print('dtb: %d -> %d bytes (room %d)' % (osz, len(nd), q))
    payload2 = payload[:STUB] + new + b'\0' * (len(old) - len(new)) + tail
    assert len(payload2) == len(payload)
    kernel = gzip.compress(payload2, compresslevel=9, mtime=0) + dtb0

    hdr = bytearray(b[:PAGE])
    struct.pack_into('<I', hdr, 8, len(kernel))
    # id = SHA1(kernel, size, ramdisk, size, second, size, recovery_dtbo, size) like mkbootimg v1
    h = hashlib.sha1()
    for data in (kernel, b'', b'', b''):
        h.update(data)
        h.update(struct.pack('<I', len(data)))
    hdr[576:576 + 32] = h.digest().ljust(32, b'\0')

    img = bytes(hdr) + kernel
    img += b'\0' * (-len(img) % PAGE)
    assert len(img) <= 64 * 1024 * 1024, 'boot.img over 64 MiB'
    img += b'\0' * (64 * 1024 * 1024 - len(img))
    open(out, 'wb').write(img)
    print('ok: kernel %d -> %d bytes (region %d), image_size %d -> %d, gzip %d bytes' %
          (len(old), len(new), len(old), old_isz, new_isz, len(kernel)))


if __name__ == '__main__':
    args = sys.argv[1:]
    dtb = None
    if '--dtb' in args:
        i = args.index('--dtb'); dtb = args[i + 1]; del args[i:i + 2]
    main(*args[:4], dtb=dtb)
