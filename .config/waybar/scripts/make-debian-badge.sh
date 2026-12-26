#!/usr/bin/env bash
# Draws the Debian hexagon shown in the middle of the bar.
# Only needed after changing the colours/size below; then reload waybar.
set -euo pipefail

from="#eb6f92" to="#c4a7e7"             # hexagon gradient (love -> iris)
swirl="#191724"
font="$HOME/.local/share/fonts/JetBrainsMonoNerd/JetBrainsMonoNerdFont-Regular.ttf"
out="$(dirname "$(readlink -f "$0")")/../debian-badge.png"

# 78x42 px = 39x21 at scale 2, drawn at 4x for smooth edges
size=312x168
hex="6,84 75,6 237,6 306,84 237,162 75,162"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT

magick -background black -fill white -font "$font" -pointsize 900 label:$'\uf306' \
  -trim +repage -resize x114 "$t/swirl.png"
magick -size $size xc:black "$t/swirl.png" -gravity center -composite \
  -morphology Dilate Disk:2 -alpha off "$t/mask.png"
magick -size $size xc:black -fill none -stroke white -strokewidth 10 -draw "polygon $hex" "$t/line.png"
magick -size $size xc:black -fill white -draw "polygon $hex" "$t/line.png" -compose Lighten -composite "$t/shape.png"
magick -size $size -define gradient:angle=115 gradient:"$from"-"$to" "$t/grad.png"
magick -size $size xc:"$swirl" "$t/mask.png" -alpha off -compose CopyOpacity -composite "$t/fg.png"
magick "$t/grad.png" "$t/fg.png" -compose Over -composite "$t/flat.png"
magick "$t/flat.png" "$t/shape.png" -alpha off -compose CopyOpacity -composite -resize 78x42! "$out"
