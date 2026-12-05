#!/bin/bash
# Prepara WSL2 (Ubuntu 24.04, x86_64) per la build di LineageOS 24 (Android 17) e avvia il download dei sorgenti.
# Uso, dentro Ubuntu in WSL:   bash setup-los24.sh
# Si può rilanciare: riprende il download (repo sync) da dove si era fermato.
set -euo pipefail

TOP=~/los24
BRANCH=lineage-24.0           # stesso ramo della release a17-n52r (LineageOS 24.0)

echo "== Controlli"
[ "$(uname -m)" = x86_64 ] || { echo "Serve un PC x86_64"; exit 1; }
case "$PWD" in /mnt/*) echo "Lancia lo script dalla home di Linux (cd ~), non da /mnt/c"; exit 1;; esac
FREE_GB=$(df -BG --output=avail ~ | tail -1 | tr -dc 0-9)
RAM_GB=$(free -g | awk '/Mem:/{print $2}')
echo "Spazio libero: ${FREE_GB} GB   RAM vista da WSL: ${RAM_GB} GB   CPU: $(nproc)"
[ "$FREE_GB" -ge 350 ] || { echo "Servono almeno 350 GB liberi nel disco di WSL"; exit 1; }

echo "== Pacchetti di build (chiede la password di Ubuntu)"
sudo apt-get update -qq
sudo apt-get install -y -qq bc bison build-essential ccache curl flex g++-multilib gcc-multilib git git-lfs \
  gnupg gperf imagemagick lib32readline-dev lib32z1-dev libelf-dev liblz4-tool lz4 libsdl1.2-dev libssl-dev \
  libxml2 libxml2-utils lzop pngcrush rsync schedtool squashfs-tools xsltproc zip zlib1g-dev python3 \
  python-is-python3 libncurses-dev unzip >/dev/null

echo "== Strumento repo (ufficiale Google)"
mkdir -p ~/bin
[ -x ~/bin/repo ] || curl -fsSL https://storage.googleapis.com/git-repo-downloads/repo -o ~/bin/repo
chmod +x ~/bin/repo
export PATH=~/bin:$PATH
grep -q 'HOME/bin' ~/.bashrc || echo 'export PATH=$HOME/bin:$PATH' >> ~/.bashrc

# identità git solo per gli strumenti di build (nessun commit pubblicato da qui)
git config --global user.name  >/dev/null || git config --global user.name  "t545-build"
git config --global user.email >/dev/null || git config --global user.email "t545-build@localhost"
git lfs install >/dev/null

echo "== ccache (cache di compilazione, 50 GB)"
grep -q USE_CCACHE ~/.bashrc || cat >> ~/.bashrc <<'EOF'
export USE_CCACHE=1
export CCACHE_EXEC=/usr/bin/ccache
EOF
ccache -M 50G >/dev/null

echo "== Sorgenti LineageOS ($BRANCH) in $TOP — molte ore, ~150-200 GB"
mkdir -p "$TOP" && cd "$TOP"
[ -d .repo ] || repo init -u https://github.com/LineageOS/android.git -b "$BRANCH" --git-lfs --no-clone-bundle --depth=1
JOBS=$(( $(nproc) < 8 ? $(nproc) : 8 ))
until repo sync -c -j"$JOBS" --no-tags --no-clone-bundle --optimized-fetch --force-sync; do
  echo "repo sync interrotto, riprovo tra 60 s (Ctrl+C per fermare; rilanciando lo script riprende)"; sleep 60
done
echo "== FATTO: sorgenti scaricati in $TOP"
du -sh "$TOP"
