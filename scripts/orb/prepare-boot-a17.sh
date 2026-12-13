#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Private toolchain for Ubuntu Noble arm64 in OrbStack with x86-64 emulation.
set -euo pipefail
dest=$HOME/t545/a17/r547379
if [[ -e $dest ]]; then
    echo "$dest already exists, leaving intact" >&2
    exit 1
fi
mkdir -p "$(dirname "$dest")"
stage=$(mktemp -d "$dest.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
cd "$stage"
mkdir -p bin lib lists/partial
url=https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+/refs/heads/android16-release/clang-r547379
for file in bin/clang-20 bin/lld lib/libxml2.so.2; do
    curl -fsSL --retry 2 "$url/$file?format=TEXT" | base64 -d >"$file"
done
sha256sum -c <<'HASHES'
93cdd5d8f133481ab673e9c8e26ba448c491fbde333e62c02338ef6149e9a7d8  bin/clang-20
55bfa2be5af6af9a3d9a17e310c501c0aca10f5431649988ed0a9a233c911652  bin/lld
c4c0758107c4ec16298afe6c4cdd61b2f8938adeb5eabd84629ab82911fcdb4b  lib/libxml2.so.2
HASHES
chmod +x bin/*
ln -s lld bin/ld.lld
echo 'deb [arch=amd64] https://archive.ubuntu.com/ubuntu noble main' >amd.list
opts=(-o Dir::Cache="$stage" -o Dir::Etc::sourcelist="$stage/amd.list" -o Dir::Etc::sourceparts=-
      -o Dir::State::lists="$stage/lists" -o APT::Architecture=amd64 -o APT::Sandbox::User="$USER")
apt-get "${opts[@]}" update
apt-get "${opts[@]}" download libc6 libgcc-s1 zlib1g
for pkg in *.deb; do dpkg-deb -x "$pkg" runtime; done
lib=$stage/runtime/usr/lib/x86_64-linux-gnu
"$lib/ld-linux-x86-64.so.2" --library-path "$lib:$stage/lib" "$stage/bin/clang-20" --version
mv -T "$stage" "$dest"
