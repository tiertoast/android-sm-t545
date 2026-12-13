#!/bin/bash
# Modifies the A17 release initramfs so that ath10k uses the Samsung Wi-Fi calibration (bdwlan.bin from the stock
# vendor, /vendor/firmware/wlan/qca_cld/bdwlan.bin) instead of the generic Qualcomm bdwlan.bin from the modem partition.
# Also removes the author's adb key and the *.before_* files (old copies) to stay within the fixed initramfs
# space (size written in the DTB: linux,initrd-end).
# Usage (from the Mac): orb -m t545-build bash "<repo>/scripts/orb/a17-initramfs-bdf.sh" "<repo>"
set -euo pipefail
REPO="$1"
U="$REPO/firmware/a17-n52r/unpacked"           # payload.bin extracted from the release boot.img
BDF=~/t545/stockvendor/bdwlan_vendor_stock.bin  # from the stock T545XXS4CWJ1 vendor (debugfs dump)
W=~/t545/a17/initramfs; rm -rf "$W"; mkdir -p "$W/root"
test "$(sha256sum "$BDF" | cut -c1-16)" = 5c4057ba9cc75c29

python3 - "$U/payload.bin" "$W/orig.cpio.gz" <<'EOF'
import sys, zlib
p = open(sys.argv[1], 'rb').read(); start = 0x32c1000
d = zlib.decompressobj(31); d.decompress(p[start:])
n = len(p) - start - len(d.unused_data)
assert n == 0x84faea6f - 0x84b00000, n      # = initrd-end - initrd-start in the release DTB
open(sys.argv[2], 'wb').write(p[start:start + n])
EOF
cd "$W/root"
gzip -dc ../orig.cpio.gz | cpio -id --quiet 2>/dev/null

find . -name '*.before_*' -delete
: > km/adb_keys                                   # author's key removed (the file stays: init copies it)
cp "$BDF" km/bdwlan_samsung.bin
grep -q bdwlan_samsung init || sed -i 's#^\(\s*\)cp /km/t545-modem.sh /ovl/init/t545/modem.sh#&\n\1cp /km/bdwlan_samsung.bin /ovl/init/t545/#' init
sed -i 's#^ln -sf /vendor/firmware_mnt/image/bdwlan.bin $W/board.bin#cp /system/etc/init/t545/bdwlan_samsung.bin $W/board.bin  \# Samsung calibration (stock vendor)#' km/t545-modem.sh
grep -n 'bdwlan' init km/t545-modem.sh

find . | LC_ALL=C sort | cpio -o -H newc --owner=1000:1000  --quiet | gzip -9 -n > ../new.cpio.gz
O=$(stat -c%s ../orig.cpio.gz); N=$(stat -c%s ../new.cpio.gz)
echo "initramfs gzip: original $O, new $N"
[ "$N" -le "$O" ] || { echo "TOO BIG"; exit 1; }
# same length as the original: trailing zeros (the kernel ignores them as padding)
truncate -s "$O" ../new.cpio.gz
python3 - "$U/payload.bin" ../new.cpio.gz "$REPO/kernel/out/a17/payload-bdf.bin" <<'EOF'
import sys
p = bytearray(open(sys.argv[1], 'rb').read()); n = open(sys.argv[2], 'rb').read(); s = 0x32c1000
p[s:s + len(n)] = n
open(sys.argv[3], 'wb').write(p)
print('payload ok', len(p))
EOF
