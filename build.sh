#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build/BarraChiara.iconset dist
stage="$(mktemp -d dist/.build.XXXXXXXX)"
trap 'rm -rf -- "$stage"' EXIT
app="$stage/BarraChiara.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
xcrun clang -fobjc-arc -framework AppKit scripts/icon.m -o build/icon
build/icon
iconutil -c icns build/BarraChiara.iconset -o "$app/Contents/Resources/BarraChiara.icns"
cp Info.plist "$app/Contents/"
cp NOTICE LICENSE "$app/Contents/Resources/"
xcrun clang -Wall -Wextra -Werror -fobjc-arc -Os -mmacosx-version-min=27.3 \
    -framework AppKit -framework ServiceManagement -framework CoreGraphics \
    src/*.m -o "$app/Contents/MacOS/BarraChiara"
codesign --force --sign - --options runtime "$app"
codesign --verify --strict --deep --verbose "$app"
plutil -lint "$app/Contents/Info.plist"
if [[ -e dist/BarraChiara.app || -L dist/BarraChiara.app ]]; then
  mv dist/BarraChiara.app "$stage/old.app"
fi
mv "$app" dist/BarraChiara.app
