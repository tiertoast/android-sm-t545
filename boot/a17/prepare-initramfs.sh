#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Run in the builder's private VM workspace. Extract packages without installing them.
set -euo pipefail
export LC_ALL=C
init=$1
src=$(cd "$(dirname "$0")" && pwd)
mkdir -p root/bin root/km/regdb
cp "$init" root/bin/init_first_stage
elf=$(readelf -Whld root/bin/init_first_stage 2>/dev/null) || elf=
if ! grep -Eq 'Machine: +AArch64' <<<"$elf" ||
   ! grep -Eq 'Type: +(EXEC|DYN)' <<<"$elf" ||
   grep -Eq 'INTERP|\(NEEDED\)' <<<"$elf" ||
   ! grep -aqF 'first_stage_init.cpp' root/bin/init_first_stage; then
    echo "Expected a static arm64 init_first_stage from the LineageOS ramdisk. See docs/boot-from-source.md" >&2
    exit 1
fi

cache=$HOME/t545/a17/packages
mkdir -p "$cache"
extract() {
    local url=$1 sha=$2 file=$cache/${1##*/}
    if [[ ! -f $file ]]; then
        curl --fail --location --retry 2 --silent --show-error "$url" -o download.deb
        echo "$sha  download.deb" | sha256sum -c -
        mv download.deb "$file"
    fi
    echo "$sha  $file" | sha256sum -c -
    dpkg-deb -x "$file" packages
}

# Ubuntu Noble busybox-static:arm64 1:1.36.1-6ubuntu3.1
extract https://ports.ubuntu.com/ubuntu-ports/pool/main/b/busybox/busybox-static_1.36.1-6ubuntu3.1_arm64.deb \
    d96535e0402c011e0ee43449799df2f4504d44b842e4f2b3a6cbc845508eaafc
# Use the upstream-signed pair, not the Debian re-signature.
extract https://deb.debian.org/debian/pool/main/w/wireless-regdb/wireless-regdb_2026.09.03-1_all.deb \
    3a7fba8c6aff128ca715235504e026f6e30d873c032ee2f7c924e7fe6b94f624
cp packages/usr/bin/busybox root/bin/
for name in regulatory.db regulatory.db.p7s; do
    cp "packages/usr/lib/firmware/$name-upstream" "root/km/regdb/$name"
done
cp "$src/init" root/init
root/bin/busybox sh -n root/init
sha256sum root/bin/init_first_stage
