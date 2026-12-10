"""Rascunho dos dados do infectado comum a partir da referência do dono.

Lê art-source/raw/referencias/infectado_comum_ref_01.png (fundo magenta), separa as
partes (tronco, cabeça, pernas, braço esquerdo e direito da imagem), põe as pernas
em posição neutra, reduz para 32x48 (decisões 17 e 18), quantiza numa paleta de
30 cores tirada da referência (cores próximas às do protagonista são trocadas
pelas dele, para compartilhar os tons base) e aplica contorno de 1 px. Grava um
bloco de dados Lua de RASCUNHO no caminho pedido. A limpeza à mão é feita depois,
direto no bloco de dados de infectado_comum.lua (a fonte da verdade); este script
nunca o sobrescreve.

Uso: python3 -I infectado_rascunho.py <referencia.png> <protagonista.lua> <saida_rascunho.lua>
Determinístico: mesma entrada, mesma saída.
"""
import re
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

TW, TH = 32, 48
FOOT_ROOM = 2  # espaço da sombra abaixo dos pés
TOP_ROOM = 1  # postura curvada: um pouco mais baixo que o protagonista
PART_ORDER = ["leg_l", "leg_r", "torso", "head", "arm_l", "arm_r"]  # de trás p/ frente
LEG_TOP = 1150
CROTCH_X = 995
# Pernas em posição neutra (pés no mesmo nível): a esquerda (encurtada pela pose)
# é esticada para baixo a partir do topo; a direita sobe (o topo some sob o casaco).
LEG_L_STRETCH = (1150, 1600, 1700)  # (topo, pé original, pé novo)
LEG_R_SHIFT = -100

# Polígonos em coordenadas da referência (2000x2000).
POLY = {
    "arm_l": [(520, 560), (700, 560), (742, 700), (752, 800), (742, 1000),
              (745, 1140), (720, 1300), (520, 1300)],
    "arm_r": [(1262, 560), (1480, 560), (1480, 1300), (1300, 1300),
              (1290, 1100), (1262, 820), (1250, 700)],
    "head": [(840, 260), (1150, 260), (1140, 470), (1100, 600), (1070, 660),
             (930, 660), (895, 600), (855, 470)],
}

# Materiais: (nome, letras do escuro ao claro, retângulos da referência, filtro)
MATERIALS = [
    ("contorno", "#", [(530, 270, 1470, 1810)], "outline"),
    ("cabelo", "hij", [(880, 290, 1100, 430)], "dark"),
    ("pele", "stuv", [(900, 450, 1080, 600), (560, 1000, 690, 1180), (1320, 1000, 1440, 1200)], "skin"),
    ("casaco", "12345", [(580, 560, 730, 800), (1290, 560, 1420, 800), (780, 700, 880, 1000)], "coat"),
    ("blusa", "cdeo", [(900, 700, 1100, 1000)], "teal"),
    ("jeans", "klmn", [(780, 1200, 960, 1400), (1050, 1300, 1240, 1600)], "teal"),
    ("bota", "bfgq", [(770, 1480, 900, 1600), (1130, 1640, 1270, 1800)], "any"),
    ("sangue", "RST", [(530, 270, 1470, 1810)], "blood"),
    ("olhos", "EF", [(930, 535, 1070, 560)], "eye"),
]
KEYS = "." + "".join(m[1] for m in MATERIALS)  # posição = índice da paleta
SHARE_DE = 7.0  # distância Lab máxima para trocar pela cor do protagonista


def figure_mask(rgb):
    r, g, b = (rgb[..., i].astype(int) for i in range(3))
    return ~((r > 140) & (b > 140) & (g < np.minimum(r, b) - 35))


def labels(shape):
    lab = np.zeros(shape, np.uint8)  # 0 tronco, 1 leg_l, 2 leg_r, 3 head, 4 arm_l, 5 arm_r
    yy, xx = np.mgrid[0:shape[0], 0:shape[1]]
    legs = yy >= LEG_TOP
    lab[legs & (xx < CROTCH_X)] = 1
    lab[legs & (xx >= CROTCH_X)] = 2
    for code, key in ((3, "head"), (4, "arm_l"), (5, "arm_r")):
        im = Image.new("L", (shape[1], shape[0]), 0)
        ImageDraw.Draw(im).polygon(POLY[key], fill=1)
        lab[np.array(im) == 1] = code
    return lab


def to_lab(c):
    c = c / 255.0
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    m = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
    xyz = c @ m.T / np.array([0.9505, 1.0, 1.089])
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]),
                     200 * (f[..., 1] - f[..., 2])], -1)


