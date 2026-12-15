#!/usr/bin/env bash
# Exporta o build web (preset "Web") para build/web/index.html.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/godot_bin.sh"
cd "$ROOT"

rm -rf build/web
mkdir -p build/web
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . --export-release "Web" build/web/index.html

for f in index.html index.manifest.json index.service.worker.js index.offline.html \
    index.144x144.png index.180x180.png index.512x512.png index.apple-touch-icon.png; do
  [[ -f "build/web/$f" ]] || { echo "Falhou: build/web/$f não gerado." >&2; exit 1; }
done

# T-114: manifesto completo para instalar (Chrome pede ícone de 192 px; id/escopo fixos para o
# app instalado continuar o mesmo entre versões). A Godot não expõe esses campos no preset.
cp assets/icones/icone_192.png build/web/index.192x192.png
python3 - build/web/index.manifest.json <<'PY'
import json, sys
p = sys.argv[1]
m = json.load(open(p, encoding="utf-8"))
m.update({"id": "./index.html", "short_name": "Ashford", "scope": "./", "lang": "pt-BR"})
icons = [i for i in m.get("icons", []) if i.get("sizes") != "192x192"]
icons.append({"sizes": "192x192", "src": "index.192x192.png", "type": "image/png"})
for i in icons:
    i["purpose"] = "any"
m["icons"] = sorted(icons, key=lambda i: int(i["sizes"].split("x")[0]))
json.dump(m, open(p, "w", encoding="utf-8"), ensure_ascii=False)
PY

# Netlify: cabeçalhos extras do PWA (somam aos do netlify.toml, que já cobre index.html e "/").
# Sem cache longo no service worker, no manifest e nos arquivos do jogo: o navegador sempre
# revalida (ETag, 304 barato) e o service worker novo de cada deploy é detectado.
cat > build/web/_headers <<'HDR'
/index.service.worker.js
  Cache-Control: no-cache
/index.manifest.json
  Cache-Control: no-cache
  Content-Type: application/manifest+json
/index.offline.html
  Cache-Control: no-cache
/index.js
  Cache-Control: no-cache
/index.pck
  Cache-Control: no-cache
/index.wasm
  Cache-Control: no-cache
HDR
echo "Build web pronto em build/web/"
ls -la build/web
