#!/usr/bin/env bash
# Instala a Godot (binário Linux, roda com --headless) e os export templates web.
# Idempotente: se a versão já estiver instalada, não baixa de novo.
# Variáveis opcionais:
#   GODOT_VERSION      versão estável (padrão abaixo)
#   GODOT_INSTALL_DIR  onde fica o binário (padrão /opt/godot)
#   GODOT_BIN_LINK     link no PATH (padrão /usr/local/bin/godot; vazio = não cria)
#   GODOT_CACHE_DIR    pasta de downloads (padrão ${TMPDIR:-/tmp}/godot-setup)
set -euo pipefail

GODOT_VERSION="${GODOT_VERSION:-4.7.2}"
GODOT_INSTALL_DIR="${GODOT_INSTALL_DIR:-/opt/godot}"
GODOT_BIN_LINK="${GODOT_BIN_LINK-/usr/local/bin/godot}"
GODOT_CACHE_DIR="${GODOT_CACHE_DIR:-${TMPDIR:-/tmp}/godot-setup}"

TAG="${GODOT_VERSION}-stable"
BASE_URL="https://github.com/godotengine/godot/releases/download/${TAG}"
BIN_ZIP="Godot_v${TAG}_linux.x86_64.zip"
TPL_FILE="Godot_v${TAG}_export_templates.tpz"
BIN_PATH="${GODOT_INSTALL_DIR}/Godot_v${TAG}_linux.x86_64"
TPL_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/${GODOT_VERSION}.stable"

log() { echo "[setup_godot] $*"; }

download() { # $1 = nome do arquivo no release
  local dest="${GODOT_CACHE_DIR}/$1"
  if [[ ! -s "$dest" ]]; then
    log "baixando $1"
    curl -fsSL --retry 3 -o "${dest}.part" "${BASE_URL}/$1"
    mv "${dest}.part" "$dest"
  fi
  local expected
  expected="$(grep " $1\$" "${GODOT_CACHE_DIR}/SHA512-SUMS-${TAG}.txt" | cut -d' ' -f1)"
  [[ -n "$expected" ]] || { log "sem checksum para $1"; exit 1; }
  if [[ "$(sha512sum "$dest" | cut -d' ' -f1)" != "$expected" ]]; then
    rm -f "$dest"; log "checksum inválido: $1"; exit 1
  fi
}

mkdir -p "$GODOT_CACHE_DIR"
need_sums=0
[[ -x "$BIN_PATH" ]] || need_sums=1
[[ -f "${TPL_DIR}/web_nothreads_release.zip" && -f "${TPL_DIR}/web_nothreads_debug.zip" ]] || need_sums=1
if (( need_sums )); then
  [[ -s "${GODOT_CACHE_DIR}/SHA512-SUMS-${TAG}.txt" ]] || \
    curl -fsSL --retry 3 -o "${GODOT_CACHE_DIR}/SHA512-SUMS-${TAG}.txt" "${BASE_URL}/SHA512-SUMS.txt"
fi

# 1) Binário
if [[ -x "$BIN_PATH" ]]; then
  log "binário já instalado: $BIN_PATH"
else
  download "$BIN_ZIP"
  mkdir -p "$GODOT_INSTALL_DIR"
  unzip -o -q "${GODOT_CACHE_DIR}/${BIN_ZIP}" -d "$GODOT_INSTALL_DIR"
  chmod +x "$BIN_PATH"
  log "binário instalado: $BIN_PATH"
fi
ln -sfn "$BIN_PATH" "${GODOT_INSTALL_DIR}/godot"
if [[ -n "$GODOT_BIN_LINK" ]]; then
  ln -sfn "$BIN_PATH" "$GODOT_BIN_LINK" 2>/dev/null || log "aviso: não criei $GODOT_BIN_LINK (sem permissão)"
fi

# 2) Export templates (só os de web, para economizar disco)
if [[ -f "${TPL_DIR}/web_nothreads_release.zip" && -f "${TPL_DIR}/web_nothreads_debug.zip" ]]; then
  log "templates já instalados: $TPL_DIR"
else
  download "$TPL_FILE"
  mkdir -p "$TPL_DIR"
  unzip -o -q -j "${GODOT_CACHE_DIR}/${TPL_FILE}" 'templates/version.txt' 'templates/web_*' -d "$TPL_DIR"
  log "templates web instalados: $TPL_DIR"
fi

"$BIN_PATH" --headless --version