def palette_from(rgb, mask):
    r, g, b = (rgb[..., i].astype(int) for i in range(3))
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    sat = np.max(rgb, -1).astype(int) - np.min(rgb, -1)
    reddish = (r - g > 35) & (r - b > 25)
    filters = {
        "outline": lum < 26,
        "dark": (lum < 90) & ~reddish,
        "skin": (lum > 80) & ~reddish & (sat < 60),
        "coat": (lum > 26) & (lum < 95) & ~reddish & (sat < 40),
        "teal": (b >= r) & (lum > 40),
        "any": (lum > 35) & ~reddish,
        "blood": reddish & (lum < 150) & (r < 200),
        "eye": (r > 200) & (r - g > 60),
    }
    inner = np.array(Image.fromarray((mask * 255).astype(np.uint8)).filter(
        ImageFilter.MinFilter(7))) > 0  # longe da borda: sem mistura com o magenta
    pal = []
    for _name, keys, rects, flt in MATERIALS:
        sel = np.zeros(mask.shape, bool)
        for (x0, y0, x1, y1) in rects:
            sel[y0:y1, x0:x1] = True
        sel &= inner & filters[flt]
        px = rgb[sel]
        if len(keys) == 1:
            pal.append(np.median(px, 0).round().astype(int))
            continue
        strip = Image.fromarray(px.reshape(1, -1, 3).astype(np.uint8))
        q = strip.quantize(colors=len(keys), method=Image.Quantize.MEDIANCUT,
                           dither=Image.Dither.NONE)
        cs = np.array(q.getpalette()[:3 * len(keys)]).reshape(-1, 3)
        cs = cs[np.argsort(cs @ np.array([0.299, 0.587, 0.114]))]
        pal.extend(cs)
    return np.array(pal)


def share_with(pal, prot_lua):
    """Troca cada cor pela do protagonista mais próxima, se estiver a menos de SHARE_DE."""
    src = open(prot_lua, encoding="utf-8").read()
    block = src[src.index("local PALETTE"):src.index("local BASES")]
    prot = np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)]
                     for h in re.findall(r'"([0-9a-fA-F]{6})"', block)[1:]])
    d = np.sqrt(((to_lab(pal.astype(float))[:, None] - to_lab(prot.astype(float))[None]) ** 2).sum(-1))
    out = pal.copy()
    shared = []
    for i in range(len(pal)):
        j = d[i].argmin()
        if d[i, j] < SHARE_DE and not any(j == s for _, s in shared):
            out[i] = prot[j]
            shared.append((i, j))
    return out, shared


def main(ref_path, prot_lua, out_path):
    rgb = np.array(Image.open(ref_path).convert("RGB"))
    mask = figure_mask(rgb)
    pal, shared = share_with(palette_from(rgb, mask), prot_lua)
    pal_lab = to_lab(pal.astype(float))
    lab = labels(mask.shape)

    H, W = mask.shape
    layers = {}
    for code, key in enumerate(["torso", "leg_l", "leg_r", "head", "arm_l", "arm_r"]):
        a = np.zeros((H, W, 4), np.uint8)
        sel = mask & (lab == code)
        a[sel, :3] = rgb[sel]
        a[sel, 3] = 255
        if key == "leg_l":
            t, f0, f1 = LEG_L_STRETCH
            ys = np.arange(H)
            src_y = np.where(ys >= t, t + (ys - t) * (f0 - t) / (f1 - t), ys).round().astype(int)
            a = a[np.clip(src_y, 0, H - 1)]
        if key == "leg_r":
            a = np.roll(a, LEG_R_SHIFT, axis=0)
        layers[key] = a
    alpha_all = np.maximum.reduce([l[..., 3] for l in layers.values()])
    ys, xs = np.nonzero(alpha_all)
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1

    scale = (TH - FOOT_ROOM - TOP_ROOM) / (y1 - y0)
    scale = min(scale, (TW - 1) / (x1 - x0))
    fw, fh = round((x1 - x0) * scale), round((y1 - y0) * scale)
    ox, oy = (TW - fw) // 2, TH - FOOT_ROOM - fh
    cov, col = {}, {}
    for key, a in layers.items():
        im = Image.fromarray(a[y0:y1, x0:x1], "RGBA").convert("RGBa")
        im = im.resize((fw, fh), Image.Resampling.BOX).convert("RGBA")
        rgb_s = im.convert("RGB").filter(ImageFilter.UnsharpMask(radius=1, percent=45, threshold=2))
        rgb_s.putalpha(im.getchannel("A"))
        arr = np.zeros((TH, TW, 4), float)
        arr[oy:oy + fh, ox:ox + fw] = np.array(rgb_s, float)
        cov[key], col[key] = arr[..., 3] / 255.0, arr[..., :3]
    opaque = sum(cov.values()) >= 0.5
    prio = {"leg_l": 0.0, "leg_r": 0.0, "torso": 0.05, "head": 0.1, "arm_l": 0.12, "arm_r": 0.12}
    best = np.argmax(np.stack([cov[k] + prio[k] * (cov[k] > 0.2) for k in PART_ORDER]), 0)
    grids = {}
    for i, key in enumerate(PART_ORDER):
        sel = opaque & (best == i)
        idx = np.zeros((TH, TW), int)
        if sel.any():
            d = ((to_lab(col[key][sel])[:, None, :] - pal_lab[None]) ** 2).sum(-1)
            idx[sel] = d.argmin(1) + 1
        grids[key] = despeckle(idx)
    outline(grids)
    underpaint(grids)
    shadow = np.zeros((TH, TW), int)
    sw, sh = max(6, round(fw * 0.5)), 3
    cx, cy = TW / 2 - 0.5, TH - FOOT_ROOM
    for y in range(TH):
        for x in range(TW):
            if ((x - cx) / (sw / 2)) ** 2 + ((y - cy) / (sh / 2)) ** 2 <= 1:
                shadow[y, x] = 1
    grids["shadow"] = shadow
    write_lua(out_path, pal, grids, shared)


