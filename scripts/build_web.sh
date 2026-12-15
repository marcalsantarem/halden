#!/usr/bin/env bash
# Build web (T-128): página de apresentação na raiz (build/web/index.html) e o jogo, export do
# preset "Web", em build/web/jogar/. Depois confere a página (scripts/check_pagina.js, se houver
# Node com Playwright; sem ele, só as checagens estáticas).
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/godot_bin.sh"
cd "$ROOT"

OUT=build/web
GAME=$OUT/jogar
rm -rf "$OUT"
mkdir -p "$GAME"
# build/ fica fora do projeto Godot (sem importar as imagens do build).
touch build/.gdignore
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . --export-release "Web" "$GAME/index.html"

for f in index.html index.manifest.json index.service.worker.js index.offline.html \
    index.144x144.png index.180x180.png index.512x512.png index.apple-touch-icon.png; do
  [[ -f "$GAME/$f" ]] || { echo "Falhou: $GAME/$f não gerado." >&2; exit 1; }
done

# T-114/T-128: manifesto completo para instalar (Chrome pede ícone de 192 px). id fixo "/index.html"
# (o mesmo de quando o jogo ficava na raiz: quem já instalou continua com o mesmo app), escopo "/"
# (cobre a página e o jogo) e início no jogo. A Godot não expõe esses campos no preset.
cp assets/icones/icone_192.png "$GAME/index.192x192.png"
python3 - "$GAME/index.manifest.json" <<'PY'
import json, sys
p = sys.argv[1]
m = json.load(open(p, encoding="utf-8"))
m.update({"id": "/index.html", "start_url": "./index.html", "short_name": "Ashford", "scope": "/",
          "lang": "pt-BR"})
icons = [i for i in m.get("icons", []) if i.get("sizes") != "192x192"]
icons.append({"sizes": "192x192", "src": "index.192x192.png", "type": "image/png"})
for i in icons:
    i["purpose"] = "any"
m["icons"] = sorted(icons, key=lambda i: int(i["sizes"].split("x")[0]))
json.dump(m, open(p, "w", encoding="utf-8"), ensure_ascii=False)
PY

# Página de apresentação (fontes em web/) e o worker que aposenta o antigo da raiz.
cp web/pagina/index.html web/pagina/pagina.css web/pagina/pagina.js "$OUT/"
cp web/index.service.worker.js "$OUT/"

