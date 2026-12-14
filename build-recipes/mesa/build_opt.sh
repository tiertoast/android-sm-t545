#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
export PATH=$HOME/.local/bin:$PATH
source "$(dirname "$0")/options.sh"
cd /build2/mesa

echo "=== [1/2] Configuring & building 64-bit Mesa (build_opt64) ==="
rm -rf build_opt64 stage_opt64
meson setup build_opt64 mesa-26.2.5 "${COMMON_OPTS[@]}" --cross-file=/build2/mesa/android-aarch64-opt.cross
ninja -C build_opt64 -j6
meson install -C build_opt64 --destdir=/build2/mesa/stage_opt64

echo "=== [2/2] Configuring & building 32-bit Mesa (build_opt32) ==="
rm -rf build_opt32 stage_opt32
meson setup build_opt32 mesa-26.2.5 "${COMMON_OPTS[@]}" --cross-file=/build2/mesa/android-armv7-opt.cross
ninja -C build_opt32 -j6
meson install -C build_opt32 --destdir=/build2/mesa/stage_opt32

echo "=== Mesa opt64 + opt32 build complete ==="
find /build2/mesa/stage_opt64 /build2/mesa/stage_opt32 -type f -name "*.so" -ls