def despeckle(g):
    """Remove pixels soltos: cor de material isolado ou tom cercado por um único tom."""
    mat = np.zeros(len(KEYS), int)
    i = 1
    for m, (_n, keys, _r, _f) in enumerate(MATERIALS):
        for _k in keys:
            mat[i] = m
            i += 1
    out = g.copy()
    h, w = g.shape
    for y in range(h):
        for x in range(w):
            v = g[y, x]
            if v == 0:
                continue
            n8 = [g[y + dy, x + dx] for dy in (-1, 0, 1) for dx in (-1, 0, 1)
                  if (dx or dy) and 0 <= y + dy < h and 0 <= x + dx < w and g[y + dy, x + dx] > 0]
            n4 = [g[y + dy, x + dx] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
                  if 0 <= y + dy < h and 0 <= x + dx < w and g[y + dy, x + dx] > 0]
            if len(n8) >= 5 and not any(mat[n] == mat[v] for n in n8):
                vals, counts = np.unique(n8, return_counts=True)
                out[y, x] = vals[counts.argmax()]
            elif len(n4) == 4 and len(set(n4)) == 1 and n4[0] != v and mat[n4[0]] == mat[v]:
                out[y, x] = n4[0]
    return out


def outline(grids):
    """Contorno interno de 1 px com a cor mais escura (índice 1)."""
    owner = np.full((TH, TW), -1)
    for i, k in enumerate(PART_ORDER):
        owner[grids[k] > 0] = i
    torso, legs = PART_ORDER.index("torso"), (0, 1)
    for k in PART_ORDER:
        g = grids[k]
        new = g.copy()
        for y in range(TH):
            for x in range(TW):
                if g[y, x] == 0:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    o = owner[ny, nx] if 0 <= nx < TW and 0 <= ny < TH else -1
                    edge = o == -1
                    if k.startswith("arm") and (o == torso or o in legs):
                        edge = True
                    if k == "head" and o == torso and dy == 1:
                        edge = True  # queixo sobre a gola
                    if k == "leg_r" and o == 0 and dx == -1:
                        edge = True
                    if edge:
                        new[y, x] = 1
                        break
        grids[k] = new


def underpaint(grids):
    """Pinta por baixo: tronco sob braços e cabeça, pernas sob o tronco (aparecem na animação)."""
    t = grids["torso"]
    for _ in range(2):
        src = t.copy()
        for part in ("arm_l", "arm_r", "head"):
            a = grids[part]
            for y, x in zip(*np.nonzero((a > 0) & (src == 0))):
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    ny, nx = y + dy, x + dx
                    if 0 <= ny < TH and 0 <= nx < TW and src[ny, nx] > 0:
                        t[y, x] = src[ny, nx]
                        break
    for leg in ("leg_l", "leg_r"):
        g = grids[leg]
        for _ in range(3):
            src = g.copy()
            for y, x in zip(*np.nonzero((src == 0) & (t > 0))):
                if y + 1 < TH and src[y + 1, x] > 0:
                    g[y, x] = src[y + 1, x]


def write_lua(path, pal, grids, shared):
    shared_idx = {i for i, _ in shared}
    out = ["-- Letra de cada cor: posição na string = índice da paleta ('.' = 0, transparente)",
           'local KEYS = "%s"' % KEYS, "local PALETTE = {", '  "000000", -- 0 . transparente']
    i = 1
    for name, keys, _r, _f in MATERIALS:
        for k in keys:
            tag = " (protagonista)" if i - 1 in shared_idx else ""
            out.append('  "%02x%02x%02x", -- %d %s %s%s' % (*pal[i - 1], i, k, name, tag))
            i += 1
    out += ["}", "local BASES = {", '  ["%dx%d"] = {' % (TW, TH),
            "    w = %d, h = %d, amp = 1," % (TW, TH)]
    for key in ["shadow"] + PART_ORDER:
        out.append("    %s = {" % key)
        for row in grids[key]:
            out.append('      "%s",' % "".join(KEYS[v] for v in row))
        out.append("    },")
    out += ["  },", "}"]
    with open(path, "w", encoding="utf-8") as f:
        f.write("\n".join(out) + "\n")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3])
