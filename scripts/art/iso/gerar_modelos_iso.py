"""Modelos de partida iso para o Aseprite (T-049): protagonista e infectado comum.

Lê as folhas provisórias da T-046 (assets/sprites/iso/*.png/.json, só leitura) e gera um
script Lua por personagem em art-source/iso/. Rodado no Aseprite 1.3.x, cada script cria
um sprite novo (modo indexado, paleta do personagem) com:
  - camadas `_guia` (losango do chão, pé e altura; travada, não exportar), `sombra`, `corpo`;
  - tags `<anim>_<d>` para todas as animações propostas em docs/arte.md, d em s, se, e, ne, n;
    idle e walk trazem os quadros da T-046; as outras começam como cópia (pose de partida);
  - slice `pe` com o pivô no ponto do pé; grade do Aseprite alinhada ao losango.

Determinístico: mesma entrada, mesma saída. Não altera gerar_iso.py nem assets/.

Uso: python3 -I gerar_modelos_iso.py [--saida <pasta>]
"""
import argparse
import json
import os
import sys

sys.dont_write_bytecode = True

from PIL import Image  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gerar_iso as iso  # noqa: E402  (só constantes: paletas, pé, sombra)

W, H = iso.W, iso.H
FOOT = iso.FOOT
DIRS = [d for d, _ in iso.DIRS]
KEYS = ".#abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
# Cores só da camada _guia (nunca vão para a arte exportada)
GUIDE = [("3fc8d0", "guia: losango do chão"), ("ff40ff", "guia: pé"),
         ("e0c040", "guia: altura")]

# Animações propostas (docs/arte.md, "Animações"): nome, ms por quadro, origem da pose de
# partida (tag da T-046), proposta (cópia a redesenhar), repete (False = toca uma vez).
PROTAGONIST_ANIMS = [
    ("idle", [260] * 4, "idle", False, True),
    ("walk", [140] * 4, "walk", False, True),
    ("run", [100] * 4, "walk", True, True),
    ("aim", [200], "idle", True, True),
    ("shoot", [60, 140], "idle", True, False),
    ("reload", [150] * 4, "idle", True, False),
    ("melee", [120, 80, 80, 200], "idle", True, False),
    ("push", [120, 100, 200], "idle", True, False),
    ("use", [150, 250], "idle", True, False),
    ("hit", [80, 160], "idle", True, False),
    ("death", [120, 120, 160, 1000], "idle", True, False),
]
INFECTED_ANIMS = [
    ("idle", [340] * 4, "idle", False, True),
    ("walk", [220, 160, 300, 180], "walk", False, True),
    ("alert", [200, 400], "idle", True, False),
    ("attack", [300, 120, 120, 250], "idle", True, False),
    ("grab", [250, 250], "idle", True, True),
    ("hit", [80, 200], "idle", True, False),
    ("stun", [150, 250, 300], "idle", True, False),
    ("death", [150, 150, 200, 1000], "idle", True, False),
]
CHARS = [
    ("protagonista_iso", iso.PROTAGONIST, PROTAGONIST_ANIMS, []),
    ("infectado_comum_iso", iso.INFECTED, INFECTED_ANIMS,
     [(iso.EYE_DARK, "olhos (o jogo faz brilhar)"), (iso.EYE_LIGHT, "olhos (o jogo faz brilhar)")]
     + [(c, "sangue") for c in iso.BLOOD]),
]


def shadow_mask():
    """Elipse da sombra igual à de gerar_iso.render (pé no centro)."""
    out = set()
    for y in range(H):
        for x in range(W):
            gx = x + 0.5 - FOOT[0]
            gy = (FOOT[1] - (y + 0.5)) / iso.math.sin(iso.THETA)
            if (gx / 7.5) ** 2 + (gy / 6.0) ** 2 <= 1.0:
                out.add((x, y))
    return out


def palette_for(char, extra):
    """[(cor, rótulo)] sem repetir: contorno, rampas do personagem, cores extras."""
    cols = [(iso.OUTLINE, "contorno e sombra")]
    for part, ramp in char["ramps"].items():
        cols += [(c, part) for c in ramp]
    cols += extra
    seen, out = set(), []
    for c, label in cols:
        if c not in seen:
            seen.add(c)
            out.append((c, label))
    return out


def split_frame(im, shadow, outline):
    """Separa corpo e sombra; a sombra é a elipse inteira (igual em todos os quadros)."""
    px = im.load()
    body = {}
    for y in range(H):
        for x in range(W):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            c = "%02x%02x%02x" % (r, g, b)
            if (x, y) in shadow and c == outline:
                # contorno do corpo só se encostar num pixel de cor do corpo
                near = False
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    xx, yy = x + dx, y + dy
                    if 0 <= xx < W and 0 <= yy < H:
                        q = px[xx, yy]
                        if q[3] and "%02x%02x%02x" % q[:3] != outline:
                            near = True
                            break
                if not near:
                    continue
            body[(x, y)] = c
    # conferência: corpo sobre a sombra reproduz o quadro da T-046
    for y in range(H):
        for x in range(W):
            r, g, b, a = px[x, y]
            want = "%02x%02x%02x" % (r, g, b) if a else None
            got = body.get((x, y)) or (outline if (x, y) in shadow else None)
            if want != got:
                raise SystemExit("separação corpo/sombra falhou em (%d, %d)" % (x, y))
    return body


def rows_of(pixels, key):
    return ['"%s"' % "".join(key[pixels[(x, y)]] if (x, y) in pixels else "."
                             for x in range(W)) for y in range(H)]


