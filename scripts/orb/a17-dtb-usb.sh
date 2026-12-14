#!/bin/bash
# Historical A17 board DTB + extra USB properties (like the Samsung DT): resized TX FIFOs, USB2 LPM off.
# WARNING: this DTB does NOT boot (the stage-1 stub patches the DTB at fixed offsets), see docs/a17-status.md.
# Usage (in the VM, needs device-tree-compiler):  bash a17-dtb-usb.sh <input.dtb> <out.dtb>
set -euo pipefail
N=/soc@0/usb@a6f8800/dwc3@a600000
cp "$1" "$2"
fdtput -t x "$2" "$N" tx-fifo-resize
fdtput -t x "$2" "$N" snps,usb2-gadget-lpm-disable
fdtget -p "$2" "$N" | grep -E 'tx-fifo-resize|lpm-disable'
