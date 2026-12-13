#!/bin/bash
# Prepares WSL2 (Ubuntu 24.04, x86_64) for the LineageOS 24 (Android 17) build and starts the source download.
# Usage, inside Ubuntu in WSL:   bash setup-los24.sh
# Safe to re-run: resumes the download (repo sync) where it stopped.
set -euo pipefail

TOP=~/los24
BRANCH=lineage-24.0           # same branch as the a17-n52r release (LineageOS 24.0)

echo "== Checks"
[ "$(uname -m)" = x86_64 ] || { echo "An x86_64 PC is needed"; exit 1; }
case "$PWD" in /mnt/*) echo "Run the script from the Linux home (cd ~), not from /mnt/c"; exit 1;; esac
FREE_GB=$(df -BG --output=avail ~ | tail -1 | tr -dc 0-9)
RAM_GB=$(free -g | awk '/Mem:/{print $2}')
echo "Free space: ${FREE_GB} GB   RAM seen by WSL: ${RAM_GB} GB   CPUs: $(nproc)"
[ "$FREE_GB" -ge 350 ] || { echo "At least 350 GB free are needed on the WSL disk"; exit 1; }

echo "== Build packages (asks for the Ubuntu password)"
sudo apt-get update -qq
sudo apt-get install -y -qq bc bison build-essential ccache curl flex g++-multilib gcc-multilib git git-lfs \
  gnupg gperf imagemagick lib32readline-dev lib32z1-dev libelf-dev liblz4-tool lz4 libsdl1.2-dev libssl-dev \
  libxml2 libxml2-utils lzop pngcrush rsync schedtool squashfs-tools xsltproc zip zlib1g-dev python3 \
  python-is-python3 libncurses-dev unzip >/dev/null

echo "== repo tool (official, from Google)"
mkdir -p ~/bin
[ -x ~/bin/repo ] || curl -fsSL https://storage.googleapis.com/git-repo-downloads/repo -o ~/bin/repo
chmod +x ~/bin/repo
export PATH=~/bin:$PATH
grep -q 'HOME/bin' ~/.bashrc || echo 'export PATH=$HOME/bin:$PATH' >> ~/.bashrc

# git identity only for the build tools (no commits are published from here)
git config --global user.name  >/dev/null || git config --global user.name  "t545-build"
git config --global user.email >/dev/null || git config --global user.email "t545-build@localhost"
git lfs install >/dev/null

echo "== ccache (compiler cache, 50 GB)"
grep -q USE_CCACHE ~/.bashrc || cat >> ~/.bashrc <<'EOF'
export USE_CCACHE=1
export CCACHE_EXEC=/usr/bin/ccache
EOF
ccache -M 50G >/dev/null

echo "== LineageOS sources ($BRANCH) in $TOP: many hours, ~150-200 GB"
mkdir -p "$TOP" && cd "$TOP"
[ -d .repo ] || repo init -u https://github.com/LineageOS/android.git -b "$BRANCH" --git-lfs --no-clone-bundle --depth=1
JOBS=$(( $(nproc) < 8 ? $(nproc) : 8 ))
until repo sync -c -j"$JOBS" --no-tags --no-clone-bundle --optimized-fetch --force-sync; do
  echo "repo sync interrupted, retrying in 60 s (Ctrl+C to stop; re-running the script resumes)"; sleep 60
done
echo "== DONE: sources downloaded to $TOP"
du -sh "$TOP"
