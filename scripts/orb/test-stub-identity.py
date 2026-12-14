#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Run in t545-build. Both images and the fake override live only in a temporary tree."""
from pathlib import Path
import re
import shutil
import subprocess as sp
import sys
import tempfile

repo = Path(__file__).resolve().parents[2]
scripts = repo / 'scripts'
nodes = {
    'bt': ('/soc@0/geniqup@8c0000/serial@898000/bluetooth', 'local-bd-address'),
    'wifi': ('/soc@0/wifi@18800000', 'local-mac-address'),
}


def check_tree(folder, private):
    board = (folder / 'board.dtb').read_bytes()
    defs = dict(re.findall(r'^#define (\w+) (\w+)', (folder / 'groups.h').read_text(), re.M))
    serial = int(defs['SERIAL_OFF'], 0)
    bt = int(defs['BDADDR_OFF'], 0)
    wifi = int(defs['WMAC_OFF'], 0)
    assert int(defs['DERIVE_RADIO']) == (not private)
    assert board[serial:serial+24] == b'1234567'.ljust(24)
    for name, node in nodes.items():
        raw = sp.check_output(['fdtget', '-t', 'bx', 'board.dtb', *node], cwd=folder)
        value = bytes(int(x, 16) for x in raw.split())
        expected = private[name] if private else bytes(6)
        assert value == (expected[::-1] if name == 'bt' else expected)
    sp.run(['clang-18', '-O2', '-I.', '-I', repo / 'boot/stage1',
            scripts / 'orb/test-stub-identity.c', '-o', 'host'], cwd=folder, check=True)
    for token in ('Ab_1', '1234567', 'T-545_ABC', 'Serial00001', 'a' * 24,
                  None, '', 'abc', 'a' * 25, 'TEST!bad'):
        args = 'quiet'
        if token is not None:
            args += ' androidboot.serialno=' + token + ' next=1'
        dts = '/dts-v1/; / { chosen { bootargs = "' + args + '"; }; };'
        fdt = sp.check_output(['dtc', '-O', 'dtb'], input=dts.encode())
        run = sp.run(['./host'], cwd=folder, input=fdt, capture_output=True, check=True)
        expected = bytearray(board)
        trace = b''
        if token is not None and re.fullmatch('[A-Za-z0-9_-]{4,24}', token):
            expected[serial:serial+24] = token.encode().ljust(24)
            trace += b'stub: serialno patched from ABL\n'
            if not private:
                lines = sp.check_output([sys.executable, scripts / 't545-addresses.py', token], text=True)
                values = dict(line.split('=') for line in lines.splitlines())
                expected[bt:bt+6] = bytes.fromhex(values['bt'].replace(':', ''))[::-1]
                expected[wifi:wifi+6] = bytes.fromhex(values['wifi'].replace(':', ''))
                assert expected[wifi] & 3 == 2
                trace += b'stub: bt/wifi address derived\n'
        assert run.stdout == expected and run.stderr == trace, 'unexpected board bytes or trace'


def check_failures(folder, override):
    command = [sys.executable, repo / 'boot/stage1/groups.py', 'board.dtb', '--own', override]
    board = folder / 'board.dtb'
    original = board.read_bytes()
    for node in nodes.values():
        for change in (['-d'], ['-t', 'bx']):
            tail = [] if change == ['-d'] else ['0'] * 5
            sp.run(['fdtput', *change, board, *node, *tail], check=True)
            result = sp.run(command, cwd=folder, capture_output=True)
            assert result.returncode and b'missing or not six bytes' in result.stderr
            board.write_bytes(original)
    valid = bytes(range(2, 8)).hex(':')
    for text in ('', 'bt=' + valid, 'wifi=' + valid, 'bt=PRIVATE',
                 f'bt={valid}\nbt={valid}', f'bt={valid}\nwifi={bytes(6).hex(":")}',
                 f'bt={valid}\nwifi={bytes(range(1, 7)).hex(":")}'):
        override.write_text(text)
        result = sp.run(command, cwd=folder, capture_output=True)
        assert result.returncode and b'Invalid addresses.txt' in result.stderr
        assert b'PRIVATE' not in result.stderr and valid.encode() not in result.stderr
        assert board.read_bytes() == original
    override.unlink()
    print('Malformed properties and invalid overrides rejected')


def test(work):
    shutil.copytree(repo / 'boot', work / 'boot')
    (work / 'scripts/orb').mkdir(parents=True)
    build = 'scripts/orb/build-boot-a17.sh'
    shutil.copy(repo / build, work / build)
    (work / 'kernel/out').mkdir(parents=True)
    (work / 'kernel/out/a17').symlink_to(repo / 'kernel/out/a17')
    override = work / 'firmware/per-pc/addresses.txt'
    override.parent.mkdir(parents=True)
    (work / 'firmware/extracted').symlink_to(repo / 'firmware/extracted')
    source = b'const char marker[]="first_stage_init.cpp"; void _start(void) { __builtin_trap(); }'
    sp.run(['clang-18', '-static', '-nostdlib', '-x', 'c', '-', '-o', 'standin'],
           input=source, cwd=work, check=True)
    folder = work / 'kernel/out/boot-a17/own'
    fake = {'bt': bytes(range(1, 7)), 'wifi': bytes(range(2, 8))}
    for private in (None, fake):
        if private:
            override.write_text(''.join(f'{k}={v.hex(":")}\n' for k, v in fake.items()))
        result = sp.run(['bash', build, 'standin'], cwd=work, capture_output=True)
        log = result.stdout + result.stderr
        assert all(v.hex(':').encode() not in log for v in fake.values())
        if result.returncode:
            sys.exit(log.decode())
        assert (b'DO NOT SHARE' in log) == bool(private)
        check_tree(folder, private)
        if not private:
            check_failures(folder, override)
        print(('Personal' if private else 'Default') + ' image and 10 synthetic FDT cases passed')
    override.unlink()


if __name__ == '__main__':
    if not __debug__:
        sys.exit('Run without Python optimization')
    with tempfile.TemporaryDirectory(dir=Path.home() / 't545/a17') as temp:
        test(Path(temp))
