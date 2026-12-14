set -eu
prefix=$PWD/deps/aarch64
export CC=aarch64-linux-android34-clang CXX=aarch64-linux-android34-clang++ AR=llvm-ar-18 RANLIB=llvm-ranlib-18 CFLAGS="-O2 -fPIC" CXXFLAGS="-O2 -fPIC"
for d in yaml-0.2.5 libexif-0.6.25; do
 (cd "$d"; ./configure --host=aarch64-linux-android --disable-shared --enable-static --disable-nls --prefix="$prefix"; make -j5; make install)
done
cmake -G Ninja -S libjpeg-turbo-3.2.0 -B jpeg-build -DCMAKE_SYSTEM_NAME=Linux -DCMAKE_SYSTEM_PROCESSOR=aarch64 -DCMAKE_INSTALL_PREFIX="$prefix" -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_POSITION_INDEPENDENT_CODE=ON -DENABLE_SHARED=OFF -DWITH_TURBOJPEG=OFF -DWITH_TOOLS=OFF -DWITH_TESTS=OFF -DCMAKE_BUILD_TYPE=Release
ninja -C jpeg-build -j5 install
cmake -G Ninja -S yuv -B yuv-cmake -DCMAKE_SYSTEM_NAME=Linux -DCMAKE_SYSTEM_PROCESSOR=aarch64 -DCMAKE_POSITION_INDEPENDENT_CODE=ON -DCMAKE_BUILD_TYPE=Release
ninja -C yuv-cmake -j5 yuv
cp yuv-cmake/libyuv.a "$prefix/lib/"
cp -R yuv/include/* "$prefix/include/"
(cd openssl-3.5.4; ./Configure linux-aarch64 no-shared no-tests no-apps no-module no-asm --prefix="$prefix" --libdir=lib; make -j5 build_libs; make install_dev)
