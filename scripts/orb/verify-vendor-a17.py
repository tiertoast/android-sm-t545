#!/usr/bin/env python3
"""Check staged vendor files, optionally comparing with a previous populated tree."""
import argparse
from pathlib import Path
import subprocess


def output(*args):
    return subprocess.check_output(args, stderr=subprocess.STDOUT).splitlines()


def inspect(path, name):
    loads = [line.split() for line in output('readelf', '-lW', path) if line.strip().startswith(b'LOAD ')]
    if not loads:
        raise ValueError(f'No LOAD segments in {path}')
    for row in loads:
        offset, address, alignment = (int(row[i], 16) for i in (1, 2, -1))
        if (offset - address) % max(4096, alignment):
            raise ValueError(f'Misaligned LOAD in {path}')
    header = path.read_bytes()[:20]
    if header[4] != (1 if '/lib32/' in name else 2) or header[18:20] != (
            b'\x28\x00' if '/lib32/' in name else b'\xb7\x00'):
        raise ValueError(f'Unexpected ELF architecture in {path}')
    dyn = sorted(line.split()[1:] for line in output('readelf', '-dW', path)
                 if b'(SONAME)' in line or b'(NEEDED)' in line)
    exports = sorted(line.split()[-1] for line in output('nm', '-D', '--defined-only', path)
                     if len(line.split()) >= 3 and b'no symbols' not in line)
    markers = {
        'libgallium_dri.so': ['26.2.5-lto', 'freedreno'],
        'libEGL_mesa.so': ['EGL_ANDROID_blob_cache'],
        'libGLESv1_CM_mesa.so': ['glAlphaFunc'],
        'libGLESv2_mesa.so': ['glCreateShader'],
        'libcamera.so': ['v0.7.2', 'LIBCAMERA_T545_ISP', 'LIBCAMERA_T545_HWGAMMA',
                         'LIBCAMERA_T545_LSC', 'LIBCAMERA_T545_LSC_DIR'],
        'libcamera-base.so': ['LIBCAMERA_LOG_LEVELS'],
        'libcxx_libcamera.so': ['__cxa_guard_acquire'],
        'camera.libcamera.so': ['/vendor/etc/libcamera/camera_hal.yaml', 'libjpeg-turbo version 3.2.0'],
        'ipa_soft_simple.so': ['simple'],
        't545-rmtfs': ['/dev/qcom_rmtfs_mem%d', '/sys/class/remoteproc/'],
        't545-tqftpserv': ['/vendor/firmware/'],
        't545-hexagonrpcd': ['FastRPC', '/vendor/etc/acdbdata/'],
        'libhexagonrpc.so': ['HEXAGONRPC_FD', 'hexagonrpc_open'],
    }
    expected = ['26.2.5-lto', 'Turnip Adreno'] if path.name.startswith('vulkan.') else markers[path.name]
    data = path.read_bytes()
    for marker in expected:
        if marker.encode() not in data:
            raise ValueError(f'Missing {marker} in {path}')
    paths = []
    if name.startswith(('bin/', 'sensors/')):
        paths = sorted(set(line for line in output('strings', path)
                           if line.startswith((b'/dev/', b'/vendor/', b'/sys/', b'/firmware/', b'/data/', b'/lib/'))))
    features = {line for line in output('strings', path)
                if line.startswith((b'LIBCAMERA_', b'/vendor/', b'VK_', b'GL_', b'EGL_', b'MESA_', b'TU_'))}
    return dyn, exports, paths, features


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('tree', type=Path)
    parser.add_argument('reference', nargs='?', type=Path)
    args = parser.parse_args()
    manifest = Path(__file__).resolve().parents[1] / 'a17_vendor.tsv'
    rows = [line.split('\t') for line in manifest.read_text().splitlines()]
    names = {row[0] for row in rows}
    for root in filter(None, [args.tree, args.reference]):
        actual = {str(f.relative_to(root)) for f in root.rglob('*') if f.is_file()}
        if actual != names:
            raise ValueError(f'Inventory mismatch in {root}: {actual ^ names}')
    checked = identical = 0
    for name, kind, _, _ in rows:
        path = args.tree / name
        elf = kind == 'build' and not name.endswith('.sign')
        if elf:
            result = inspect(path, name)
            checked += 1
        if args.reference:
            ref = args.reference / name
            if elf and inspect(ref, name) != result:
                raise ValueError(f'Dependencies, exports, service paths or feature strings changed for {name}')
            if path.read_bytes() == ref.read_bytes():
                identical += 1
            elif kind not in ('build', 'kernel'):
                raise ValueError(f'Unexpected difference in {name}')
    print(f'{len(names)} files, {checked} ELFs checked')
    if args.reference:
        print(f'{identical} byte-identical to reference')


if __name__ == '__main__':
    main()
