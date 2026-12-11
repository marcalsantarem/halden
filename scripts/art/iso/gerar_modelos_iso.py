"""Modelos iso para o Aseprite (T-049, T-050, T-053, T-089): protagonista, infectado comum e
homem ferido.

Lê as folhas prontas (assets/sprites/iso/*_iso_48x48.png/.json, geradas por gerar_iso.py;
só leitura) e gera um script Lua por personagem em art-source/iso/. Rodado no Aseprite 1.3.x,
cada script cria um sprite novo (modo indexado, paleta do personagem) com:
  - quadro 48×48 com o pé em (24, 46) (decisão 33); sem sombra (o jogo desenha);
  - camadas `_guia` (losango do chão, pé e altura; travada, não exportar) e `corpo`;
  - tags `<anim>_<d>` de todas as animações de docs/arte.md, d em s, se, e, ne, n, com os
    quadros prontos, os tempos e Repetir = 1 nas que tocam uma vez;
  - slice `pe` com o pivô no ponto do pé; grade do Aseprite alinhada ao losango.
Exportado com exportar_iso.lua, dá a mesma folha (pixels, paleta e JSON) de gerar_iso.py.

Determinístico: mesma entrada, mesma saída. gerar_iso.py já chama este script no fim.

Uso: python3 -I gerar_modelos_iso.py [--saida <pasta>] [--folhas <pasta>]
"""
import argparse
import json
import os
import sys

sys.dont_write_bytecode = True

from PIL import Image  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gerar_iso as iso  # noqa: E402  (constantes: paletas, animações, quadro, pé)

W, H = iso.W, iso.H
FOOT = iso.FOOT
DIRS = [d for d, _ in iso.DIRS]
KEYS = ".#abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
GUIDE = iso.GUIDE
CHARS = [("protagonista_iso", iso.PROTAGONIST), ("infectado_comum_iso", iso.INFECTED),
         ("homem_ferido_iso", iso.FERIDO)]


def body_of(im):
    """Pixels opacos do quadro: {(x, y): "rrggbb"}."""
    px = im.load()
    out = {}
    for y in range(H):
        for x in range(W):
            r, g, b, a = px[x, y]
            if a:
                out[(x, y)] = "%02x%02x%02x" % (r, g, b)
    return out


def rows_of(pixels, key):
    return ['"%s"' % "".join(key[pixels[(x, y)]] if (x, y) in pixels else "."
                             for x in range(W)) for y in range(H)]


