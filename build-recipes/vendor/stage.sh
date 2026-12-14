set -eu
for bits in 64 32; do
    out=built/mesa
    vk=adreno
    if [[ $bits == 32 ]]; then out+=/lib32; vk=freedreno; fi
    src=m$bits/src
    mkdir -p "$out"/{egl,hw}
    cp "$src"/mesa/glapi/es[12]api/libGLES*_mesa.so "$src/egl/libEGL_mesa.so" "$out/egl/"
    cp "$src/gallium/targets/dri/libgallium_dri.so" "$out/"
    cp "$src/freedreno/vulkan/libvulkan_freedreno.so" "$out/hw/vulkan.$vk.so"
    for file in "$out"/{egl/*.so,hw/*.so,libgallium_dri.so}; do
        llvm-strip-18 --strip-unneeded "$file"
        patchelf --page-size 4096 --remove-rpath "$file"
    done
done
llvm-strip-18 --strip-unneeded built/{bin/*,sensors/bin/*,sensors/lib64/*.so}

etc=built/camera/etc/libcamera
lib=built/camera/lib64
ipa=$lib/libcamera/ipa/ipa_soft_simple.so
mkdir -p "$etc/ipa/simple" "$lib"/{hw,libcamera/ipa}
cp "$D"/camera/*.yaml "$etc/"
cp libcamera/src/ipa/simple/data/{s5k3l6,s5k4ha,uncalibrated}.yaml "$etc/ipa/simple/"
patch -d "$etc/ipa/simple" -p1 <"$D/camera/color.patch"
cp cam/src/libcamera/{base/libcamera-base.so,libcamera.so} "$lib/"
cp cam/src/android/libcamera-hal.so "$lib/hw/camera.libcamera.so"
cp cam/src/ipa/simple/ipa_soft_simple.so "$ipa"
for file in "$lib"/{libcamera*.so,hw/*.so} "$ipa"; do
    llvm-strip-18 --strip-unneeded "$file"
    patchelf --page-size 4096 --remove-rpath --replace-needed libc++_shared.so libcxx_libcamera.so "$file"
done
cp "$N/sysroot/usr/lib/aarch64-linux-android/libc++_shared.so" "$lib/libcxx_libcamera.so"
llvm-strip-18 --strip-unneeded "$lib/libcxx_libcamera.so"
patchelf --page-size 4096 --set-soname libcxx_libcamera.so "$lib/libcxx_libcamera.so"

key=cam/src/ipa-priv-key.pem
openssl dgst -sha256 -sign "$key" -out "$ipa.sign" "$ipa"
openssl dgst -sha256 -verify <(openssl pkey -in "$key" -pubout) -signature "$ipa.sign" "$ipa"
