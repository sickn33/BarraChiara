#!/bin/bash
# Run in a checkout with the packaging tools, passing a tagged source tree and a new output path.
set -euo pipefail
tools="$(cd "$(dirname "$0")" && pwd)"
src="$(cd "${1:?Pass the extracted source directory}" && pwd)"
out="$(cd "$(dirname "${2:?Pass a new .dmg path}")" && pwd)/$(basename "$2")"
[[ "$out" == *.dmg && ! -e "$out" && ! -L "$out" ]] || { echo "Choose a new .dmg path." >&2; exit 1; }
[[ "$(uname -m)" == arm64 ]] || exit 1
command -v dmgbuild >/dev/null
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
cd "$src"
./build.sh
app="$src/dist/BarraChiara.app"
codesign --verify --deep --strict "$app"
lipo -verify_arch arm64 "$app/Contents/MacOS/BarraChiara"
cd "$work"
xcrun swift "$tools/background.swift"
dmgbuild -s "$tools/dmg.py" -D "app=$app" -D "background=$work/background.png" BarraChiara "$work/BarraChiara.dmg"
codesign --sign - --timestamp=none --identifier io.github.sickn33.BarraChiara.diskimage "$work/BarraChiara.dmg"
"$tools/check-dmg.sh" "$work/BarraChiara.dmg" "$app"
mv -n "$work/BarraChiara.dmg" "$out"
[[ ! -e "$work/BarraChiara.dmg" ]]
