#!/bin/bash
# Pack only a completed image set from build-los24.sh and its matching external boot.
set -euo pipefail
[[ $# == 2 ]] || { echo "Usage: $0 <image directory> <boot.img>" >&2; exit 2; }
boot=$(realpath "$2")
cd "$1"
case $(cat signing-mode) in
  private) ;;
  test)
    [[ ${T545_TEST_KEYS:-0} == 1 ]] || { echo "Refusing test images without T545_TEST_KEYS=1" >&2; exit 1; }
    echo "WARNING: PUBLIC TEST KEYS. Do not distribute this archive." >&2 ;;
  *) echo "Unknown signing mode" >&2; exit 1 ;;
esac
sha256sum signing-mode variant system.img vendor.img | cmp - SHA256SUMS
[[ $(head -c 8 "$boot") == 'ANDROID!' ]] || { echo "Invalid boot image" >&2; exit 1; }
suffix=
if [[ $(cat variant) == debug ]]; then suffix=_debug; fi
archive=$PWD/T545_A17_custom${suffix}_AP.tar
work=$(mktemp -d "$PWD/pack.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
cp "$boot" "$work/boot.img"
for part in system vendor; do
    if [[ $(od -An -tx1 -N4 "$part.img" | tr -d ' ') == 3aff26ed ]]; then
        cp "$part.img" "$work/$part.img.ext4"
    else
        "$HOME/los24/out/host/linux-x86/bin/img2simg" "$part.img" "$work/$part.img.ext4"
    fi
done
tar --format=ustar -cf "$work/ap.tar" -C "$work" boot.img system.img.ext4 vendor.img.ext4
mv "$work/ap.tar" "$archive"
sha256sum "$archive"
