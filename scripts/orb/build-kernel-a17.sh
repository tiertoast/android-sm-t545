#!/bin/bash
# Compila il kernel mainline 6.19 del port A17 (klarnet2009/linux-sm-t545) e i 18 moduli out-of-tree
# nella VM OrbStack. Uso (dal Mac):
#   orb -m t545-build bash "<repo>/scripts/orb/build-kernel-a17.sh" "<repo>" [debug-wifi]
set -euo pipefail
REPO="$1"; MODE="${2:-}"
SRC="$REPO/kernel/src/linux-sm-t545"          # clone di klarnet2009/linux-sm-t545 sul Mac
W=~/t545/a17; L=$W/linux; OUT="$REPO/kernel/out/a17"
mkdir -p "$W" "$OUT"
# Kbuild non accetta spazi nei percorsi (M=...): copia dei moduli in un percorso senza spazi
rm -rf "$W/modules"; cp -r "$SRC/kernel/modules" "$W/modules"
# patch nostre ai moduli out-of-tree (kernel/patches-t545/modules, percorsi relativi a kernel/modules)
for p in "$REPO"/kernel/patches-t545/modules/*.patch; do [ -e "$p" ] && patch -s -d "$W/modules" -p1 < "$p" && echo "patch nostra (moduli): $(basename "$p")"; done
[ -d "$L" ] || git clone -q --depth 1 --branch sdm670-v6.19.10 https://gitlab.com/sdm670-mainline/linux.git "$L"
cd "$L"
git cat-file -e f82d19cf0dc95063d6f7fb557099cd6fa6eadcd0 || { echo "base kernel inattesa"; exit 1; }
# Patch applicate senza commit (come la release: versione "-gf82d19cf0dc9-dirty", stessa vermagic dei moduli vendor)
git reset -q --hard f82d19cf0dc95063d6f7fb557099cd6fa6eadcd0; git clean -qfd
for p in "$SRC"/kernel/patches/00{01..24}-*.patch; do git apply "$p"; done
# patch nostre (kernel/patches-t545 del repo), dopo quelle di klarnet2009
for p in "$REPO"/kernel/patches-t545/*.patch; do [ -e "$p" ] && git apply "$p" && echo "patch nostra: $(basename "$p")"; done
cp "$SRC/kernel/config/t545.config" .config
# opzioni nostre (docs/a17-kernel-review.md punti 7-8): spegnimento forzato dopo 5 s se quello ordinato per temperatura
# critica si blocca; copia utente/kernel controllata e memoria azzerata all'allocazione, come i kernel GKI di Android
scripts/config --set-val THERMAL_EMERGENCY_POWEROFF_DELAY_MS 5000
# HARDENED_USERCOPY + INIT_ON_ALLOC_DEFAULT_ON: il kernel #15 con entrambe non ha avviato (11/12/2026, crash ADSP a 7,7 s
# poi reset); solo con T545_HARDENING=1 finché non si capisce quale delle due e perché
[ "${T545_HARDENING:-0}" = 1 ] && scripts/config -e HARDENED_USERCOPY -e INIT_ON_ALLOC_DEFAULT_ON
if [ "$MODE" = debug-wifi ]; then
  # solo debugfs di ath10k. NON togliere IKCONFIG: Android 17 (VINTF) blocca system_server senza /proc/config.gz
  scripts/config -e ATH10K_DEBUGFS ${EXTRA_CFG:-}
fi
export ARCH=arm64 LLVM=-18
make olddefconfig >/dev/null
make -j"$(nproc)" Image modules qcom/sdm670-samsung-gtactivexl.dtb 2>&1 | { grep -E ' error|Image' || true; } | tail -20
for mod in venus pn547-t545 t545-icp t545-bootcount t545-qseecom t545-goodix-fp ipa-rmnet/ipa ipa-rmnet/rmnet q6voice; do
  make -C "$L" M="$W/modules/$mod" KBUILD_MODPOST_WARN=1 -j"$(nproc)" modules > "$W/mod-${mod//\//_}.log" 2>&1 \
    || echo "ERRORE modulo $mod (vedi $W/mod-${mod//\//_}.log)"
done
cp arch/arm64/boot/Image "$OUT/Image"; cp .config "$OUT/config"
find "$W/modules" -name '*.ko' -exec cp {} "$OUT/" \;
{ strings "$OUT/Image" | grep -m1 'Linux version' || true; } | tee "$OUT/version.txt"
echo "moduli: $(ls "$OUT"/*.ko 2>/dev/null | wc -l)/18"
