#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Write small Odin AP archives (ustar, fixed metadata) for SM-T545.

  make-odin-tar.py boot <boot.img> <out.tar>   AP with only boot.img
  make-odin-tar.py wipe <out.tar>              AP that zeroes the first 1 MiB of userdata

The wipe image is an Android sparse file with one raw chunk of 256 zero blocks. The A17 fstab
formats /data on first boot only when its first 4 KiB are zero (see rootdir/etc/fstab.qcom).
"""
import io
import struct
import sys
import tarfile
from pathlib import Path


def wipe_image():
    blocks, size = 256, 4096
    header = struct.pack('<IHHHHIIII', 0xED26FF3A, 1, 0, 28, 12, size, blocks, 1, 0)
    chunk = struct.pack('<HHII', 0xCAC1, 0, blocks, 12 + blocks * size)
    return header + chunk + bytes(blocks * size)


def write(out, name, data):
    info = tarfile.TarInfo(name)
    info.size, info.mode, info.mtime = len(data), 0o644, 0
    with tarfile.open(out, 'x', format=tarfile.USTAR_FORMAT) as tar:
        tar.addfile(info, io.BytesIO(data))


if __name__ == '__main__':
    if len(sys.argv) == 4 and sys.argv[1] == 'boot':
        data = Path(sys.argv[2]).read_bytes()
        if data[:8] != b'ANDROID!':
            sys.exit('Not an Android boot image')
        write(sys.argv[3], 'boot.img', data)
    elif len(sys.argv) == 3 and sys.argv[1] == 'wipe':
        write(sys.argv[2], 'userdata.img.ext4', wipe_image())
    else:
        sys.exit(__doc__)
