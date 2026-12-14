set -eu
mesa=$repo/build-recipes/mesa
# Reuse the Android flags, without running the historical machine-specific build.
source "$mesa/options.sh"
for a in aarch64 armv7; do
    sed -e 's|/build2/mesa/android-ndk-r27c/toolchains/llvm/prebuilt/linux-x86_64/bin/||g' \
        -e "s|/build2/mesa|$P|g" -e 's/llvm-ar/llvm-ar-18/;s/llvm-strip/llvm-strip-18/' \
        "$mesa/android-$a-opt.cross" >"$a.cross"
    meson setup "z$a" zstd/build/meson --cross-file="$a.cross" --prefix="$P/deps/$a" \
        --libdir=lib -Ddefault_library=static -Dbin_programs=false --buildtype=release
    ninja -j8 -C "z$a" install
    bits=64
    if [[ $a == armv7 ]]; then bits=32; fi
    meson setup "m$bits" mesa-26.2.5 "${COMMON_OPTS[@]}" --cross-file="$a.cross"
    ninja -j8 -C "m$bits"
done
