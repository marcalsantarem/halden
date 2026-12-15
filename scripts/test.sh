#!/usr/bin/env bash
# Roda a suíte de testes sem tela. Sai com código ≠ 0 se algum teste falhar
# ou se aparecer erro de script ou aviso de memória vazada (ObjectDB) na saída.
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/godot_bin.sh"
cd "$ROOT"

"$GODOT" --headless --path . --import >/dev/null 2>&1 || true

out="$(mktemp)"
"$GODOT" --headless --path . -s res://tests/runner.gd 2>&1 | tee "$out"
code=${PIPESTATUS[0]}
if grep -qE "SCRIPT ERROR|Parse Error|Failed to load script" "$out"; then
  echo "Erro de script detectado na saída." >&2
  code=1
fi
if grep -q "ObjectDB instances were leaked" "$out"; then
  echo "Memória vazada ao sair (ObjectDB). Veja docs/tecnico.md, seção Testes." >&2
  code=1
fi
rm -f "$out"
exit "$code"
