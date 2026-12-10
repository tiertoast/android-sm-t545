#!/usr/bin/env python3
"""Sostituisce SOLO il kernel dentro il boot.img stage-1 della release A17 (klarnet2009).

Il boot.img della release contiene: header Android v1 | gzip(payload) + dtb0 stock.
payload = stub stage-1 (128 KiB) | Image (regione KSZ) | DTB scheda | initramfs.
Gli offset sono compilati dentro lo stub, quindi il nuovo Image deve stare nella stessa
regione (viene riempito di zeri fino a KSZ) e avere image_size <= quello della release.

Uso: a17_kernel_swap.py <boot_release.img> <Image_nuovo> <boot_out.img> [payload_alternativo.bin] [--dtb scheda.dtb]
(--dtb sostituisce il DTB scheda del payload, es. quello della release modificato con fdtput: deve stare nello
spazio tra il DTB originale e l'initramfs)
(il payload alternativo, es. con initramfs modificato, sostituisce quello della release prima dello scambio del kernel)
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
        assert len(alt) == len(payload) and alt[:STUB] == payload[:STUB], 'payload alternativo incompatibile'
        payload = alt

    # fine della regione kernel = primo DTB allineato a pagina dopo lo stub
    p = STUB
    while True:
        p = payload.find(b'\xd0\x0d\xfe\xed', p + 1)
        assert p > 0
        if p % PAGE == 0:
            break
    old = payload[STUB:p]
    new = open(kimg, 'rb').read()
    assert new[56:60] == b'ARM\x64', 'non è un Image arm64'
    old_isz, = struct.unpack_from('<Q', old, 16)
    new_isz, = struct.unpack_from('<Q', new, 16)
    assert len(new) <= len(old), 'kernel troppo grande: %d > %d' % (len(new), len(old))
    assert new_isz <= old_isz, 'image_size troppo grande: %d > %d' % (new_isz, old_isz)
    assert new[8:16] == old[8:16], 'text_offset diverso'

    tail = payload[p:]
    if dtb:
        nd = open(dtb, 'rb').read()
        assert nd[:4] == b'\xd0\x0d\xfe\xed', 'non è un DTB'
        osz, = struct.unpack_from('>I', tail, 4)
        q = osz
        while tail[q] == 0:
            q += 1
        assert len(nd) <= q, 'DTB troppo grande: %d > %d' % (len(nd), q)
        tail = nd + b'\0' * (q - len(nd)) + tail[q:]
        print('dtb: %d -> %d byte (spazio %d)' % (osz, len(nd), q))
    payload2 = payload[:STUB] + new + b'\0' * (len(old) - len(new)) + tail
    assert len(payload2) == len(payload)
    kernel = gzip.compress(payload2, compresslevel=9, mtime=0) + dtb0

    hdr = bytearray(b[:PAGE])
    struct.pack_into('<I', hdr, 8, len(kernel))
    # id = SHA1(kernel, size, ramdisk, size, second, size, recovery_dtbo, size) come mkbootimg v1
    h = hashlib.sha1()
    for data in (kernel, b'', b'', b''):
        h.update(data)
        h.update(struct.pack('<I', len(data)))
    hdr[576:576 + 32] = h.digest().ljust(32, b'\0')

    img = bytes(hdr) + kernel
    img += b'\0' * (-len(img) % PAGE)
    assert len(img) <= 64 * 1024 * 1024, 'boot.img oltre 64 MiB'
    img += b'\0' * (64 * 1024 * 1024 - len(img))
    open(out, 'wb').write(img)
    print('ok: kernel %d -> %d byte (regione %d), image_size %d -> %d, gzip %d byte' %
          (len(old), len(new), len(old), old_isz, new_isz, len(kernel)))


if __name__ == '__main__':
    args = sys.argv[1:]
    dtb = None
    if '--dtb' in args:
        i = args.index('--dtb'); dtb = args[i + 1]; del args[i:i + 2]
    main(*args[:4], dtb=dtb)
