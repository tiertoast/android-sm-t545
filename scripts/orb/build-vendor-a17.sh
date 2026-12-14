#!/bin/bash
# Run in Ubuntu arm64 on ext4. Use a fresh directory for each build.
set -euo pipefail
export repo=$(cd "$(dirname "$0")/../.." && pwd)
export D=$repo/build-recipes/vendor
export cache=${VENDOR_CACHE:-$HOME/t545/a17/downloads}
mkdir -p "$cache"
mkdir -m 700 "${1:-$HOME/t545/a17/vendor-build}"
cd "${1:-$HOME/t545/a17/vendor-build}"
export P=$PWD N=$PWD/android-ndk-r27c/toolchains/llvm/prebuilt/linux-x86_64
bash "$D/fetch.sh"
mkdir tools
(
    cd tools
    apt-get download python3-pip-whl pkgconf-bin libpkgconf3 patchelf glslang-tools spirv-tools
    for f in *.deb; do dpkg-deb -x "$f" .; done
    ln -s pkgconf usr/bin/pkg-config
    for target in aarch64-linux-android34 armv7a-linux-androideabi34; do
        for compiler in clang clang++; do
            ln -s "$D/ndk-cc" "usr/bin/$target-$compiler"
        done
    done
)
python3 -m venv --without-pip py
PYTHONPATH=$(echo "$P"/tools/usr/share/python-wheels/pip*.whl) py/bin/python3 -m pip install \
    pip meson==1.12.1 ninja==1.13.2 cmake==3.31.6 Mako==1.4.3 PyYAML==6.0.4 Jinja2==3.1.6 \
    ply==3.11 packaging==26.4 pyelftools==0.33 pyparsing==3.3.3
export PATH=$P/tools/usr/bin:$P/py/bin:$PATH LD_LIBRARY_PATH=$P/tools/usr/lib/aarch64-linux-gnu

bash "$D/services.sh"
bash "$D/graphics.sh"
bash "$D/camera-deps.sh"
bash "$D/camera.sh"
bash "$D/stage.sh"
echo "Vendor inputs in $P/built"
