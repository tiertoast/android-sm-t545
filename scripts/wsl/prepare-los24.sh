#!/bin/bash
# Prepara l'albero LineageOS 24 (già scaricato con setup-los24.sh) per la build SM-T545 Android 17:
# device tree e patch di klarnet2009, file vendor (tar dal Mac), MindTheGapps. Si può rilanciare.
# Uso, dentro Ubuntu in WSL:   bash prepare-los24.sh <percorso>/vendor-gtactivexl.tar.gz
set -euo pipefail

TOP=~/los24
VTAR="${1:?indica il file vendor-gtactivexl.tar.gz}"
PORT=~/t545/linux-sm-t545
PORT_COMMIT=f2c65235a45a54496d0a46cb9eff023ccadb9883   # commit verificato (A17N52R, 2026-12-03)
GAPPS_BRANCH=cinnamonbun                              # MindTheGapps Android 17

[ -d "$TOP/.repo" ] && [ -f "$TOP/build/envsetup.sh" ] || { echo "Sorgenti non pronti: finisci prima setup-los24.sh"; exit 1; }

echo "== Sorgenti del port (klarnet2009/linux-sm-t545 @ ${PORT_COMMIT:0:12})"
mkdir -p ~/t545
[ -d "$PORT" ] || git clone -q https://github.com/klarnet2009/linux-sm-t545.git "$PORT"
git -C "$PORT" fetch -q origin && git -C "$PORT" checkout -q "$PORT_COMMIT"
A17="$PORT/android/a17"

echo "== Device tree -> device/samsung/gtactivexl"
mkdir -p "$TOP/device/samsung"
rsync -a --delete "$A17/device/samsung/gtactivexl/" "$TOP/device/samsung/gtactivexl/"
# chiave adb dell'autore: non la vogliamo nella nostra build
rm -f "$TOP/device/samsung/gtactivexl/rootdir/etc/adb_keys"
# modifiche nostre al device tree (device/samsung/gtactivexl del nostro repo), copiate sopra quello di klarnet2009
NOSTRO="$(cd "$(dirname "$0")" && pwd)/device/samsung/gtactivexl"
[ -d "$NOSTRO" ] && rsync -a --exclude patches-nostre "$NOSTRO/" "$TOP/device/samsung/gtactivexl/" && echo "  + device tree nostro: $(find "$NOSTRO" -type f | wc -l) file"
grep -q 't545-nostro.mk' "$TOP/device/samsung/gtactivexl/lineage_gtactivexl.mk" || \
  printf '\n# Modifiche nostre\n$(call inherit-product, device/samsung/gtactivexl/t545-nostro.mk)\n' \
    >> "$TOP/device/samsung/gtactivexl/lineage_gtactivexl.mk"
# app Google
# Revisione kernel 11/12/2026 (docs/a17-kernel-review.md), modifiche ai file di klarnet2009 senza copiarli:
DT="$TOP/device/samsung/gtactivexl"
#  - SELinux del servizio t545-rtc (punto 38)
grep -q 'sepolicy-nostro' "$DT/BoardConfig.mk" || \
  printf '\n# Modifiche nostre\nBOARD_VENDOR_SEPOLICY_DIRS += $(DEVICE_PATH)/sepolicy-nostro\n' >> "$DT/BoardConfig.mk"
#  - /data senza fsync_mode=nobarrier (punto 24): fsync svuota davvero la cache dell'eMMC
sed -i 's/,fsync_mode=nobarrier//' "$DT/rootdir/etc/fstab.qcom"
#  - noise gate hardware degli amplificatori come stock: select 0x3F, delay 2, threshold 6 (punto 36)
grep -q 'HW Noise Gate' "$DT/rootdir/bin/t545-setup.sh" || \
  sed -i '/\$M "SpkR Analog PCM Volume" 14/a\  for a in SpkL SpkR; do $M "$a HW Noise Gate Enable" 63; $M "$a HW Noise Gate Delay" 2; $M "$a HW Noise Gate Threshold" 6; done' \
    "$DT/rootdir/bin/t545-setup.sh"
echo "  revisione kernel: sepolicy-nostro $(grep -c sepolicy-nostro "$DT/BoardConfig.mk"), nobarrier $(grep -c nobarrier "$DT/rootdir/etc/fstab.qcom") (deve essere 0), noise gate $(grep -c 'HW Noise Gate' "$DT/rootdir/bin/t545-setup.sh")"
grep -q 'vendor/gapps' "$TOP/device/samsung/gtactivexl/lineage_gtactivexl.mk" || \
  printf '\n# MindTheGapps (Android 17)\n$(call inherit-product, vendor/gapps/arm64/arm64-vendor.mk)\n' \
    >> "$TOP/device/samsung/gtactivexl/lineage_gtactivexl.mk"

