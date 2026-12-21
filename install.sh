#!/bin/bash
# Install a fresh local build for the current user. Never replace an existing app.
set -euo pipefail
cd "$(dirname "$0")"
case "$(sw_vers -productVersion)" in
  27.3|27.3.*) ;;
  *) echo 'BarraChiara beta requires macOS 27.3.x.' >&2; exit 1 ;;
esac
if [[ "$(uname -m)" != arm64 ]]; then
  echo 'Use a native Apple Silicon terminal for this beta.' >&2
  exit 1
fi
target="$HOME/Applications/BarraChiara.app"
if [[ -e "$target" || -L "$target" ]]; then
  echo "An app already exists at $target. Follow the upgrade instructions in README.md." >&2
  exit 1
fi
./build.sh
mkdir -p "$HOME/Applications"
stage="$(mktemp -d "$HOME/Applications/.BarraChiara.XXXXXXXX")"
trap 'rm -rf -- "$stage"' EXIT
ditto --noextattr --norsrc dist/BarraChiara.app "$stage/BarraChiara.app"
codesign --verify --deep --strict "$stage/BarraChiara.app"
mv -n "$stage/BarraChiara.app" "$HOME/Applications/"
if [[ -e "$stage/BarraChiara.app" ]]; then
  echo 'Installation stopped because another copy appeared.' >&2
  exit 1
fi
echo "Installed. Open $target to choose apps."
