#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build prove
flags=(-Isrc -fobjc-arc -Wall -Wextra -Werror -Os -framework AppKit)
clang "${flags[@]}" src/Policy.m tests/policy.m -o build/policy
build/policy | tee prove/policy.log
clang "${flags[@]}" -DBAR_TEST src/Policy.m src/Storage.m tests/storage.m -o build/storage
export BAR_TEST_HOME="$(mktemp -d "${TMPDIR%/}/BarraProva.XXXXXXXX")"
trap 'rm -rf -- "$BAR_TEST_HOME"' EXIT
for step in init apply reopen verify; do build/storage "$step"; done | tee prove/storage.log
