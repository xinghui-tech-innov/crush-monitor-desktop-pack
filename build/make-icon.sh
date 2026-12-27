#!/bin/bash
# 生成 icon.icns（依赖 python3 + Pillow、macOS 自带 sips / iconutil）
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="${1:-$HERE/icon.icns}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

python3 "$HERE/make-icon.py" "$TMP/icon.png" >/dev/null

ICONSET="$TMP/icon.iconset"
mkdir -p "$ICONSET"

make_one() { # size px, out name
  sips -z "$1" "$1" "$TMP/icon.png" --out "$ICONSET/$2" >/dev/null
}

make_one 16   icon_16x16.png
make_one 32   icon_16x16@2x.png
make_one 32   icon_32x32.png
make_one 64   icon_32x32@2x.png
make_one 128  icon_128x128.png
make_one 256  icon_128x128@2x.png
make_one 256  icon_256x256.png
make_one 512  icon_256x256@2x.png
make_one 512  icon_512x512.png
make_one 1024 icon_512x512@2x.png

iconutil -c icns "$ICONSET" -o "$OUT"
echo "icon -> $OUT"
