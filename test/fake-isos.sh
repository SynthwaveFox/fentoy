#!/usr/bin/env bash
# Build tiny fake ISOs that exercise each detection path in grub/lib.cfg.
# usage: test/fake-isos.sh <outdir>      (needs xorriso)
set -euo pipefail
out="${1:?outdir}"; mkdir -p "$out"
src="$(mktemp -d)"; trap 'rm -rf "$src"' EXIT
mk() { xorriso -as mkisofs -quiet -R -J -V "$1" -o "$out/$2" "$src/$2.d" 2>/dev/null; }

mkdir -p "$src/loopcfg.iso.d/boot/grub"
cat > "$src/loopcfg.iso.d/boot/grub/loopback.cfg" <<'C'
echo "LOOPCFG-OK iso_path=$iso_path root=$root"
C
mkdir -p "$src/archiso.iso.d/arch/boot/x86_64"
echo k > "$src/archiso.iso.d/arch/boot/x86_64/vmlinuz-linux"
echo i > "$src/archiso.iso.d/arch/boot/x86_64/initramfs-linux.img"
mkdir -p "$src/casper.iso.d/casper";  echo k > "$src/casper.iso.d/casper/vmlinuz"; echo i > "$src/casper.iso.d/casper/initrd"
mkdir -p "$src/live.iso.d/live";      echo k > "$src/live.iso.d/live/vmlinuz";     echo i > "$src/live.iso.d/live/initrd.img"
mkdir -p "$src/windows.iso.d/sources"; echo w > "$src/windows.iso.d/sources/boot.wim"
mkdir -p "$src/unknown.iso.d";        echo x > "$src/unknown.iso.d/readme.txt"

for n in loopcfg archiso casper live windows unknown; do mk "FAKE_${n^^}" "$n.iso"; done
ls -1 "$out"
