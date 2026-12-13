#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
# Reconstructed from release a17-n52r. Preserve newc order and metadata across filesystems.
import stat
import sys
from pathlib import Path

src = Path(__file__).parent
rd = Path(sys.argv[1])
init = (src / 'init').read_bytes().replace(b'# SPDX-License-Identifier: GPL-2.0-only\n', b'', 1)
built = {'init': init, 'bin/reboot2': Path('reboot2').read_bytes()}
archive = bytearray()
for line in (src / 'newc.list').read_text().splitlines():
    if line.startswith('#'):
        continue
    *fields, name = line.split(maxsplit=8)
    ino, mode, uid, gid, links, stamp, major, minor = (int(x, 16) for x in fields)
    data = b''
    if stat.S_ISREG(mode):
        data = built[name] if name in built else (rd / name).read_bytes()
    elif not stat.S_ISDIR(mode) and name != 'TRAILER!!!':
        raise ValueError(f'Unsupported entry {name}')
    path = name.encode() + b'\0'
    values = (ino, mode, uid, gid, links, stamp, len(data), major, minor, 0, 0, len(path), 0)
    archive += b'070701' + b''.join(b'%08X' % v for v in values) + path
    archive += bytes(-len(archive) % 4)
    archive += data
    archive += bytes(-len(archive) % 4)
archive += bytes(-len(archive) % 512)
Path('initramfs.cpio').write_bytes(archive)
