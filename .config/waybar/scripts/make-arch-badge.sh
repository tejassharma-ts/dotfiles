#!/usr/bin/env bash
# Draws the Arch hexagon shown in the middle of the bar.
# Only needed after changing the colours/size below; then reload waybar.
set -euo pipefail

from="#f6c177" to="#f6c177"             # hexagon colour (rose pine gold); two colours make a gradient
logo="#191724"
svg=/usr/share/pixmaps/archlinux-logo.svg   # from the filesystem package
out="$(dirname "$(readlink -f "$0")")/../arch-badge.png"

# 78x42 px = 39x21 at scale 2, drawn at 4x for smooth edges
size=312x168
hex="6,84 75,6 237,6 306,84 237,162 75,162"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT

# White logo on black, without the tiny "TM" paths
sed -e '/m235\.17/d' -e '/m239\.14/d' -e 's/#1793d1/#ffffff/' "$svg" > "$t/logo.svg"
rsvg-convert -h 800 -b black "$t/logo.svg" -o "$t/logo-big.png"
magick "$t/logo-big.png" -trim +repage -resize x114 "$t/logo.png"
magick -size $size xc:black "$t/logo.png" -gravity center -composite \
  -alpha off "$t/mask.png"
magick -size $size xc:black -fill none -stroke white -strokewidth 10 -draw "polygon $hex" "$t/line.png"
magick -size $size xc:black -fill white -draw "polygon $hex" "$t/line.png" -compose Lighten -composite "$t/shape.png"
magick -size $size -define gradient:angle=115 gradient:"$from"-"$to" "$t/grad.png"
magick -size $size xc:"$logo" "$t/mask.png" -alpha off -compose CopyOpacity -composite "$t/fg.png"
magick "$t/grad.png" "$t/fg.png" -compose Over -composite "$t/flat.png"
magick "$t/flat.png" "$t/shape.png" -alpha off -compose CopyOpacity -composite -resize 78x42! "$out"
