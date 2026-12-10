#!/bin/bash
# DTB scheda della release A17 + proprietà USB nostre (come il DT Samsung): FIFO TX ridimensionate, LPM USB2 spento.
# Uso (nella VM, serve device-tree-compiler):  bash a17-dtb-usb.sh <release.dtb> <out.dtb>
set -euo pipefail
N=/soc@0/usb@a6f8800/dwc3@a600000
cp "$1" "$2"
fdtput -t x "$2" "$N" tx-fifo-resize
fdtput -t x "$2" "$N" snps,usb2-gadget-lpm-disable
fdtget -p "$2" "$N" | grep -E 'tx-fifo-resize|lpm-disable'
