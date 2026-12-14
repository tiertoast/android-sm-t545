# SPDX-License-Identifier: GPL-2.0-only
# Sourced only for offline verification of historical images.
echo "Verification only: rebuilding the $mode reference layout" >&2
reference=$repo/firmware/a17-n52r/unpacked
case "$mode" in
    custom|probe) image=$repo/kernel/out/a17/Image ;;
    release) image=$reference/Image ;;
    *) echo "Unexpected regression mode: $mode" >&2; exit 2 ;;
esac
root=$reference/rd
manifest=$boot/verification/newc.list
stock=$repo/firmware/extracted/boot.img
[[ -f $stock ]] || stock=$reference/ok_dtb0.dtb
