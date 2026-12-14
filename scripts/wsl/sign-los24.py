#!/usr/bin/env python3
"""Sign gtactivexl target-files with the matching LineageOS host tools."""
import argparse
import gzip
import hashlib
from pathlib import Path
import shlex
import shutil
import subprocess
import tempfile
import zipfile


# Extra APK names inside mainline modules from the LineageOS signing guide.
INNER = """com.android.appsearch.apk AdServicesApk FederatedCompute HalfSheetUX
HealthConnectBackupRestore HealthConnectController OsuLogin SafetyCenterResources
ServiceConnectivityResources ServiceUwbResources ServiceWifiResources
TelecomServiceResources TelecomUi WebAppService WifiDialog""".split()
APEX = set(Path(__file__).with_name('apex-keys-los24.txt').read_text().split())
ROLES = set('platform shared media networkstack sdk_sandbox bluetooth nfc releasekey cyngn-app verity testcert cts_uicc_2021'.split())


def records(archive, file):
    result = {}
    for line in archive.read('META/' + file).decode().splitlines():
        if not line.strip():
            continue
        row = dict(field.split('=', 1) for field in shlex.split(line))
        name = row['name']
        # The same package can occur in more than one partition.
        row.pop('partition', None)
        if name in result and row != result[name]:
            raise ValueError(f'Conflicting {file} entries for {name}')
        result[name] = row
    return result


def mappings(archive, keys, misc):
    default = Path(misc['default_system_dev_certificate'])
    if default.name not in ('testkey', 'devkey') or misc.get('avb_enable') == 'true':
        raise ValueError('Expected test-key intermediates and BOARD_AVB_ENABLE=false')
    args = ['-o', '-d', str(keys)]
    remap = {str(default.parent / 'nfc'): keys / 'nfc'}
    expected = {}
    apks = records(archive, 'apkcerts.txt')
    apexes = records(archive, 'apexkeys.txt')
    if not apks or not apexes:
        raise ValueError('Missing APK or APEX signing inventory')
    # apkcerts.txt and apexkeys.txt list every known module, including CTS test APKs that are never
    # installed. Map only packages present in this target-files zip (APKs inside APEXes: INNER).
    installed = {Path(n).name.removesuffix('.gz') for n in archive.namelist()
                 if n.endswith(('.apk', '.apk.gz', '.apex', '.capex'))}
    presigned = set()
    for name, row in apks.items():
        if name not in installed and name.removesuffix('.apk') not in INNER:
            continue
        cert = row['certificate']
        if cert == 'PRESIGNED':
            presigned.add(name)
            continue
        role = Path(cert).name.removesuffix('.x509.pem')
        if role in ('devkey', 'testkey', 'EXTERNAL'):
            role = 'releasekey'
        if name.removesuffix('.apk') in INNER:
            role = 'releasekey'
        if role not in ROLES and role not in APEX:
            raise ValueError(f'Unmapped APK certificate for {name}: {cert}')
        expected[name] = keys / role
        if cert == 'EXTERNAL' or name.removesuffix('.apk') in INNER:
            args += ['--extra_apks', f'{name}={keys}/{role}']
        else:
            remap[cert.removesuffix('.x509.pem')] = keys / role
    for old, new in sorted(remap.items()):
        args += ['-k', f'{old}={new}']
    for module in INNER:
        name = module + '.apk'
        if name not in apks:
            expected[name] = keys / 'releasekey'
            args += ['--extra_apks', f'{name}={keys}/releasekey']
    for name, row in apexes.items():
        if name not in installed and name.removesuffix('.apex') + '.capex' not in installed:
            continue
        if row['container_certificate'] == 'PRESIGNED':
            presigned.update((name, name.removesuffix('.apex') + '.capex'))
            continue
        module = name.removesuffix('.apex')
        if module not in APEX or not name.endswith('.apex'):
            raise ValueError(f'No private APEX key for {name}. Add {name.removesuffix(".apex")} to '
                             'scripts/wsl/apex-keys-los24.txt, then run make-keys-los24.sh --add-missing.')
        expected[name] = expected[module + '.capex'] = keys / module
        args += ['--extra_apks', f'{name}={keys}/{module}',
                 '--extra_apex_payload_key', f'{name}={keys}/{module}.pem']
    return args, presigned, expected


def digest(archive, name):
    with archive.open(name) as stream:
        h = hashlib.sha256()
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            h.update(block)
        return h.digest()


def verify_signer(archive, path, key, work):
    name = Path(path).name.removesuffix('.gz')
    package = work / name
    with archive.open(path) as src, package.open('wb') as dst:
        shutil.copyfileobj(gzip.GzipFile(fileobj=src) if path.endswith('.gz') else src, dst)
    report = subprocess.check_output(['apksigner', 'verify', '--min-sdk-version', '36',
                                      '--print-certs', package], text=True)
    der = subprocess.check_output(['openssl', 'x509', '-in', f'{key}.x509.pem', '-outform', 'DER'])
    if hashlib.sha256(der).hexdigest() not in report.lower():
        raise ValueError(f'Wrong signer for {path}')
    if name.endswith(('.apex', '.capex')):
        pub = work / 'payload.avbpubkey'
        subprocess.run(['avbtool', 'extract_public_key', '--key', f'{key}.pem',
                        '--output', pub], check=True)
        with zipfile.ZipFile(package) as apex:
            if apex.read('apex_pubkey') != pub.read_bytes():
                raise ValueError(f'Wrong payload key for {path}')
    package.unlink()


def verify_and_extract(original, signed, presigned, expected, output, work):
    unchanged = resigned = 0
    for path in original.namelist():
        if not path.endswith(('.apk', '.apk.gz', '.apex', '.capex')):
            continue
        name = Path(path).name.removesuffix('.gz')
        same = digest(original, path) == digest(signed, path)
        if same != (name in presigned):
            raise ValueError(f'Unexpected signing change or skipped package: {path}')
        if not same:
            verify_signer(signed, path, expected[name], work)
        unchanged += same
        resigned += not same
    if not resigned:
        raise ValueError('No signed packages found')
    print(f'{resigned} packages changed, {unchanged} presigned packages unchanged')
    for partition in ('system', 'vendor'):
        name = partition + '.img'
        with signed.open('IMAGES/' + name) as src, (output / name).open('xb') as dest:
            shutil.copyfileobj(src, dest, 1024 * 1024)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('target_files', type=Path)
    parser.add_argument('keys', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    source = args.target_files.resolve()
    with tempfile.TemporaryDirectory(dir=args.output.resolve()) as tmp:
        work = Path(tmp)
        with zipfile.ZipFile(source) as original:
            info = original.read('META/misc_info.txt').decode()
            misc = dict(line.split('=', 1) for line in info.splitlines() if '=' in line)
            options, presigned, expected = mappings(original, args.keys, misc)
            # APEX signing needs avbtool even on boards without partition AVB.
            if not misc.get('avb_avbtool'):
                (work / 'META').mkdir()
                (work / 'META/misc_info.txt').write_text(info + '\navb_avbtool=avbtool\n')
                source = shutil.copyfile(source, work / 'input.zip')
                subprocess.run(['zip', '-q', source, 'META/misc_info.txt'], cwd=work, check=True)
            signed = work / 'signed.zip'
            subprocess.run(['sign_target_files_apks', '-p', Path('out/host/linux-x86').resolve(),
                            *options, source, signed], check=True)
            with zipfile.ZipFile(signed) as result:
                verify_and_extract(original, result, presigned, expected, args.output, work)


if __name__ == '__main__':
    main()
