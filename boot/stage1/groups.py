#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""groups.py <dtb> -> prints groups.h for the stage1 stub.

The bring-up bisect enables groups of /soc@0 nodes one at a time. Every controllable node carries an explicit
status = "disabled" in the DTB (t545-disable.dtsi); the stub patches that 9-byte value in place to "okay\\0\\0\\0\\0\\0"
(strcmp-compatible) for the groups under test, so a single DTB covers all variants.
"""
import argparse
from pathlib import Path
import re
import struct
import sys

# (name, [node unit names under /soc@0]) - tested in this order, each on top of everything already known to be good
GROUPS = [
    ("tcsr", ["syscon@1f60000", "hwlock@1f40000"]),
    ("pdc", ["interrupt-controller@b220000", "reset-controller@b2e0000"]),
    ("rsc", ["rsc@179c0000", "mailbox@17990000"]),
    ("noc", ["interconnect@1380000", "interconnect@14e0000", "interconnect@1500000", "interconnect@1620000",
             "interconnect@16e0000", "interconnect@1700000", "interconnect@1740000"]),
    ("noc2", ["interconnect@17900000", "interconnect@17d41000"]),
    ("llcc", ["system-cache-controller@1100000"]),
    ("smmu", ["iommu@15000000"]),
    ("spmi", ["spmi@c440000"]),
    ("usb", ["phy@88e2000", "usb@a6f8800"]),
    ("geni", ["geniqup@8c0000", "geniqup@ac0000", "dma-controller@800000", "dma-controller@a00000"]),
    ("mmc", ["mmc@7c4000"]),
    ("gpu", ["clock-controller@5090000", "iommu@5040000", "gmu@506a000", "gpu@5000000"]),
    ("disp", ["clock-controller@af00000", "display-subsystem@ae00000"]),
    ("video", ["clock-controller@ab00000", "video-codec@aa00000"]),
    ("cam", ["clock-controller@ad00000", "cci@ac4a000", "isp@acb3000"]),
    ("aoss", ["reset-controller@c2a0000", "power-management@c300000"]),
    ("cpufreq", ["cpufreq@17d43000", "lmh@17d70800", "lmh@17d78800"]),
    ("thermal", ["thermal-sensor@c263000", "thermal-sensor@c265000"]),
    ("misc", ["qfprom@784000", "regulator@ff1000"]),
    ("remote", ["remoteproc@8300000"]),  # ipa@1e40000 enabled directly in A1717 DTS
    ("pinctrl", ["pinctrl@3400000"]),
    ("adsp", ["remoteproc@62400000"]),
    ("wifi", ["remoteproc@4080000", "wifi@18800000"]),
]


def be32(b, o):
    return struct.unpack_from(">I", b, o)[0]


def walk(b):
    assert be32(b, 0) == 0xd00dfeed
    so, ss = be32(b, 8), be32(b, 12)
    p = so
    path = []
    out = {}
    while True:
        t = be32(b, p)
        p += 4
        if t == 1:
            e = b.index(b"\0", p)
            path.append(b[p:e].decode())
            p = (e + 1 + 3) & ~3
        elif t == 2:
            path.pop()
        elif t == 3:
            ln, no = be32(b, p), be32(b, p + 4)
            p += 8
            e = b.index(b"\0", ss + no)
            name = b[ss + no:e].decode()
            out[("/".join(path), name)] = (p, ln)
            p += (ln + 3) & ~3
        elif t == 4:
            pass
        else:
            break
    return out


RADIOS = {
    'bt': ('/soc@0/geniqup@8c0000/serial@898000/bluetooth', 'local-bd-address'),
    'wifi': ('/soc@0/wifi@18800000', 'local-mac-address'),
}


def radio_offsets(props, required):
    offsets = {}
    for key, prop in RADIOS.items():
        off, size = props.get(prop, (0, 0))
        if (required or off) and size != 6:
            sys.exit(f'{prop[1]} missing or not six bytes on {prop[0]}')
        offsets[key] = off
    return offsets


def personal(path):
    error = 'Invalid addresses.txt: expected one bt= and one wifi= line with six colon-separated hex bytes each'
    values = {}
    for line in path.read_bytes().splitlines():
        match = re.fullmatch(rb'(bt|wifi)=([0-9A-Fa-f]{2}(?::[0-9A-Fa-f]{2}){5})', line)
        if not match:
            sys.exit(error)
        key = match[1].decode()
        value = bytes.fromhex(match[2].replace(b':', b'').decode())
        if key in values or value in (bytes(6), b'\xff' * 6) or (key == 'wifi' and value[0] & 1):
            sys.exit('Invalid addresses.txt: duplicate, reserved or multicast Wi-Fi address')
        values[key] = value[::-1] if key == 'bt' else value
    if values.keys() != RADIOS.keys():
        sys.exit(error)
    return values


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('dtb', type=Path)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--own', type=Path, help='optional private override file')
    mode.add_argument('--reference', type=Path, help='historical verification DTB only')
    args = parser.parse_args()
    b = args.dtb.read_bytes()
    props = walk(b)
    radio = radio_offsets(props, args.own or args.reference)
    values = None
    if args.own or args.reference:
        if any(b[o:o+6] != bytes(6) for o in radio.values()):
            sys.exit('Expected zero radio placeholders in the input DTB')
        if args.reference:
            ref = args.reference.read_bytes()
            offsets = radio_offsets(walk(ref), True)
            values = {key: ref[o:o+6] for key, o in offsets.items()}
        elif args.own.exists() or args.own.is_symlink():
            print('WARNING: personal boot image with fixed radio addresses. DO NOT SHARE.', file=sys.stderr)
            if args.own.is_symlink() or not args.own.is_file():
                sys.exit('Expected a regular addresses.txt file')
            values = personal(args.own)
    if values:
        b = bytearray(b)
        for key, off in radio.items():
            b[off:off+6] = values[key]
        args.dtb.write_bytes(b)
    offs = []
    starts = [0]
    for name, nodes in GROUPS:
        for n in nodes:
            key = ("/soc@0/" + n, "status")
            key = ("/" + "/soc@0/" + n, "status") if key not in props else key
            cand = [k for k in props if k[1] == "status" and k[0].endswith("soc@0/" + n)]
            assert len(cand) == 1, (n, cand)
            off, ln = props[cand[0]]
            assert ln == 9 and b[off:off + 9] == b"disabled\0", (n, b[off:off + 9])
            offs.append(off)
        starts.append(len(offs))
    bis = [k for k in props if k[1] == "t545,bisect"]
    assert len(bis) == 1, bis
    bis_off = props[bis[0]][0]
    print("/* generated by groups.py - do not edit */")
    prot = [k for k in props if k[1] == "protected-clocks"]
    if prot:
        poff, pln = props[prot[0]]
        print("#define PROT_OFF %#x" % poff)
        print("#define PROT_N %d" % (pln // 4))
    else:
        print("#define PROT_OFF 0")
        print("#define PROT_N 0")
    ba_cand = [k for k in props if k[1] == "bootargs" and k[0].endswith("/chosen")]
    serial_off = 0
    serial_max = 0
    if ba_cand:
        boff, bln = props[ba_cand[0]]
        ba = b[boff:boff + bln]
        key = b"androidboot.serialno="
        search_pos = 0
        while True:
            pos = ba.find(key, search_pos)
            if pos < 0:
                break
            if pos == 0 or ba[pos - 1] in (0x20, 0x09, 0x00):
                vstart = pos + len(key)
                i = vstart
                while i < len(ba) and ba[i] not in (0x00, 0x20, 0x09):
                    i += 1
                while i < len(ba) and ba[i] == 0x20:
                    i += 1
                slot = (i - vstart - 1) if (i < len(ba) and ba[i] != 0) else (i - vstart)
                if slot > 0:
                    serial_off = boff + vstart
                    serial_max = slot
            search_pos = pos + 1
    print("#define NGROUPS %d" % len(GROUPS))
    print("#define BISECT_OFF %#x" % bis_off)
    if args.own and (not serial_off or serial_max != 24):
        sys.exit('Expected a 24-byte serial slot')
    print("#define BDADDR_OFF %#x" % radio['bt'])
    print("#define WMAC_OFF %#x" % radio['wifi'])
    print("#define DERIVE_RADIO %d" % bool(args.own and not values))
    print("#define SERIAL_OFF %#x" % serial_off)
    print("#define SERIAL_MAX %d" % serial_max)
    print("static const char gname[NGROUPS][10] = {%s};" % ",".join('"%s"' % n[:9] for n, _ in GROUPS))
    print("static const unsigned short gstart[NGROUPS + 1] = {%s};" % ",".join(str(s) for s in starts))
    print("static const unsigned int goff[%d] = {%s};" % (len(offs), ",".join("%#x" % o for o in offs)))


main()