# App "Aggiornamenti" di LineageOS (org.lineageos.updater): build non ufficiale, nessun server OTA, aggiorniamo con Odin.
# Tolta dalla lista dei pacchetti di vendor/lineage (riga " Updater \" o "PRODUCT_PACKAGES += Updater"); idempotente.
for f in "$TOP"/vendor/lineage/config/*.mk; do
  grep -qE '^\s*(PRODUCT_PACKAGES \+= )?Updater(\s*\\)?\s*$' "$f" || continue
  sed -E -i -e 's/^(\s*)Updater(\s*\\)\s*$/\1\\/' -e 's/^(\s*)Updater\s*$/\1/' -e 's/^(\s*)PRODUCT_PACKAGES \+= Updater\s*$/\1# PRODUCT_PACKAGES += Updater (tolto: build t545)/' "$f"
  echo "  - Updater tolto da ${f#$TOP/}"
done
echo "  Updater rimasto nei pacchetti di vendor/lineage: $(grep -hcE '^\s*(PRODUCT_PACKAGES \+= )?Updater(\s*\\)?\s*$' "$TOP"/vendor/lineage/config/*.mk | awk '{s+=$1} END {print s+0}') (deve essere 0)"
echo "== File vendor (blob + nostri moduli kernel) -> vendor/samsung/gtactivexl"
rm -rf "$TOP/vendor/samsung/gtactivexl"; mkdir -p "$TOP/vendor/samsung/gtactivexl"
tar -xzf "$VTAR" -C "$TOP/vendor/samsung/gtactivexl"
find "$TOP/vendor/samsung/gtactivexl" -type f | wc -l

echo "== MindTheGapps ($GAPPS_BRANCH) -> vendor/gapps"
[ -d "$TOP/vendor/gapps/.git" ] || git clone -q --depth 1 -b "$GAPPS_BRANCH" https://github.com/MindTheGapps/vendor_gapps.git "$TOP/vendor/gapps"
git -C "$TOP/vendor/gapps" log --oneline -1

echo "== Stile Pixel da PixelOS (niente GMS) -> vendor/pixel + ASI"
bash "$(cd "$(dirname "$0")" && pwd)/pixel-los24.sh"

echo "== Patch ai repository LineageOS"
apply() {  # apply <repo relativo> <file patch>  -> applica solo se pulita, altrimenti segnala
  local repo="$TOP/$1" p="$2"
  if git -C "$repo" apply --check --reverse "$p" 2>/dev/null; then echo "  già applicata: $1 $(basename "$p")"; return; fi
  if git -C "$repo" apply --check "$p" 2>/dev/null; then git -C "$repo" apply "$p"; echo "  OK: $1 $(basename "$p")"
  else echo "  NON APPLICABILE: $1 $(basename "$p")"; fi
}
P="$A17/patches"
apply external/v4l2_codec2   "$P/external_v4l2_codec2/external_v4l2_codec2-a17n52r.diff"
cp "$P"/external_v4l2_codec2/service/* "$TOP/external/v4l2_codec2/service/"
for f in "$P"/external_drm_hwcomposer/*; do apply external/drm_hwcomposer "$f"; done
# minigbm: il diff "full" è cumulativo; gli altri si applicano solo se non già inclusi
for f in 0002-external_minigbm-full-t545.diff 0004-minigbm-msm-p010-support.diff 0002-external_minigbm-linear-nv12-ubwc-guard.diff; do
  apply external/minigbm "$P/external_minigbm/$f"; done
for f in "$P"/hardware_interfaces/*;        do apply hardware/interfaces         "$f"; done
for f in "$P"/packages_modules_Bluetooth/*; do apply packages/modules/Bluetooth  "$f"; done
for f in "$P"/frameworks_base/*;            do apply frameworks/base             "$f"; done
for f in "$P"/system_core/*;                do apply system/core                 "$f"; done
for f in "$P"/frameworks_av/*;              do apply frameworks/av               "$f"; done
for f in "$P"/packages_modules_Wifi/*;      do apply packages/modules/Wifi       "$f"; done
# patch nostre (device/samsung/gtactivexl/patches-nostre del nostro repo)
#  - frameworks/base: identità Pixel per Play services, come PixelOS (meteo in At a Glance)
for f in "$NOSTRO"/patches-nostre/frameworks_base/*; do apply frameworks/base "$f"; done

echo "== FATTO. Controlla sopra che non ci siano righe 'NON APPLICABILE', poi: bash build-los24.sh"
