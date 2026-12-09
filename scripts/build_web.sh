#!/usr/bin/env bash
# Exporta o build web (preset "Web") para build/web/index.html.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/godot_bin.sh"
cd "$ROOT"

rm -rf build/web
mkdir -p build/web
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . --export-release "Web" build/web/index.html

[[ -f build/web/index.html ]] || { echo "Falhou: build/web/index.html não gerado." >&2; exit 1; }
echo "Build web pronto em build/web/"
ls -la build/web
