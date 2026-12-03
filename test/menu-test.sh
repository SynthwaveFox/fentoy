#!/usr/bin/env bash
# Headless boot of a fentoy image; prints the serial console with ANSI stripped.
# usage: test/menu-test.sh <image> [seconds] [local.cfg contents]
set -euo pipefail
img="$1"; secs="${2:-60}"; localcfg="${3:-}"
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
cp --sparse=always "$img" "$work/disk.img"
# Serial tests read the console, so force the text menu.
localcfg="set fb_textmode=1
$localcfg"
if [[ -n "$localcfg" ]]; then
    start=$(sfdisk -d "$work/disk.img" | awk -F'[=,]' '/start=/{gsub(/ /,"");print $2; exit}')
    printf '%s\n' "$localcfg" > "$work/local.cfg"
    MTOOLS_SKIP_CHECK=1 mcopy -o -i "$work/disk.img@@$((start*512))" "$work/local.cfg" ::/fentoy/local.cfg
fi
code=/usr/share/OVMF/OVMF_CODE_4M.fd; [[ -f $code ]] || code=/usr/share/edk2/x64/OVMF_CODE.4m.fd
cp "${code/CODE/VARS}" "$work/vars.fd"
timeout "$secs" qemu-system-x86_64 -accel tcg -machine q35 -m 1G -display none \
    -serial file:"$work/serial.log" \
    -drive if=pflash,format=raw,readonly=on,file="$code" \
    -drive if=pflash,format=raw,file="$work/vars.fd" \
    -drive if=none,id=stick,format=raw,file="$work/disk.img" \
    -device qemu-xhci -device usb-storage,drive=stick,bootindex=0 || true
sed 's/\x1b\[[0-9;?]*[a-zA-Z]//g; s/\x1b\[=3h//g' "$work/serial.log" | tr '\r' '\n' | tr -s ' ' | grep -v '^\s*$'
