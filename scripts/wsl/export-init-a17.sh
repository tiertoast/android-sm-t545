#!/bin/bash
# Export the static Android 17 init after building gtactivexl in WSL.
set -euo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd)
product=$HOME/los24/out/target/product/gtactivexl
dest=${1:-/mnt/c/T545-transfer}
for src in "$product/ramdisk/init" "$product/obj/EXECUTABLES/init_first_stage_intermediates/init"; do
    [[ -s $src && -f $src && ! -L $src ]] || continue
    if bash "$repo/boot/a17/check-init.sh" "$src"; then
        mkdir -p "$dest"
        cp "$src" "$dest/init_first_stage"
        echo "Copied $src to $dest/init_first_stage"
        (cd "$dest" && sha256sum init_first_stage | tee init_first_stage.sha256)
        exit 0
    fi
done
echo "No static first-stage init under $product. Build init_first_stage in WSL (docs/boot-from-source.md)." >&2
exit 1