def lua_for(name, char, assets):
    anims = char["anims"]
    sheet_json = os.path.join(assets, char["name"] + ".json")
    with open(sheet_json, encoding="utf-8") as fh:
        data = json.load(fh)
    sheet = Image.open(os.path.join(os.path.dirname(sheet_json), data["meta"]["image"])).convert("RGBA")
    labels = iso.palette_for(char)
    pal = [c for c, _ in labels]
    if len(pal) + len(GUIDE) + 1 > len(KEYS):
        raise SystemExit("paleta grande demais")
    key = {c: KEYS[i + 1] for i, c in enumerate(pal)}
    out = []
    w = out.append
    w("-- Ashford: modelo iso de %s para o Aseprite 1.3.x (T-049, T-050, T-053)." % name.replace("_iso", ""))
    w("-- GERADO por scripts/art/iso/gerar_iso.py (gerar_modelos_iso.py): arte pronta, todas as")
    w("-- animações. Não edite à mão: rode, salve o .aseprite e exporte com exportar_iso.")
    w("-- Rodar: Arquivo > Scripts > Abrir pasta de scripts, copiar este arquivo para lá,")
    w("-- Arquivo > Scripts > Atualizar scripts e depois Arquivo > Scripts > %s." % name)
    w("-- Guia completo: docs/arte.md, seção \"Isométrico\".")
    w("")
    w("-- CONFIGURAÇÃO")
    w("-- Quadro %dx%d com o pé em (%d, %d) (decisão 33). LARGURA = 32 só para comparar (corta as bordas)." % (W, H, *FOOT))
    w("local LARGURA = %d" % W)
    w("local ALTURA = %d" % H)
    w("local PE_Y = %d -- linha do pé (o pé fica no canto entre os pixels, como no jogo)" % FOOT[1])
    w("")
    w("local NOME = \"%s\"" % name)
    w("local KEYS = \"%s\"" % KEYS[:len(pal) + 1])
    w("local PALETTE = {")
    w("  \"000000\", -- . transparente")
    for c, label in labels:
        w("  \"%s\", -- %s %s" % (c, key[c], label))
    w("}")
    w("-- Cores só da camada _guia (no fim da paleta; não use na arte)")
    w("local GUIDE = {")
    for c, label in GUIDE:
        w("  \"%s\", -- %s" % (c, label))
    w("}")
    w("local DIRS = { %s }" % ", ".join('"%s"' % d for d in DIRS))
    w("-- { nome, ms por quadro, repete }")
    w("local ANIMS = {")
    for an, ms, loop in anims:
        w("  { name = \"%s\", ms = { %s }, loop = %s }," % (
            an, ", ".join(str(m) for m in ms), str(loop).lower()))
    w("}")
    w("")
    w("-- Quadros (camada corpo, sem sombra), %dx%d com o pé em (%d, %d)" % (W, H, *FOOT))
    w("local BASE = {")
    for tag in data["meta"]["frameTags"]:
        w("  %s = {" % tag["name"])
        for k in range(tag["from"], tag["to"] + 1):
            fr = data["frames"][k]["frame"]
            im = sheet.crop((fr["x"], fr["y"], fr["x"] + fr["w"], fr["y"] + fr["h"]))
            body = body_of(im)
            missing = set(body.values()) - set(key)
            if missing:
                raise SystemExit("cor fora da paleta: %s" % sorted(missing))
            w("    {")
            w("      " + ",\n      ".join(rows_of(body, key)) + ",")
            w("    },")
        w("  },")
    w("}")
    w(BUILDER)
    return "\n".join(out)


