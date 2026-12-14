set -euo pipefail

fetch() {
    local file=$1
    if [[ ! -f $cache/$file ]]; then
        curl -fLsS --retry 3 "$2" -o "$cache/$file.part"
        mv "$cache/$file.part" "$cache/$file"
    fi
    echo "$3  $cache/$file" | sha256sum -c
}

checkout() {
    git init -q "$1"
    git -C "$1" fetch --quiet --depth=1 "https://github.com/$2/$1.git" "$3"
    git -C "$1" checkout --quiet --detach "$3"
}

fetch ndk.zip https://dl.google.com/android/repository/android-ndk-r27c-linux.zip \
    59c2f6dc96743b5daf5d1626684640b20a6bd2b1d85b13156b90333741bad5cc
python3 -m zipfile -e "$cache/ndk.zip" .
checkout qrtr linux-msm 29e36ae164389580a0f8ea7a7fdb728140ae978d
checkout rmtfs linux-msm b30a3eb38f9af283f18dbd3c7755653efc52c094
checkout tqftpserv linux-msm eb4b9a04ff92d2753ededf32cc3b6ed287f6e29b
checkout hexagonrpc linux-msm 3702396f3ef64a9e56af3aabc4d926f7007dd7ea
checkout zstd facebook f8745da6ff1ad1e7bab384bd1f9d742439278e99
fetch mesa.tar.xz https://archive.mesa3d.org/mesa-26.2.5.tar.xz \
    794b3d1729075dae7ebd47c7283b7ca0cdb5dec668f7f11cc0a5d82f6138a0a5
git clone --depth=1 --branch v0.7.2 https://git.libcamera.org/libcamera/libcamera.git libcamera
test "$(git -C libcamera rev-parse HEAD)" = 191e202178f02430b5942397c70d215cdd2056fa
git -C libcamera apply --whitespace=nowarn "$repo/android/patches/libcamera/libcamera-t545-isp-a17.diff"
fetch 3.2.0.tar.gz https://github.com/libjpeg-turbo/libjpeg-turbo/archive/refs/tags/3.2.0.tar.gz \
    980dd81f425082aa6d7c9e47fef27554ce7a9ffc8e2f6e863b97d263c5c50858
fetch libexif-0.6.25.tar.xz https://github.com/libexif/libexif/releases/download/v0.6.25/libexif-0.6.25.tar.xz \
    62f74cf3bf673a6e24d2de68f6741643718541f83aca5947e76e3978c25dce83
fetch yaml-0.2.5.tar.gz https://pyyaml.org/download/libyaml/yaml-0.2.5.tar.gz \
    c642ae9b75fee120b2d96c712538bd2cf283228d2337df2cf2988e3c02678ef4
fetch openssl-3.5.4.tar.gz https://github.com/openssl/openssl/releases/download/openssl-3.5.4/openssl-3.5.4.tar.gz \
    967311f84955316969bdb1d8d4b983718ef42338639c621ec4c34fddef355e99
for file in mesa.tar.xz 3.2.0.tar.gz libexif-0.6.25.tar.xz yaml-0.2.5.tar.gz openssl-3.5.4.tar.gz; do
    tar xf "$cache/$file"
done
yuv=500f45652c459cfccd20f83f297eb66cb7b015cb
git init -q yuv
git -C yuv fetch --quiet --depth=1 https://chromium.googlesource.com/libyuv/libyuv "$yuv"
git -C yuv checkout --quiet --detach "$yuv"

mkdir -p built/{firmware,fp/lib64}
fw=https://gitlab.com/kernel-firmware/linux-firmware/-/raw/bccca66f16378bc0097dccadf42b64cf08afb8f5
for path in qca/crbtfw21.tlv qca/crnv21.bin ath10k/WCN3990/hw1.0/firmware-5.bin; do
    file=${path##*/}
    [[ $path != qca/* ]] || file=${file%.*}_lfw.${file##*.}
    curl -fsSL --retry 3 "$fw/$path" -o "built/firmware/$file"
done
vndk=https://android.googlesource.com/platform/prebuilts/vndk/v30/+/5f9884aa352825291757dfd6694b874ad8c1805e
curl -fsSL --retry 3 "$vndk/arm64/arch-arm64-armv8-a/shared/vndk-core/libcrypto.so?format=TEXT" |
    base64 -d >built/fp/lib64/libcrypto.so
echo 'f96761f274f2af0dfa73aa68111a19949d341ac0d877f81e5009577470bfdee6  built/fp/lib64/libcrypto.so' | sha256sum -c
