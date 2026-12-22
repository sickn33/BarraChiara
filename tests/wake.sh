#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
clang -DBAR_TEST -Wall -Wextra -Werror -fobjc-arc -Os -framework AppKit \
    -framework ServiceManagement -framework CoreGraphics \
    src/Policy.m src/Storage.m tests/wake.m -o build/wake
export BAR_TEST_HOME="$(mktemp -d "${TMPDIR%/}/BarraChiaraTest.XXXXXXXX")"
trap 'rm -rf -- "$BAR_TEST_HOME"' EXIT
build/storage init
build/wake
build/storage verify
