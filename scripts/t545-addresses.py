#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Reference for the SM-T545 boot stub. Keep real inputs and outputs private."""
import hashlib
import re
import sys


def addresses(serial):
    token = serial.encode('ascii')
    digest = hashlib.sha256(b't545-bt-v1\0' + token).digest()
    bt = bytes(6)
    for i in range(0, 27, 6):
        candidate = digest[i:i+6]
        if candidate not in (bytes(6), b'\xff' * 6):
            bt = candidate
            break
    wifi = bytearray(hashlib.sha256(b't545-wifi-v1\0' + token).digest()[:6])
    wifi[0] = (wifi[0] & 0xfc) | 2
    return bt, wifi


if __name__ == '__main__':
    if len(sys.argv) != 2 or not re.fullmatch(r'[A-Za-z0-9_-]{4,24}', sys.argv[1]):
        sys.exit('Usage: t545-addresses.py <serial> (4-24 ASCII letters, digits, _ or -)')
    bt, wifi = addresses(sys.argv[1])
    print('bt=' + bt.hex(':').upper())
    print('wifi=' + wifi.hex(':').upper())
