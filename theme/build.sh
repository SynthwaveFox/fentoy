#!/usr/bin/env bash
# Build the theme's fonts and PNGs from source into an output folder.
# usage: theme/build.sh <outdir>
# Font: $FENTOY_FONT / $FENTOY_FONT_BOLD, else fontconfig's "monospace".
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
out="${1:?outdir}"; mkdir -p "$out"

font="${FENTOY_FONT:-$(fc-match monospace -f '%{file}' 2>/dev/null || true)}"
bold="${FENTOY_FONT_BOLD:-$(fc-match monospace:bold -f '%{file}' 2>/dev/null || true)}"
[[ -f "$font" ]] || { echo "theme: no monospace TTF found; set FENTOY_FONT" >&2; exit 1; }
[[ -f "$bold" ]] || bold="$font"

# ASCII + Latin-1 + arrows + box drawing keeps the fonts small and fast to load.
range="0x20-0x7E,0xA0-0xFF,0x2190-0x21FF,0x2500-0x259F"
# grub-mkfont warns about OpenType features it ignores; GRUB only needs the glyphs.
mk() { grub-mkfont -n "Fox Mono" -r "$range" -s "$2" -o "$out/$3" "$1" 2> >(grep -v 'unsupported font feature' >&2); }
mk "$font" 16 regular16.pf2
mk "$font" 24 regular24.pf2
mk "$bold" 24 bold24.pf2
mk "$bold" 36 bold36.pf2

# Solid-color PNGs, written with the stdlib only.
python3 - "$out" <<'PY'
import struct, sys, zlib, os
out = sys.argv[1]
def png(name, rgb, w=1, h=1):
    raw = b"".join(b"\x00" + bytes(rgb) * w for _ in range(h))
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    data = (b"\x89PNG\r\n\x1a\n"
            + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw))
            + chunk(b"IEND", b""))
    open(os.path.join(out, name), "wb").write(data)
orange = (0xff, 0x8a, 0x00)
png("rule.png", orange)
png("sel_c.png", orange)

PY

cp "$here/theme.txt" "$out/theme.txt"
