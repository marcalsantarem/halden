# Incluído pelos outros scripts: define GODOT (binário da Godot).
# Ordem: variável GODOT > "godot" no PATH > /opt/godot/godot.
if [[ -z "${GODOT:-}" ]]; then
  if command -v godot >/dev/null 2>&1; then GODOT="godot"
  elif [[ -x /opt/godot/godot ]]; then GODOT="/opt/godot/godot"
  else echo "Godot não encontrada. Rode scripts/setup_godot.sh ou defina GODOT." >&2; exit 1
  fi
fi
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