def lua_for(name, char, anims, extra, root):
    sheet_json = os.path.join(root, "assets", "sprites", "iso", char["name"] + ".json")
    with open(sheet_json, encoding="utf-8") as fh:
        data = json.load(fh)
    sheet = Image.open(os.path.join(os.path.dirname(sheet_json), data["meta"]["image"])).convert("RGBA")
    labels = palette_for(char, extra)
    pal = [c for c, _ in labels]
    if len(pal) + len(GUIDE) + 1 > len(KEYS):
        raise SystemExit("paleta grande demais")
    key = {c: KEYS[i + 1] for i, c in enumerate(pal)}
    shadow = shadow_mask()
    out = []
    w = out.append
    w("-- Ashford: modelo iso de %s para o Aseprite 1.3.x (T-049)." % name.replace("_iso", ""))
    w("-- GERADO por scripts/art/iso/gerar_modelos_iso.py a partir da T-046: não edite à mão;")
    w("-- retoque o sprite no Aseprite e salve o .aseprite (este script só cria um sprite novo).")
    w("-- Rodar: Arquivo > Scripts > Abrir pasta de scripts, copiar este arquivo para lá,")
    w("-- Arquivo > Scripts > Atualizar scripts e depois Arquivo > Scripts > %s." % name)
    w("-- Guia completo: docs/arte.md, seção \"Isométrico\".")
    w("")
    w("-- CONFIGURAÇÃO")
    w("-- Largura do quadro: 32 (decidido; o jogo lê hoje) ou 48 (proposta do guia, aguarda o dono).")
    w("local LARGURA = 32")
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
    w("-- { nome, ms por quadro, pose de partida, proposta (cópia a redesenhar), repete }")
    w("local ANIMS = {")
    for an, ms, src, prop, loop in anims:
        w("  { name = \"%s\", ms = { %s }, from = \"%s\", proposta = %s, loop = %s }," % (
            an, ", ".join(str(m) for m in ms), src, str(prop).lower(), str(loop).lower()))
    w("}")
    w("")
    w("-- Sombra (camada sombra): elipse opaca centrada no pé, quadro de %dx%d" % (W, H))
    w("local SHADOW = {")
    w("  " + ",\n  ".join(rows_of({p: iso.OUTLINE for p in shadow}, key)) + ",")
    w("}")
    w("")
    w("-- Quadros da T-046 (camada corpo), quadro de %dx%d com o pé em (%d, %d)" % (W, H, *FOOT))
    w("local BASE = {")
    for tag in data["meta"]["frameTags"]:
        w("  %s = {" % tag["name"])
        for k in range(tag["from"], tag["to"] + 1):
            fr = data["frames"][k]["frame"]
            im = sheet.crop((fr["x"], fr["y"], fr["x"] + fr["w"], fr["y"] + fr["h"]))
            body = split_frame(im, shadow, iso.OUTLINE)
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
  app.alert("LARGURA inválida: " .. tostring(LARGURA) .. " (use 32 ou 48)")
  return
end
local SRC_W = 32
local DX = (LARGURA - SRC_W) // 2
local PE_X = 16 + DX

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

local function drawRows(img, rows, where)
  for y = 1, #rows do
    local row = rows[y]
    for x = 1, #row do
      local idx = keyIndex[row:sub(x, x)]
      if idx == nil then
        error("letra fora da paleta em " .. where .. " linha " .. y)
      end
      if idx ~= 0 then
        img:drawPixel(x - 1 + DX, y - 1, idx)
      end
    end
  end
end

local function put(img, x, y, idx)
  if x >= 0 and y >= 0 and x < LARGURA and y < ALTURA then
    img:drawPixel(x, y, idx)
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
  local shadowLayer = spr:newLayer()
  shadowLayer.name = "sombra"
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
  local shadowImg = Image(LARGURA, ALTURA, ColorMode.INDEXED)
  shadowImg:clear(0)
  drawRows(shadowImg, SHADOW, "SHADOW")

  local frameNo = 0
  for _, d in ipairs(DIRS) do
    for _, anim in ipairs(ANIMS) do
      local first = frameNo + 1
      local src = BASE[anim.from .. "_" .. d]
      if src == nil then
        error("pose de partida inexistente: " .. anim.from .. "_" .. d)
      end
      for i, ms in ipairs(anim.ms) do
        frameNo = frameNo + 1
        spr.frames[frameNo].duration = ms / 1000
        local img = Image(LARGURA, ALTURA, ColorMode.INDEXED)
        img:clear(0)
        drawRows(img, src[(i - 1) % #src + 1], anim.from .. "_" .. d)
        spr:newCel(body, frameNo, img, Point(0, 0))
        spr:newCel(shadowLayer, frameNo, shadowImg:clone(), Point(0, 0))
        spr:newCel(guide, frameNo, guideImg:clone(), Point(0, 0))
      end
      local tag = spr:newTag(first, frameNo)
      tag.name = anim.name .. "_" .. d
      -- cinza: quadros da T-046; amarelo: proposta (cópia de partida, redesenhar)
      tag.color = anim.proposta and Color { r = 230, g = 190, b = 40 }
        or Color { r = 120, g = 120, b = 120 }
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


def main():
    root = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
    ap = argparse.ArgumentParser()
    ap.add_argument("--saida", default=os.path.join(root, "art-source", "iso"))
    a = ap.parse_args()
    os.makedirs(a.saida, exist_ok=True)
    for name, char, anims, extra in CHARS:
        path = os.path.join(a.saida, name + ".lua")
        with open(path, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(lua_for(name, char, anims, extra, root))
        frames = sum(len(m) for _, m, _, _, _ in anims) * len(DIRS)
        print(path, "%d tags, %d quadros" % (len(anims) * len(DIRS), frames))


if __name__ == "__main__":
    main()
