#!/bin/sh
# Redraws brand/bloodyterm.icns and the 256 px PNG from the two SVGs. macOS with Xcode only; run it after editing them.
# The small drawing has fewer drips, so it still reads at 16 and 32 pixels.
set -eu
brand=$(cd "$(dirname "$0")/../brand" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
swiftc -O "$(dirname "$0")/icon.swift" -o "$tmp/draw"
set=$tmp/bloodyterm.iconset
mkdir "$set"
"$tmp/draw" "$brand/bloodyterm-icon-small.svg" "$set/icon_16x16.png" 16
"$tmp/draw" "$brand/bloodyterm-icon-small.svg" "$set/icon_16x16@2x.png" 32
"$tmp/draw" "$brand/bloodyterm-icon-small.svg" "$set/icon_32x32.png" 32
"$tmp/draw" "$brand/bloodyterm-icon.svg" "$set/icon_32x32@2x.png" 64
for n in 128 256 512; do
    "$tmp/draw" "$brand/bloodyterm-icon.svg" "$set/icon_${n}x${n}.png" $n
    "$tmp/draw" "$brand/bloodyterm-icon.svg" "$set/icon_${n}x${n}@2x.png" $((n * 2))
done
iconutil -c icns "$set" -o "$brand/bloodyterm.icns"
"$tmp/draw" "$brand/bloodyterm-icon.svg" "$tmp/48.png" 48
python3 - "$brand/bloodyterm.ico" "$set/icon_16x16.png" "$set/icon_32x32.png" "$tmp/48.png" "$set/icon_32x32@2x.png" "$set/icon_128x128.png" "$set/icon_256x256.png" <<'P'
import struct, sys
pngs = [open(p, 'rb').read() for p in sys.argv[2:]]
head, at = struct.pack('<HHH', 0, 1, len(pngs)), 6 + 16 * len(pngs)
for p in pngs:
    n = struct.unpack('>I', p[16:20])[0] % 256
    head += struct.pack('<BBBBHHII', n, n, 0, 0, 1, 32, len(p), at)
    at += len(p)
open(sys.argv[1], 'wb').write(head + b''.join(pngs))
P
cp "$set/icon_256x256.png" "$brand/bloodyterm-icon-256.png"