BUILDER = r"""
-- =====================================================================
if LARGURA ~= 32 and LARGURA ~= 48 then
  app.alert("LARGURA inválida: " .. tostring(LARGURA) .. " (use 48; 32 só para comparar)")
  return
end
local SRC_W = 48
local DX = (LARGURA - SRC_W) // 2
local PE_X = 24 + DX

local keyIndex = {}
for i = 1, #KEYS do
  keyIndex[KEYS:sub(i, i)] = i - 1
end
local GUIDE_FLOOR = #PALETTE
local GUIDE_FOOT = #PALETTE + 1
local GUIDE_HEIGHT = #PALETTE + 2

local function hexColor(hex, alpha)
  return Color {
    r = tonumber(hex:sub(1, 2), 16),
    g = tonumber(hex:sub(3, 4), 16),
    b = tonumber(hex:sub(5, 6), 16),
    a = alpha,
  }
end

local function put(img, x, y, idx)
  if x >= 0 and y >= 0 and x < LARGURA and y < ALTURA then
    img:drawPixel(x, y, idx)
  end
end

local function drawRows(img, rows, where)
  for y = 1, #rows do
    local row = rows[y]
    for x = 1, #row do
      local idx = keyIndex[row:sub(x, x)]
      if idx == nil then
        error("letra fora da paleta em " .. where .. " linha " .. y)
      end
      if idx ~= 0 then
        put(img, x - 1 + DX, y - 1, idx)
      end
    end
  end
end

-- Guia: losango de uma casa de 16 px do mundo (32x16 na tela) com o pé no centro,
-- marca do pé (2x2 em volta do canto) e marcas de altura a cada 8 px nas bordas.
local function guideImage()
  local img = Image(LARGURA, ALTURA, ColorMode.INDEXED)
  img:clear(0)
  for i = 0, 7 do
    for k = 0, 1 do
      local x = 2 * i + k
      put(img, PE_X - 16 + x, PE_Y - 1 - i, GUIDE_FLOOR) -- esquerda -> topo
      put(img, PE_X + 15 - x, PE_Y - 1 - i, GUIDE_FLOOR) -- direita -> topo
      put(img, PE_X - 16 + x, PE_Y + i, GUIDE_FLOOR) -- esquerda -> baixo
      put(img, PE_X + 15 - x, PE_Y + i, GUIDE_FLOOR) -- direita -> baixo
    end
  end
  for y = PE_Y - 8, 0, -8 do
    put(img, 0, y, GUIDE_HEIGHT)
    put(img, LARGURA - 1, y, GUIDE_HEIGHT)
  end
  for _, p in ipairs({ { -1, -1 }, { 0, -1 }, { -1, 0 }, { 0, 0 } }) do
    put(img, PE_X + p[1], PE_Y + p[2], GUIDE_FOOT)
  end
  return img
end

local spr = Sprite(LARGURA, ALTURA, ColorMode.INDEXED)
spr.filename = NOME .. "_" .. LARGURA .. "x" .. ALTURA .. ".aseprite"

app.transaction(function()
  local pal = Palette(#PALETTE + #GUIDE)
  for i, hex in ipairs(PALETTE) do
    pal:setColor(i - 1, hexColor(hex, i == 1 and 0 or 255))
  end
  for i, hex in ipairs(GUIDE) do
    pal:setColor(#PALETTE + i - 1, hexColor(hex, 255))
  end
  spr:setPalette(pal)
  spr.transparentColor = 0

  local guide = spr.layers[1]
  guide.name = "_guia"
  local body = spr:newLayer()
  body.name = "corpo"

  local total = 0
  for _, anim in ipairs(ANIMS) do
    total = total + #anim.ms
  end
  total = total * #DIRS
  for _ = 2, total do
    spr:newEmptyFrame()
  end

  local guideImg = guideImage()

  local frameNo = 0
  for _, d in ipairs(DIRS) do
    for _, anim in ipairs(ANIMS) do
      local first = frameNo + 1
      local src = BASE[anim.name .. "_" .. d]
      if src == nil then
        error("quadros inexistentes: " .. anim.name .. "_" .. d)
      end
      for i, ms in ipairs(anim.ms) do
        frameNo = frameNo + 1
        spr.frames[frameNo].duration = ms / 1000
        local img = Image(LARGURA, ALTURA, ColorMode.INDEXED)
        img:clear(0)
        drawRows(img, src[(i - 1) % #src + 1], anim.name .. "_" .. d)
        spr:newCel(body, frameNo, img, Point(0, 0))
        spr:newCel(guide, frameNo, guideImg:clone(), Point(0, 0))
      end
      local tag = spr:newTag(first, frameNo)
      tag.name = anim.name .. "_" .. d
      tag.color = Color { r = 120, g = 120, b = 120 } -- cinza: arte pronta
      if not anim.loop then
        pcall(function() tag.repeats = 1 end) -- JSON: "repeat": "1" (toca uma vez)
      end
    end
  end

  guide.opacity = 160
  guide.isEditable = false

  local slice = spr:newSlice(Rectangle(0, 0, LARGURA, ALTURA))
  slice.name = "pe"
  slice.pivot = Point(PE_X, PE_Y)

  -- grade 16x8 do Aseprite passando pelo pé: os vértices do losango caem nos cruzamentos
  spr.gridBounds = Rectangle(PE_X % 16, PE_Y % 8, 16, 8)
end)

app.refresh()
"""


def write_all(saida, assets):
    os.makedirs(saida, exist_ok=True)
    for name, char in CHARS:
        path = os.path.join(saida, name + ".lua")
        with open(path, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(lua_for(name, char, assets))
        frames = sum(len(m) for _, m, _ in char["anims"]) * len(DIRS)
        print(path, "%d tags, %d quadros" % (len(char["anims"]) * len(DIRS), frames))


def main():
    root = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
    ap = argparse.ArgumentParser()
    ap.add_argument("--saida", default=os.path.join(root, "art-source", "iso"))
    ap.add_argument("--folhas", default=os.path.join(root, "assets", "sprites", "iso"))
    a = ap.parse_args()
    write_all(a.saida, a.folhas)


if __name__ == "__main__":
    main()
