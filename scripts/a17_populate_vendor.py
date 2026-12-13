#!/usr/bin/env python3
"""Populates vendor/samsung/gtactivexl (proprietary files and prebuilts) for the LineageOS 24 build of the A17 port.

Source of the files: the extracted vendor partition of the a17-n52r release (fsck.erofs --extract), i.e. the same
files that run on the tablet. The 18 .ko modules come instead from the self-built kernel.

Reads device.mk and resolves every PRODUCT_COPY_FILES "vendor/samsung/gtactivexl/...:$(TARGET_COPY_OUT_VENDOR)/DEST"
by copying vendor/DEST from the release. The folders copied with find-copy-subdir-files (camera, sensors, fingerprint)
don't say which files they contain: the lists below are used (step 1) and checked after the first build
by comparing the produced vendor with the release's (step 2).

Usage: a17_populate_vendor.py <device.mk> <extracted_release_vendor> <.ko folder> <output vendor/samsung/gtactivexl>
NEVER commit the output: it contains Samsung/Qualcomm blobs.
"""
import os
import re
import shutil
import sys

# step 1: contents of the find-copy-subdir-files folders (paths relative to vendor/)
SUBDIRS = {
    'camera/lib64': ['lib64/libcamera.so', 'lib64/libcamera-base.so', 'lib64/libcxx_libcamera.so',
                     'lib64/libcamera/ipa/ipa_soft_simple.so', 'lib64/libcamera/ipa/ipa_soft_simple.so.sign',
                     'lib64/hw/camera.libcamera.so'],
    'camera/etc/libcamera': ['etc/libcamera/'],
    'sensors/lib64': ['lib64/sensors.ssc.so', 'lib64/sensors.grip.so', 'lib64/libsnsapi.so',
                      'lib64/libsns_device_mode_stub.so', 'lib64/libsns_fastRPC_util.so',
                      'lib64/libsns_low_lat_stream_stub.so', 'lib64/libsnsdiaglog.so', 'lib64/libsensorslog.so',
                      'lib64/libhexagonrpc.so',
                      # dependencies of sensors.ssc.so (missing in the first build, found with the step 2 comparison)
                      'lib64/libssc.so', 'lib64/libssc_default_listener.so', 'lib64/libqmi_cci.so',
                      'lib64/libqmi_common_so.so', 'lib64/libqmi_encdec.so', 'lib64/libdiag.so', 'lib64/libsdsprpc.so',
                      'lib64/vendor.qti.hardware.dsp@1.0.so'],
    'sensors/etc/sensors': ['etc/sensors/'],
    'fp/lib64': ['lib64/libQSEEComAPI.so', 'lib64/libgf_in_system_lib.so', 'lib64/hw/fingerprint.goodix.so',
                 # Samsung gatekeeper (without it: android.hardware.gatekeeper-service.t545 crashes and boot never completes)
                 'lib64/hw/gatekeeper.mdfpp.so', 'lib64/libcrv300.so',
                 # dependencies of fingerprint.goodix.so
                 'lib64/libbauthserver.so', 'lib64/libbauthtzcommon.so', 'lib64/libsynaFpSensorTestNwd.so',
                 'lib64/libegis_fp_normal_sensor_test.so', 'lib64/libqfp_sensortest.so'],
}


def parse(devmk):
    text = open(devmk).read().replace('\\\n', ' ')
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


def main(devmk, rel, kodir, out):
    pairs, dirs = parse(devmk)
    missing = []
    os.makedirs(out, exist_ok=True)
    for src, dst in pairs:
        o = os.path.join(out, src)
        os.makedirs(os.path.dirname(o), exist_ok=True)
        if src.endswith('.ko'):
            k = os.path.join(kodir, os.path.basename(src))
            if os.path.exists(k):
                shutil.copy2(k, o)
                continue
            missing.append('kernel module ' + src)
            continue
        f = os.path.join(rel, dst)
        if os.path.exists(f):
            shutil.copy2(f, o)
        else:
            missing.append('%s (release: vendor/%s)' % (src, dst))
    for src, dstdir in dirs:
        base = os.path.join(out, src)
        os.makedirs(base, exist_ok=True)
        for item in SUBDIRS.get(src, []):
            f = os.path.join(rel, item)
            rel_in = os.path.relpath(item, dstdir) if not item.endswith('/') else ''
            if item.endswith('/'):
                if os.path.isdir(f):
                    shutil.copytree(f, base, dirs_exist_ok=True)
                else:
                    missing.append(item)
            elif os.path.exists(f):
                os.makedirs(os.path.dirname(os.path.join(base, rel_in)), exist_ok=True)
                shutil.copy2(f, os.path.join(base, rel_in))
            else:
                missing.append(item)
    print('single copies: %d, folders: %d' % (len(pairs), len(dirs)))
    for m in missing:
        print('MISSING:', m)
    return 1 if missing else 0


if __name__ == '__main__':
    sys.exit(main(*sys.argv[1:5]))
