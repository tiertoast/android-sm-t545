#!/usr/bin/env python3
"""vbmeta_disable.py — crea un vbmeta con verifica disattivata (flags=3) e il relativo tar per Odin.

Equivale a `avbtool ... --flags 3` / `fastboot --disable-verity --disable-verification`:
imposta nell'header AVB il campo `flags` (offset 120, big-endian) a
  1 = HASHTREE_DISABLED (dm-verity off)  |  2 = VERIFICATION_DISABLED.
Non tocca altro. La firma originale diventa non valida: accettato solo con bootloader sbloccato.

Uso:  python3 scripts/vbmeta_disable.py <vbmeta.img stock> <cartella di uscita>
Esce: vbmeta.img (patchato) e vbmeta_disabled.tar (da caricare nello slot AP di Odin).
Non esegue nessun flash.
"""
import hashlib, os, struct, sys, tarfile

def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    src, outdir = sys.argv[1], sys.argv[2]
    data = bytearray(open(src, "rb").read())
    if data[:4] != b"AVB0":
        sys.exit(f"{src}: non è un'immagine vbmeta AVB (magic {bytes(data[:4])!r})")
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
    print(f"{tar}  (Odin: slot AP)")

if __name__ == "__main__":
    main()
