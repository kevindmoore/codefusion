#!/bin/sh
# Builds the launch-screen images from the app icon.
#
# The icon is an opaque rounded tile with light corners, so using it as the
# splash showed the tile's edges and corners against the splash color (and
# Android 12 cut it into a circle). This keeps the logo and fades the tile's
# inside out to the splash color along an oval, so no edge shows.
#
# Needs ImageMagick (`brew install imagemagick`). Then run
# `dart run flutter_native_splash:create` to regenerate the native screens.
#
# Usage: tool/make_splash.sh   (from the project root)
set -eu

SRC=assets/icon/app_icon.png
OUT=assets/splash
BG='#060B24' # flutter_native_splash `color` in pubspec.yaml
WORK=$(mktemp -d)
trap 'rm -r "$WORK"' EXIT

mkdir -p "$OUT"
size=$(magick identify -format '%w' "$SRC")

# Oval around the logo, softened so it fades into the background.
magick -size "${size}x${size}" xc:black -fill white \
  -draw "ellipse $((size * 620 / 1254)),$((size * 610 / 1254)) $((size * 560 / 1254)),$((size * 480 / 1254)) 0,360" \
  -blur "0x$((size * 80 / 1254))" "$WORK/mask.png"

magick -size "${size}x${size}" xc:"$BG" \
  \( "$SRC" "$WORK/mask.png" -alpha off -compose CopyOpacity -composite \) \
  -compose over -composite "PNG24:$OUT/splash.png"

# Android 12 shows the image inside a circle two thirds its width, so the
# logo is shrunk to fit within it.
magick -size "${size}x${size}" xc:"$BG" \
  \( "$OUT/splash.png" -resize 70% \) -gravity center \
  -compose over -composite "PNG24:$OUT/splash_android12.png"

echo "Wrote $OUT/splash.png and $OUT/splash_android12.png"
