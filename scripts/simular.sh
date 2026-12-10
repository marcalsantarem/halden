#!/usr/bin/env bash
# Simulador de equilíbrio do combate, sem tela (T-027).
# Uso: scripts/simular.sh [N por cenário, padrão 1000] [semente]
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/godot_bin.sh"
cd "$ROOT"
"$GODOT" --headless --path . -s res://src/systems/sim/sim_main.gd -- "$@" 2>&1 | grep -v "^Godot Engine"
