#!/bin/bash
# Mount without opening Finder. Validate both the mounted app and a fresh copy.
set -euo pipefail
dmg="${1:?Pass a DMG}"
app="${2:?Pass the original built app}"
codesign --verify --strict "$dmg"
hdiutil verify "$dmg"
work="$(mktemp -d)"
mount="$work/volume"
mkdir "$mount" "$work/Applications"
mounted=no
cleanup() {
  if [[ "$mounted" == yes ]]; then
    hdiutil detach "$mount" || return 1
  fi
  rm -rf -- "$work"
}
trap cleanup EXIT
hdiutil attach -nobrowse -readonly -mountpoint "$mount" "$dmg"
mounted=yes
[[ "$(readlink "$mount/Applications")" == /Applications ]]
[[ -s "$mount/.DS_Store" && -s "$mount/.background.tiff" ]]
for bundle in "$mount/BarraChiara.app" "$work/Applications/BarraChiara.app"; do
  if [[ "$bundle" == "$work/Applications/BarraChiara.app" ]]; then
    ditto "$mount/BarraChiara.app" "$bundle"
  fi
  codesign --verify --deep --strict --verbose "$bundle"
  [[ "$(plutil -extract CFBundleIdentifier raw "$bundle/Contents/Info.plist")" == io.github.sickn33.BarraChiara ]]
  [[ "$(lipo -archs "$bundle/Contents/MacOS/BarraChiara")" == arm64 ]]
  diff -r "$app" "$bundle"
done
