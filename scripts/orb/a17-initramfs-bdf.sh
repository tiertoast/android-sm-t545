#!/bin/bash
# Modifica l'initramfs della release A17 perché ath10k usi la calibrazione Wi-Fi Samsung (bdwlan.bin della vendor
# stock, /vendor/firmware/wlan/qca_cld/bdwlan.bin) invece del bdwlan.bin generico Qualcomm della partizione modem.
# Toglie anche la chiave adb dell'autore e i file *.before_* (copie vecchie) per restare nello spazio fisso
# dell'initramfs (dimensione scritta nel DTB: linux,initrd-end).
# Uso (dal Mac): orb -m t545-build bash "<repo>/scripts/orb/a17-initramfs-bdf.sh" "<repo>"
set -euo pipefail
REPO="$1"
U="$REPO/firmware/a17-n52r/unpacked"           # payload.bin estratto dal boot.img della release
BDF=~/t545/stockvendor/bdwlan_vendor_stock.bin  # dalla vendor stock T545XXS4CWJ1 (debugfs dump)
W=~/t545/a17/initramfs; rm -rf "$W"; mkdir -p "$W/root"
test "$(sha256sum "$BDF" | cut -c1-16)" = 5c4057ba9cc75c29

python3 - "$U/payload.bin" "$W/orig.cpio.gz" <<'EOF'
import sys, zlib
p = open(sys.argv[1], 'rb').read(); start = 0x32c1000
d = zlib.decompressobj(31); d.decompress(p[start:])
n = len(p) - start - len(d.unused_data)
assert n == 0x84faea6f - 0x84b00000, n      # = initrd-end - initrd-start nel DTB della release
open(sys.argv[2], 'wb').write(p[start:start + n])
EOF
cd "$W/root"
gzip -dc ../orig.cpio.gz | cpio -id --quiet 2>/dev/null

find . -name '*.before_*' -delete
: > km/adb_keys                                   # chiave dell'autore rimossa (resta il file: init lo copia)
cp "$BDF" km/bdwlan_samsung.bin
grep -q bdwlan_samsung init || sed -i 's#^\(\s*\)cp /km/t545-modem.sh /ovl/init/t545/modem.sh#&\n\1cp /km/bdwlan_samsung.bin /ovl/init/t545/#' init
sed -i 's#^ln -sf /vendor/firmware_mnt/image/bdwlan.bin $W/board.bin#cp /system/etc/init/t545/bdwlan_samsung.bin $W/board.bin  \# calibrazione Samsung (vendor stock)#' km/t545-modem.sh
grep -n 'bdwlan' init km/t545-modem.sh

find . | LC_ALL=C sort | cpio -o -H newc --owner=1000:1000  --quiet | gzip -9 -n > ../new.cpio.gz
O=$(stat -c%s ../orig.cpio.gz); N=$(stat -c%s ../new.cpio.gz)
echo "initramfs gzip: originale $O, nuovo $N"
[ "$N" -le "$O" ] || { echo "TROPPO GRANDE"; exit 1; }
# stessa lunghezza dell'originale: zeri in coda (il kernel li ignora come padding)
truncate -s "$O" ../new.cpio.gz
python3 - "$U/payload.bin" ../new.cpio.gz "$REPO/kernel/out/a17/payload-bdf.bin" <<'EOF'
import sys
p = bytearray(open(sys.argv[1], 'rb').read()); n = open(sys.argv[2], 'rb').read(); s = 0x32c1000
p[s:s + len(n)] = n
open(sys.argv[3], 'wb').write(p)
print('payload ok', len(p))
EOF
