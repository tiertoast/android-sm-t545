set -eu
# Android links the unversioned .so files. Keep exceptions and shared libc++.
sed -i '/version : libcamera_.*version,/d' libcamera/src/libcamera/{base/,}meson.build
sed -e "s|, '-fno-exceptions'.*|]|" aarch64.cross >cam.cross
meson setup cam libcamera --cross-file=cam.cross --prefix=/vendor --libdir=lib64 --sysconfdir=etc --datadir=etc --buildtype=release -Dwerror=false -Dandroid=enabled -Dandroid_platform=generic -Dpipelines=simple -Dipas=simple -Dauto_features=disabled -Dtest=false -Dcpp_args="-I$P/deps/aarch64/include" -Dcpp_link_args="['-L$P/deps/aarch64/lib','-Wl,--exclude-libs,ALL']"
ninja -C cam -j7
