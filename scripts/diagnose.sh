#!/bin/bash
# diagnose.sh: NON-destructive audit of a Samsung SM-T545 via ADB (macOS / Linux).
#
# Runs READ commands only: getprop, cat, ls, dumpsys, pm list, lshal.
# Doesn't reboot, doesn't write partitions, installs nothing, doesn't need root.
#
# Usage:  scripts/diagnose.sh [-s ADB_SERIAL]
# Output: diagnostics/<date>/   (raw, git-ignored)
#         diagnostics/summary-<date>.md  (redacted summary, safe to commit)
#
# Works with macOS /bin/bash 3.2.

set -u
ADB=(adb)
if [ "${1:-}" = "-s" ] && [ -n "${2:-}" ]; then ADB=(adb -s "$2"); fi

command -v adb >/dev/null || { echo "adb not found: brew install --cask android-platform-tools"; exit 1; }

state=$("${ADB[@]}" get-state 2>/dev/null || true)
if [ "$state" != "device" ]; then
  if adb devices | grep -q 'unauthorized'; then
    echo "Tablet connected but NOT authorized: unlock the tablet screen and accept"
    echo "'Allow USB debugging?' (tick 'Always allow from this computer'), then run again."
    exit 1
  fi
  echo "No device in 'device' state (state: ${state:-missing})."
  echo "On the tablet: Settings > About > Build number x7, then Developer options > USB debugging,"
  echo "connect the cable and accept the RSA key. Then: adb devices -l"
  exit 1
fi

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TS=$(date +%Y%m%d-%H%M%S)
OUT="$ROOT/diagnostics/$TS"
mkdir -p "$OUT"
LOG="$OUT/_commands.log"

# run <file> <shell command on the device>
run() {
  local f="$1"; shift
  echo "\$ $*" >> "$LOG"
  "${ADB[@]}" exec-out "$@" > "$OUT/$f" 2> "$OUT/$f.err" || true
  [ -s "$OUT/$f.err" ] || rm -f "$OUT/$f.err"
  printf '  %-34s %6s lines\n' "$f" "$(wc -l < "$OUT/$f" | tr -d ' ')"
}
prop() { grep -E "^\[$1\]" "$OUT/getprop.txt" 2>/dev/null | head -1 | sed -E 's/^\[[^]]*\]: \[(.*)\]$/\1/'; }

echo "== Collecting into $OUT"
"${ADB[@]}" devices -l > "$OUT/adb-devices.txt"

echo "-- Properties and build"
run getprop.txt                 getprop
run build.prop.system.txt       sh -c 'cat /system/build.prop 2>/dev/null || cat /system/system/build.prop'
run build.prop.vendor.txt       cat /vendor/build.prop
run build.prop.odm.txt          sh -c 'cat /odm/etc/build.prop /odm/build.prop 2>/dev/null'

echo "-- Kernel and SoC"
run uname.txt                   uname -a
run proc-version.txt            cat /proc/version
run cmdline.txt                 cat /proc/cmdline
run cpuinfo.txt                 cat /proc/cpuinfo
run meminfo.txt                 cat /proc/meminfo
run soc.txt                     sh -c 'for f in /sys/devices/soc0/*; do [ -f "$f" ] && echo "$(basename $f): $(cat $f 2>/dev/null)"; done'
run kernel-config.gz.b64        sh -c 'base64 /proc/config.gz 2>/dev/null'
run filesystems.txt             cat /proc/filesystems
run modules.txt                 sh -c 'cat /proc/modules 2>/dev/null; ls -la /vendor/lib/modules 2>/dev/null'
run dmesg.txt                   sh -c 'dmesg 2>&1 | tail -n 3000'

echo "-- Partitions and mounts"
run by-name.txt                 sh -c 'ls -l /dev/block/by-name/ 2>/dev/null || ls -l /dev/block/bootdevice/by-name/'
run partitions.txt              cat /proc/partitions
run mounts.txt                  cat /proc/mounts
run df.txt                      df -h
run fstab.txt                   sh -c 'for f in /vendor/etc/fstab.* /odm/etc/fstab.* /fstab.*; do [ -f "$f" ] && { echo "### $f"; cat "$f"; }; done'
run super-check.txt             sh -c 'ls -l /dev/block/by-name/super /dev/block/mapper 2>&1'

echo "-- Treble / VINTF / VNDK"
run vintf-vendor-manifest.xml   sh -c 'cat /vendor/etc/vintf/manifest.xml 2>/dev/null || cat /vendor/manifest.xml'
run vintf-vendor-manifest-fragments.txt sh -c 'ls -la /vendor/etc/vintf/manifest/ 2>/dev/null; for f in /vendor/etc/vintf/manifest/*.xml; do [ -f "$f" ] && { echo "### $f"; cat "$f"; }; done'
run vintf-vendor-compat-matrix.xml sh -c 'cat /vendor/etc/vintf/compatibility_matrix.xml 2>/dev/null || cat /vendor/compatibility_matrix.xml'
run vintf-system-manifest.xml   sh -c 'cat /system/etc/vintf/manifest.xml 2>/dev/null || cat /system/manifest.xml'
run vintf-odm.txt               sh -c 'ls -laR /odm/etc/vintf 2>/dev/null; cat /odm/etc/vintf/manifest.xml 2>/dev/null'
run lshal.txt                   sh -c 'lshal 2>&1 || true'
run service-list.txt            sh -c 'service list 2>&1'
run vndk-libs.txt               sh -c 'ls /system/lib64/ | grep -i vndk; ls -d /system/lib64/vndk* /apex/com.android.vndk* 2>/dev/null; ls /vendor/lib64/hw/ 2>/dev/null'
run linkerconfig.txt            sh -c 'cat /system/etc/ld.config*.txt 2>/dev/null | head -n 200'