# Mídia de docs/divulgacao/ (T-125, T-126). O trailer é opcional: sem ele, a seção some.
DIV=docs/divulgacao
mkdir -p "$OUT/midia/capturas" "$OUT/midia/gif"
cp "$DIV"/capturas/*.png "$OUT/midia/capturas/"
cp "$DIV/gif/ashford_lanterna.gif" "$OUT/midia/gif/"
TR=$DIV/trailer
if [[ -f "$TR/ashford_trailer.mp4" ]]; then
  mkdir -p "$OUT/midia/trailer"
  for f in ashford_trailer.mp4 ashford_trailer_en.mp4 capa.png; do
    [[ -f "$TR/$f" ]] && cp "$TR/$f" "$OUT/midia/trailer/"
  done
else
  echo "Aviso: $TR/ashford_trailer.mp4 ausente; página sem trailer." >&2
fi

# dados.js: textos (PT e EN), fonte pixel do jogo e lista de mídia.
python3 - "$OUT" <<'PY'
import json, os, re, sys
out = sys.argv[1]
textos = json.load(open("docs/divulgacao/textos_pagina.json", encoding="utf-8"))
chaves = set(textos["pt_BR"])
for lang in ("pt_BR", "en"):
    falta = chaves ^ set(textos[lang])
    if falta:
        sys.exit("textos_pagina.json: chaves diferentes em %s: %s" % (lang, sorted(falta)))
html = open(os.path.join(out, "index.html"), encoding="utf-8").read()
usadas = set(re.findall(r'data-[tl]="([a-z_]+)"', html))
if usadas - chaves:
    sys.exit("index.html usa chaves que não existem: %s" % sorted(usadas - chaves))

src = open("src/ui/pixel_font.gd", encoding="utf-8").read()
def bloco(nome):
    m = re.search(r"const %s := \{(.*?)\n\}" % nome, src, re.S)
    if not m:
        sys.exit("pixel_font.gd: %s não encontrado" % nome)
    return m.group(1)
glifos = {}
for m in re.finditer(r'^\s*"((?:\\"|[^"])+)":\s*"([.# ]+)"', bloco("GLYPHS"), re.M):
    glifos[m.group(1).replace('\\"', '"')] = m.group(2)
acentos = {k: [b, a] for k, b, a in re.findall(r'"(.)":\s*\["(.)",\s*"(\w+)"\]', bloco("ACCENTED"))}
marcas = {k: [[int(x), int(y)] for x, y in re.findall(r"Vector2i\((-?\d+),\s*(-?\d+)\)", v)]
          for k, v in re.findall(r'"(\w+)":\s*\[([^\]]*)\]', bloco("MARKS"))}
if len(glifos) < 40 or not acentos or len(marcas) != 5:
    sys.exit("pixel_font.gd: leitura da fonte falhou")

caps = sorted(f for f in os.listdir(os.path.join(out, "midia/capturas")) if f.endswith(".png"))
def lista(lang):
    r = []
    for f in caps:
        m = re.match(r"(.*)_(pt|en)\.png$", f)
        if m and m.group(2) != ("pt" if lang == "pt_BR" else "en"):
            continue
        r.append("midia/capturas/" + f)
    return r
midia = {"capturas": {"pt_BR": lista("pt_BR"), "en": lista("en")}, "trailer": None}
tdir = os.path.join(out, "midia/trailer")
if os.path.isfile(os.path.join(tdir, "ashford_trailer.mp4")):
    t = {"pt_BR": "midia/trailer/ashford_trailer.mp4", "en": None,
         "capa": "midia/capturas/01_lanchonete_noite.png"}
    if os.path.isfile(os.path.join(tdir, "ashford_trailer_en.mp4")):
        t["en"] = "midia/trailer/ashford_trailer_en.mp4"
    if os.path.isfile(os.path.join(tdir, "capa.png")):
        t["capa"] = "midia/trailer/capa.png"
    midia["trailer"] = t

j = lambda o: json.dumps(o, ensure_ascii=False, separators=(",", ":"))
with open(os.path.join(out, "dados.js"), "w", encoding="utf-8") as f:
    f.write("/* Gerado por scripts/build_web.sh (T-128). Não editar. */\n")
    f.write("window.ASHFORD_TEXTOS=%s;\n" % j(textos))
    f.write("window.ASHFORD_FONTE=%s;\n" % j({"glifos": glifos, "acentos": acentos, "marcas": marcas}))
    f.write("window.ASHFORD_MIDIA=%s;\n" % j(midia))
PY

# Netlify: cabeçalhos extras (somam aos do netlify.toml, que cobre "/", index.html e /jogar/).
# Sem cache longo nos service workers, no manifest e nos arquivos do jogo: o navegador sempre
# revalida (ETag, 304 barato) e o service worker novo de cada deploy é detectado.
cat > "$OUT/_headers" <<'HDR'
/index.service.worker.js
  Cache-Control: no-cache
/jogar/index.service.worker.js
  Cache-Control: no-cache
/jogar/index.manifest.json
  Cache-Control: no-cache
  Content-Type: application/manifest+json
/jogar/index.offline.html
  Cache-Control: no-cache
/jogar/index.js
  Cache-Control: no-cache
/jogar/index.pck
  Cache-Control: no-cache
/jogar/index.wasm
  Cache-Control: no-cache
/dados.js
  Cache-Control: no-cache
/pagina.js
  Cache-Control: no-cache
/pagina.css
  Cache-Control: no-cache
HDR

# Checagem da página no navegador (PT, EN, JOGAR abre o jogo). Sem Playwright, pula com aviso.
if command -v node >/dev/null 2>&1 && node -e "require('playwright')" >/dev/null 2>&1; then
  node scripts/check_pagina.js "$OUT"
else
  echo "Aviso: Node com Playwright ausente; checagem da página no navegador pulada." >&2
fi

echo "Build web pronto em $OUT/ (página) e $GAME/ (jogo)"
ls -la "$OUT" "$GAME"
