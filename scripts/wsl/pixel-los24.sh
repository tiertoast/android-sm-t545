#!/bin/bash
# Scarica i pezzi Pixel di PixelOS (senza GMS) a versioni fissate:
#   vendor/pixel/{sounds,launcher,themepicker,clocks}  repository GitLab, ramo seventeen
#   Android System Intelligence: un solo APK dal repo gms-17 (Git LFS), verificato con sha256,
#   in device/samsung/gtactivexl/prebuilt-pixel/ (Android.bp nel nostro device tree).
# Si può rilanciare: scarica solo quello che manca.
set -euo pipefail
TOP=~/los24
pixel() {  # pixel <nome> <commit verificato>
  local d="$TOP/vendor/pixel/$1" url="https://gitlab.com/PixelOS-AOSP/proprietary_vendor_pixel_$1.git"
  [ -d "$d/.git" ] || git clone -q --depth 1 -b seventeen "$url" "$d"
  if [ "$(git -C "$d" rev-parse HEAD)" != "$2" ]; then
    git -C "$d" fetch -q --depth 1 origin "$2" && git -C "$d" checkout -q "$2" || { echo "ERRORE: $1 non trovo il commit $2"; exit 1; }
  fi
  echo "OK $1 @ ${2:0:12}"
}
pixel sounds      7e322bfc120005918bd6d2800f46ed31ad8c3b74
pixel launcher    67ed56a43d89158436bb249e8e5633afdfc845a0
pixel themepicker 28a194eb2eeddb8985723501a1688a9b71d3c356
pixel clocks      ac4dbf812786b6fc4dc2295a2da89e7ad0006031

# Android System Intelligence (gms-17 @ 7feb3322, oggetto LFS)
ASI_OID=e3cc000b32784ffc3ae5d106a3783c42799374a20f565869b6f11fbd6be4747b
ASI_SIZE=119865572
ASI="$TOP/device/samsung/gtactivexl/prebuilt-pixel/DevicePersonalizationAiAiPrebuiltPixel2025.apk"
mkdir -p "$(dirname "$ASI")"
if ! echo "$ASI_OID  $ASI" | sha256sum -c --status 2>/dev/null; then
  HREF=$(curl -fsS -X POST -H 'Accept: application/vnd.git-lfs+json' -H 'Content-Type: application/vnd.git-lfs+json' \
    https://gitlab.com/PixelOS-AOSP/proprietary_vendor_pixel_gms-17.git/info/lfs/objects/batch \
    -d "{\"operation\":\"download\",\"transfers\":[\"basic\"],\"objects\":[{\"oid\":\"$ASI_OID\",\"size\":$ASI_SIZE}]}" \
    | python3 -c 'import sys,json;print(json.load(sys.stdin)["objects"][0]["actions"]["download"]["href"])')
  curl -fsSL -o "$ASI.tmp" "$HREF"
  echo "$ASI_OID  $ASI.tmp" | sha256sum -c --status || { rm -f "$ASI.tmp"; echo "ERRORE: sha256 di ASI non corrisponde"; exit 1; }
  mv "$ASI.tmp" "$ASI"
fi
echo "OK ASI ${ASI_OID:0:12} ($(du -h "$ASI" | cut -f1))"
# App Google (file normali nel repo gms-17 @ 7feb3322, non LFS): nome sha256
GMS_RAW=https://gitlab.com/PixelOS-AOSP/proprietary_vendor_pixel_gms-17/-/raw/7feb3322ac4a0849f32d8b95e565e73cf6774a20/common/proprietary/product
gapp() {  # gapp <percorso nel repo> <sha256>
  local f="$(dirname "$ASI")/$(basename "$1")"
  if ! echo "$2  $f" | sha256sum -c --status 2>/dev/null; then
    curl -fsSL -o "$f.tmp" "$GMS_RAW/$1"
    echo "$2  $f.tmp" | sha256sum -c --status || { rm -f "$f.tmp"; echo "ERRORE: sha256 di $(basename "$1") non corrisponde"; exit 1; }
    mv "$f.tmp" "$f"
  fi
  echo "OK $(basename "$1" .apk)"
}
gapp app/CalculatorGooglePrebuilt_85006267/CalculatorGooglePrebuilt_85006267.apk afc22ea6b606b4c798d1a0798c881b5a93792a973b6b2342255e08efbb90c8e3
gapp priv-app/PrebuiltDeskClockGoogle_76042511/PrebuiltDeskClockGoogle_76042511.apk 71db29821f0e7276d7e23adfd634c61672fbb0ad3997735d08a6210cc7e99d5a
gapp app/CalendarGooglePrebuilt/CalendarGooglePrebuilt.apk 251af16a978bfcdcbf5e76dc5a848c253904eb9ba51bbb6462374e9f0ededce0
sha1sum "$TOP/vendor/pixel/launcher/common/proprietary/system_ext/priv-app/NexusLauncherRelease/NexusLauncherReleaseTablet.apk"