echo "-- SELinux and security"
run selinux.txt                 sh -c 'getenforce; cat /sys/fs/selinux/policyvers 2>/dev/null; ls -la /vendor/etc/selinux/ 2>/dev/null; cat /vendor/etc/selinux/plat_sepolicy_vers.txt 2>/dev/null'
run avb.txt                     sh -c 'getprop | grep -iE "verifiedboot|vbmeta|avb|flash.locked|warranty|knox|veritymode|secure"'

echo "-- Hardware and services"
run features.txt                pm list features
run packages-system.txt         pm list packages -s -f
run input-devices.txt           cat /proc/bus/input/devices
run display.txt                 sh -c 'dumpsys display | head -n 80; wm size; wm density'
run battery.txt                 dumpsys battery
run sensors.txt                 sh -c 'dumpsys sensorservice | head -n 120'
run wifi.txt                    sh -c 'dumpsys wifi | head -n 60'
run gpu.txt                     sh -c 'dumpsys SurfaceFlinger | grep -iE "GLES|Vulkan|EGL" | head -n 20; ls /vendor/lib64/egl 2>/dev/null'
run firmware-dirs.txt           sh -c 'ls -la /vendor/firmware /vendor/firmware_mnt/image /vendor/firmware-modem/image 2>/dev/null | head -n 200'
run usb.txt                     sh -c 'getprop | grep -i usb'

# ---- Identifier redaction (applied to all raw files) ----
echo "-- Redacting personal identifiers"
SERIAL=$("${ADB[@]}" get-serialno 2>/dev/null)
for f in "$OUT"/*; do
  [ -f "$f" ] || continue
  case "$f" in *.b64) continue;; esac
  sed -i '' -E \
    -e 's/([Ss]erial[A-Za-z_.]*\]: \[)[^]]*/\1REDACTED/g' \
    -e 's/(imei[A-Za-z_.]*\]: \[)[^]]*/\1REDACTED/g' \
    -e 's/([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}/xx:xx:xx:xx:xx:xx/g' \
    "$f" 2>/dev/null || sed -i -E \
    -e 's/([Ss]erial[A-Za-z_.]*\]: \[)[^]]*/\1REDACTED/g' \
    -e 's/([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}/xx:xx:xx:xx:xx:xx/g' "$f"
  [ -n "$SERIAL" ] && { sed -i '' "s/$SERIAL/REDACTED_SERIAL/g" "$f" 2>/dev/null || sed -i "s/$SERIAL/REDACTED_SERIAL/g" "$f"; }
done
[ -s "$OUT/kernel-config.gz.b64" ] && base64 -D -i "$OUT/kernel-config.gz.b64" 2>/dev/null | gunzip > "$OUT/kernel.config" 2>/dev/null

# ---- Summary ----
SUM="$ROOT/diagnostics/summary-$TS.md"
has_part() { grep -qE "[ /]$1 ->" "$OUT/by-name.txt" && echo "yes" || echo "no"; }
{
  echo "# SM-T545 diagnostics: $TS"
  echo
  echo "| Item | Value |"
  echo "|---|---|"
  for p in ro.product.model ro.product.device ro.product.vendor.device ro.build.fingerprint \
           ro.build.version.release ro.build.version.sdk ro.build.version.security_patch \
           ro.product.first_api_level ro.bootloader ro.build.PDA ro.csc.sales_code ro.board.platform \
           ro.hardware ro.treble.enabled ro.vndk.version ro.vndk.lite ro.build.system_root_image \
           ro.boot.dynamic_partitions ro.boot.slot_suffix ro.build.ab_update \
           ro.boot.verifiedbootstate ro.boot.flash.locked ro.boot.veritymode ro.boot.warranty_bit \
           ro.boot.selinux ro.product.cpu.abilist ro.crypto.type ro.crypto.state \
           ro.vendor.build.fingerprint ro.vendor.build.version.sdk ro.vendor.build.security_patch; do
    echo "| \`$p\` | \`$(prop "$p")\` |"
  done
  echo "| SELinux | \`$(head -1 "$OUT/selinux.txt")\` |"
  echo "| Kernel | \`$(cat "$OUT/uname.txt" | tr -d '\r')\` |"
  echo "| /proc/config.gz | $([ -s "$OUT/kernel.config" ] && echo available || echo missing) |"
  echo "| super partition | $(has_part super) |"
  echo "| vendor partition | $(has_part vendor) |"
  echo "| odm partition | $(has_part odm) |"
  echo "| dtbo partition | $(has_part dtbo) |"
  echo "| vbmeta partition | $(has_part vbmeta) |"
  echo "| recovery partition | $(has_part recovery) |"
  echo "| Total RAM | \`$(grep MemTotal "$OUT/meminfo.txt" | awk '{print $2" "$3}')\` |"
  echo
  echo "## Partitions (by-name)"
  echo '```'
  sed -E 's/.* ([^ ]+) -> (.*)/\1 -> \2/' "$OUT/by-name.txt" | sort
  echo '```'
  echo
  echo "## HALs declared by the vendor (VINTF manifest)"
  echo '```'
  grep -hoE '<name>[^<]+</name>' "$OUT/vintf-vendor-manifest.xml" "$OUT/vintf-vendor-manifest-fragments.txt" 2>/dev/null | sed -E 's/<\/?name>//g' | sort -u
  echo '```'
  echo
  echo "_Raw files (not committed): \`diagnostics/$TS/\`_"
} > "$SUM"

echo
echo "== Done. Summary: $SUM"
echo "   Raw:       $OUT  (never publish: git-ignored)"
