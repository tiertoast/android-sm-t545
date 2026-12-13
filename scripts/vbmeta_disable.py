#!/usr/bin/env python3
"""vbmeta_disable.py: creates a vbmeta with verification disabled (flags=3) and the matching tar for Odin.

Equivalent to `avbtool ... --flags 3` / `fastboot --disable-verity --disable-verification`:
sets the AVB header field `flags` (offset 120, big-endian) to
  1 = HASHTREE_DISABLED (dm-verity off)  |  2 = VERIFICATION_DISABLED.
Touches nothing else. The original signature becomes invalid: accepted only with an unlocked bootloader.

Usage:  python3 scripts/vbmeta_disable.py <stock vbmeta.img> <output folder>
Output: vbmeta.img (patched) and vbmeta_disabled.tar (for Odin's AP slot).
Doesn't flash anything.
"""
import hashlib, os, struct, sys, tarfile

def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    src, outdir = sys.argv[1], sys.argv[2]
    data = bytearray(open(src, "rb").read())
    if data[:4] != b"AVB0":
        sys.exit(f"{src}: is not an AVB vbmeta image (magic {bytes(data[:4])!r})")
    old = struct.unpack_from(">I", data, 120)[0]
    struct.pack_into(">I", data, 120, old | 3)
    os.makedirs(outdir, exist_ok=True)
    img = os.path.join(outdir, "vbmeta.img")
    open(img, "wb").write(data)
    tar = os.path.join(outdir, "vbmeta_disabled.tar")
    with tarfile.open(tar, "w", format=tarfile.USTAR_FORMAT) as t:
        t.add(img, arcname="vbmeta.img")
    print(f"flags: {old} -> {old | 3}")
    print(f"{img}  sha256={hashlib.sha256(data).hexdigest()}")
    print(f"{tar}  (Odin: AP slot)")

if __name__ == "__main__":
    main()
