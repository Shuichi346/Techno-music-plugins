#!/bin/bash
set -euo pipefail

source_svg=$1
icon=$2
iconset=${icon%.icns}.iconset
mkdir -p "$iconset"

# Render the vector at each size to keep the edges crisp in Finder and the Dock.
for size in 16 32 128 256 512; do
    base="$iconset/icon_${size}x${size}"
    /usr/bin/sips -s format png -Z "$size" "$source_svg" --out "$base.png" >/dev/null
    /usr/bin/sips -s format png -Z "$((size * 2))" "$source_svg" --out "$base@2x.png" >/dev/null
done
/usr/bin/iconutil -c icns "$iconset" -o "$icon"
