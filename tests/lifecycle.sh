#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
clang -DBAR_TEST -Wall -Wextra -Werror -fobjc-arc -Os -framework AppKit -framework ServiceManagement -framework CoreGraphics src/*.m -o build/BarraProva
python3 tests/lifecycle.py | tee prove/processo.json
