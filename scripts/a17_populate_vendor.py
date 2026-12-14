#!/usr/bin/env python3
"""Stage private A17 vendor files in a new directory. Never commit the output."""
import argparse
import hashlib
from pathlib import Path
import re
import struct
import tempfile


def parse(devmk):
    text = devmk.read_text().replace('\\\n', ' ')
    var = dict(re.findall(r'^(\w+)\s*:=\s*(\S+)\s*$', text, re.M))
    var['TARGET_COPY_OUT_VENDOR'] = 'vendor'

    def expand(s):
        return re.sub(r'\$\((\w+)\)', lambda m: var.get(m.group(1), m.group(0)), s)

    pairs, dirs = [], []
    for tok in re.findall(r'\S+:\$\(TARGET_COPY_OUT_VENDOR\)/\S+', text):
        src, dst = expand(tok).split(':', 1)
        if src.startswith('vendor/samsung/gtactivexl/'):
            pairs.append((src[len('vendor/samsung/gtactivexl/'):], dst[len('vendor/'):]))
    for m in re.finditer(r'find-copy-subdir-files,\*,([^,]+),\$\(TARGET_COPY_OUT_VENDOR\)/([^)\s]+)\)', text):
        src = expand(m.group(1))
        if src.startswith('vendor/samsung/gtactivexl/'):
            dirs.append((src[len('vendor/samsung/gtactivexl/'):], m.group(2)))
    return pairs, dirs


def shading(data, rear):
    # Four row-major 17 x 13 float planes. Resample at the crop's grid
    # coordinates, then quantize to Q10, preserving the channel order.
    if rear:
        offset, x0, y0, dx, dy = 308508, 36/136, 36/136, 2104/2176, 1560/1632
    else:
        offset, x0, y0, dx, dy = 287196, 8/52, 6/52, 51/52, 51/52
    grid = struct.unpack_from('<884f', data, offset)
    values = []
    for channel in range(4):
        for row in range(13):
            y = y0 + row * dy
            fy = y - int(y)
            for col in range(17):
                x = x0 + col * dx
                fx = x - int(x)
                i = (channel * 13 + int(y)) * 17 + int(x)
                top = grid[i] * (1-fx) + grid[i+1] * fx
                bottom = grid[i+17] * (1-fx) + grid[i+18] * fx
                values.append(str(round(1024 * (top * (1-fy) + bottom * fy))))
    return (' '.join(values) + '\n').encode()


def nfc(path, data):
    if path.name == 'libnfc-nci.conf':
        header = b'# SM-T545 (A17 native): stock Samsung libnfc-nci.conf, "+TGY" region lines dropped.\n'
    else:
        header = (b'# SM-T545 (A17 native): stock Samsung libnfc-nxp.conf + libnfc-nxp_RF.conf '
                  b'(the open-source pn8x HAL reads only this file),\n'
                  b'# "+TGY" region lines dropped. No FW library is shipped, so NXP_FLASH_CONFIG '
                  b'never leads to a firmware download.\n')
        data += b'\n############################### libnfc-nxp_RF.conf ###############################\n'
        data += (path.parent / 'nfc/libnfc-nxp_RF.conf').read_bytes()
    return header + b''.join(line for line in data.splitlines(True) if not line.startswith(b'+TGY'))


def convert(kind, path):
    data = path.read_bytes()
    if kind == 'goodix':
        if data[2300:2302] != b'\x00\x03':
            raise ValueError('Unexpected fingerprint HAL header')
        return data[:2300] + b'\x01\x02' + data[2302:]
    if kind in ('gatekeeper', 'vndk'):
        return data.replace(b'libcrypto.so\0', b'libcrv300.so\0')
    if kind == 'qsee':
        return data.replace(b'/dev/ion\0', b'/dev/qio\0')
    if kind == 'axes':
        data = data.replace(b'"data": "-y"', b'"data": "+y"')
        if 'ak991x' in path.name:
            return data.replace(b'"data": "+x"', b'"data": "-x"')
        return data.replace(b'\r\n', b'\n').replace(b'"data": "-x"', b'"data": "+x"')
    if kind == 'nfc':
        return nfc(path, data)
    if kind == 'shading':
        return shading(data, path.name == 's5k3l6tuned.bin')
    if kind not in ('stock', 'build', 'kernel', 'linux-fw', 'yaml'):
        raise ValueError(kind)
    if not data:
        raise ValueError(f'Empty input {path}')
    return data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ('device_mk', 'stock_vendor', 'modules', 'built', 'output'):
        parser.add_argument(name, type=Path)
    args = parser.parse_args()
    pairs, dirs = parse(args.device_mk)
    rows = [line.split('\t') for line in Path(__file__).with_name('a17_vendor.tsv').read_text().splitlines()]
    names = {row[0] for row in rows}
    roots = {src for src, _ in dirs}
    folders = {root for root in roots if any(n.startswith(root + '/') for n in names)}
    singles = {n for n in names if not any(n.startswith(root + '/') for root in roots)}
    if len(names) != len(rows) or roots != folders or singles != {src for src, _ in pairs}:
        parser.error('device.mk and a17_vendor.tsv disagree')
    out = args.output
    if out.exists() or out.is_symlink():
        parser.error(f'Use a new output directory, found {out}')
    out.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=out.parent) as tmp:
        for name, kind, src, digest in rows:
            root = args.stock_vendor
            if kind in ('build', 'linux-fw', 'vndk', 'yaml'):
                root = args.built
            elif kind == 'kernel':
                root = args.modules
            data = convert(kind, root / src)
            if digest != '-' and hashlib.sha256(data).hexdigest() != digest:
                parser.error(f'Unexpected SHA-256 for {name} from {root / src}')
            dest = Path(tmp) / name
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(data)
            dest.chmod(0o755 if 'bin' in dest.relative_to(tmp).parts else 0o644)
        Path(tmp).rename(out)
    print(f'Staged {len(rows)} files in {out}')


if __name__ == '__main__':
    main()
