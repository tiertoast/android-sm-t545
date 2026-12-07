#!/usr/bin/env python3
"""Popola vendor/samsung/gtactivexl (file proprietari e prebuilt) per la build LineageOS 24 del port A17.

Fonte dei file: la partizione vendor della release a17-n52r estratta (fsck.erofs --extract), cioè gli stessi
file che girano oggi sul tablet. I 18 moduli .ko vengono invece dalla NOSTRA build del kernel.

Legge device.mk e risolve ogni PRODUCT_COPY_FILES "vendor/samsung/gtactivexl/...:$(TARGET_COPY_OUT_VENDOR)/DEST"
copiando vendor/DEST dalla release. Le cartelle copiate con find-copy-subdir-files (camera, sensori, impronta)
non dicono quali file contengono: si usano gli elenchi sotto (passo 1) e si verificano dopo la prima build
confrontando la vendor prodotta con quella della release (passo 2).

Uso: a17_populate_vendor.py <device.mk> <vendor_release_estratta> <cartella .ko> <uscita vendor/samsung/gtactivexl>
NON committare l'uscita: contiene blob Samsung/Qualcomm.
"""
import os
import re
import shutil
import sys

# passo 1: contenuto delle cartelle find-copy-subdir-files (percorsi relativi a vendor/)
SUBDIRS = {
    'camera/lib64': ['lib64/libcamera.so', 'lib64/libcamera-base.so', 'lib64/libcxx_libcamera.so',
                     'lib64/libcamera/ipa/ipa_soft_simple.so', 'lib64/libcamera/ipa/ipa_soft_simple.so.sign',
                     'lib64/hw/camera.libcamera.so'],
    'camera/etc/libcamera': ['etc/libcamera/'],
    'sensors/lib64': ['lib64/sensors.ssc.so', 'lib64/sensors.grip.so', 'lib64/libsnsapi.so',
                      'lib64/libsns_device_mode_stub.so', 'lib64/libsns_fastRPC_util.so',
                      'lib64/libsns_low_lat_stream_stub.so', 'lib64/libsnsdiaglog.so', 'lib64/libsensorslog.so',
                      'lib64/libhexagonrpc.so',
                      # dipendenze di sensors.ssc.so (mancavano nella prima build, trovate col confronto del passo 2)
                      'lib64/libssc.so', 'lib64/libssc_default_listener.so', 'lib64/libqmi_cci.so',
                      'lib64/libqmi_common_so.so', 'lib64/libqmi_encdec.so', 'lib64/libdiag.so', 'lib64/libsdsprpc.so',
                      'lib64/vendor.qti.hardware.dsp@1.0.so'],
    'sensors/etc/sensors': ['etc/sensors/'],
    'fp/lib64': ['lib64/libQSEEComAPI.so', 'lib64/libgf_in_system_lib.so', 'lib64/hw/fingerprint.goodix.so',
                 # gatekeeper Samsung (senza: android.hardware.gatekeeper-service.t545 va in crash e il boot non finisce)
                 'lib64/hw/gatekeeper.mdfpp.so', 'lib64/libcrv300.so',
                 # dipendenze di fingerprint.goodix.so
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
            missing.append('modulo nostro ' + src)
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
    print('copie singole: %d, cartelle: %d' % (len(pairs), len(dirs)))
    for m in missing:
        print('MANCANTE:', m)
    return 1 if missing else 0


if __name__ == '__main__':
    sys.exit(main(*sys.argv[1:5]))
