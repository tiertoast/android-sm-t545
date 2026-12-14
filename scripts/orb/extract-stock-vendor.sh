#!/bin/bash
# Extract only the SM-T545 stock vendor filesystem into a new VM directory.
set -euo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd)
dest=${1:-$HOME/t545/a17/phase4/stock}
[[ ! -e $dest ]] || { echo "Destination already exists: $dest" >&2; exit 1; }
mkdir -p "$(dirname "$dest")"
work=$(mktemp -d "$(dirname "$dest")/vendor.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
python3 - "$repo"/firmware/SM-T545_*.zip <<'PY' | lz4 -dc >"$work/vendor.sparse"
import shutil, sys, tarfile, zipfile
if len(sys.argv) != 2:
    sys.exit('Expected one SM-T545 firmware zip')
with zipfile.ZipFile(sys.argv[1]) as z:
    ap, = [name for name in z.namelist() if name.startswith('AP_T545XXS4CWJ1_')]
    with z.open(ap) as f, tarfile.open(fileobj=f, mode='r|', bufsize=1024*1024) as tar:
        for member in tar:
            if member.name == 'vendor.img.ext4.lz4' and member.isfile():
                shutil.copyfileobj(tar.extractfile(member), sys.stdout.buffer, 1024*1024)
                break
        else:
            sys.exit('No stock vendor image in AP')
PY
simg2img "$work/vendor.sparse" "$work/vendor.raw"
echo "fae0e5c421fd18b431fe6ff653faf8ca2245c2c3fc11c4bbde5432556cb8e99f  $work/vendor.raw" | sha256sum -c
(
    cd "$work"
    mkdir tree
    debugfs -R 'rdump / tree' vendor.raw 2>debugfs.log
    if grep -Ev '^debugfs |Operation not permitted while changing ownership' debugfs.log >&2; then exit 1; fi
    test -s tree/build.prop
    chmod -R u+rwX tree
)
mv -T "$work/tree" "$dest"
echo "$dest"
