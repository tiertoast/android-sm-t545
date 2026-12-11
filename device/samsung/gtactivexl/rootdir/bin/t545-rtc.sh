#!/vendor/bin/sh
# SPDX-License-Identifier: Apache-2.0
# SM-T545 (nostra): the PM660 RTC cannot be set from Linux and counts from 1971; without the offset the stock time_daemon
# kept, every boot starts at the build date until the network time arrives. Keep "system time - RTC" in /data/vendor/t545
# and restore it at boot (docs/a17-kernel-review.md, point 38).
F=/data/vendor/t545/rtc_offset
RTC=/sys/class/rtc/rtc0/since_epoch
VALID=1700000000	# a clock before Nov 2023 is not a real time (RTC, or nothing set yet)

case "$1" in
restore)
  [ -s $F ] || exit 0
  off=$(cat $F) rtc=$(cat $RTC) || exit 0
  t=$((rtc + off)) now=$(date +%s)
  # only forward, and only to a plausible time: never undo a time the network already set
  [ $t -gt $now ] && [ $t -gt $VALID ] && date -D %s "$t" >/dev/null
  ;;
save)
  # every 30 min while the system runs (the sleep does not wake the tablet from suspend)
  while true; do
    now=$(date +%s) rtc=$(cat $RTC)
    if [ -n "$rtc" ] && [ $now -gt $VALID ]; then
      echo $((now - rtc)) > $F.tmp && mv $F.tmp $F
    fi
    sleep 1800
  done
  ;;
esac
