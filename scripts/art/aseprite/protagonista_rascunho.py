"""Rascunho dos dados do protagonista a partir da referência do dono.

Lê art-source/raw/referencias/protagonista_ref_01.png (fundo magenta), separa as
partes (tronco, pernas, braço da arma, braço da lanterna), põe as pernas em
posição neutra, reduz para 24x32, 32x48 e 48x64, quantiza numa paleta de 31 cores
tirada da referência e aplica contorno de 1 px. Grava um bloco de dados Lua de
RASCUNHO no caminho pedido. A limpeza à mão é feita depois, direto no bloco de
dados de protagonista.lua (a fonte da verdade); este script nunca o sobrescreve.

Uso: python3 -I protagonista_rascunho.py <referencia.png> <saida_rascunho.lua>
Determinístico: mesma entrada, mesma saída.
"""
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SIZES = [(24, 32), (32, 48), (48, 64)]
PART_ORDER = ["leg_l", "leg_r", "torso", "arm_gun", "arm_light"]  # de trás p/ frente
# px da referência: pés no mesmo nível (posição neutra). A perna da arma desce e
# ganha um prolongamento no topo (LEG_L_EXT) para não abrir buraco sob a jaqueta.
LEG_SHIFT = {"leg_l": 60, "leg_r": -160}
LEG_L_EXT = (1080, 795)  # (y inicial, x mínimo) do prolongamento

# Polígonos em coordenadas da referência (2000x2000).
POLY = {
    "arm_gun": [(500, 560), (735, 560), (715, 800), (705, 880), (695, 1000),
                (700, 1060), (720, 1100), (720, 1500), (500, 1500)],
    "arm_light": [(1225, 540), (1520, 540), (1520, 1500), (1290, 1500),
                  (1290, 1100), (1285, 1000), (1270, 880), (1255, 800)],
}
LEG_TOP = 1150
CROTCH_X = 1003


def figure_mask(rgb):
    r, g, b = (rgb[..., i].astype(int) for i in range(3))
    bg = (r > 140) & (b > 140) & (g < np.minimum(r, b) - 35)
    # feixe de luz rosado abaixo da lanterna
    yy, xx = np.mgrid[0:rgb.shape[0], 0:rgb.shape[1]]
    beam = (yy > 1352) & (xx > 1180) & (r > 200) & (b > 180)
    return ~(bg | beam)


def labels(shape):
    lab = np.zeros(shape, np.uint8)  # 0 tronco, 1 leg_l, 2 leg_r, 3 arm_gun, 4 arm_light
    yy, xx = np.mgrid[0:shape[0], 0:shape[1]]
    legs = yy >= LEG_TOP
    lab[legs & (xx < CROTCH_X)] = 1
    lab[legs & (xx >= CROTCH_X)] = 2
    for code, key in ((3, "arm_gun"), (4, "arm_light")):
        im = Image.new("L", (shape[1], shape[0]), 0)
        ImageDraw.Draw(im).polygon(POLY[key], fill=1)
        lab[np.array(im) == 1] = code
    return lab


# Materiais: (nome, letras da paleta do escuro ao claro, retângulos da referência, filtro)
MATERIALS = [
    ("contorno", "#", [(560, 300, 1440, 1800)], "outline"),
    ("cabelo", "hij", [(870, 270, 1100, 460)], "dark"),
    ("pele", "stuv", [(900, 470, 1060, 640), (560, 1080, 690, 1180), (1300, 1090, 1430, 1220)], "skin"),
    ("jaqueta", "12345", [(580, 600, 720, 1050), (1270, 600, 1440, 1050), (1100, 700, 1240, 1100)], "olive"),
    ("camiseta", "cde", [(930, 680, 1050, 1040)], "any"),
    ("calça", "klmn", [(750, 1200, 1000, 1450), (1050, 1300, 1230, 1600)], "any"),
    ("bota", "bfg", [(720, 1450, 900, 1580), (1110, 1650, 1250, 1800)], "any"),
    ("couro", "RST", [(720, 950, 790, 1100), (800, 880, 1000, 930), (930, 800, 1050, 880)], "leather"),
    ("metal", "GHI", [(585, 1150, 645, 1370), (1310, 1200, 1390, 1320)], "gray"),
    ("lente", "YZ", [(1320, 1325, 1375, 1355)], "bright"),
]
KEYS = "." + "".join(m[1] for m in MATERIALS)  # posição = índice da paleta


def palette_from(rgb, mask):
    r, g, b = (rgb[..., i].astype(int) for i in range(3))
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    sat = np.max(rgb, -1).astype(int) - np.min(rgb, -1)
    filters = {
        "outline": lum < 26,
        "dark": lum < 70,
        "skin": (r - b > 45) & (r > g) & (lum > 70),
        "olive": (g >= b) & (lum > 35) & (sat > 8),
        "any": lum > 0,
        "leather": (r - b > 25) & (lum < 120) & (lum > 35),
        "gray": (sat < 22),
        "bright": lum > 150,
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
            c = np.median(px, 0).round().astype(int)
            pal.append(c)
            continue
        strip = Image.fromarray(px.reshape(1, -1, 3).astype(np.uint8))
        q = strip.quantize(colors=len(keys), method=Image.Quantize.MEDIANCUT,
                           dither=Image.Dither.NONE)
        cs = np.array(q.getpalette()[:3 * len(keys)]).reshape(-1, 3)
        cs = cs[np.argsort(cs @ np.array([0.299, 0.587, 0.114]))]
        pal.extend(cs)
    return np.array(pal)


def to_lab(c):
    c = c / 255.0
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    m = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
    xyz = c @ m.T / np.array([0.9505, 1.0, 1.089])
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]),
                     200 * (f[..., 1] - f[..., 2])], -1)


def main(ref_path, out_path):
    rgb = np.array(Image.open(ref_path).convert("RGB"))
    mask = figure_mask(rgb)
    pal = palette_from(rgb, mask)
    pal_lab = to_lab(pal.astype(float))
    lab = labels(mask.shape)

    # camadas RGBA por parte na referência, com pernas deslocadas
    H, W = mask.shape
    layers = {}
    for code, key in enumerate(["torso", "leg_l", "leg_r", "arm_gun", "arm_light"]):
        a = np.zeros((H, W, 4), np.uint8)
        sel = mask & (lab == code)
        if key == "leg_l":
            yy, xx = np.mgrid[0:H, 0:W]
            sel |= mask & (lab == 0) & (yy >= LEG_L_EXT[0]) & (xx >= LEG_L_EXT[1]) & (xx < CROTCH_X)
        a[sel, :3] = rgb[sel]
        a[sel, 3] = 255
        if key in LEG_SHIFT:
            a = np.roll(a, LEG_SHIFT[key], axis=0)
        layers[key] = a
    alpha_all = np.maximum.reduce([l[..., 3] for l in layers.values()])
    ys, xs = np.nonzero(alpha_all)
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1

    blocks = []
    for (tw, th) in SIZES:
        foot_room = 1 if th <= 32 else 2  # espaço da sombra abaixo dos pés
        scale = (th - foot_room) / (y1 - y0)
        scale = min(scale, (tw - 1) / (x1 - x0))
        fw, fh = round((x1 - x0) * scale), round((y1 - y0) * scale)
        ox, oy = (tw - fw) // 2, th - foot_room - fh
        cov, col = {}, {}
        for key, a in layers.items():
            im = Image.fromarray(a[y0:y1, x0:x1], "RGBA").convert("RGBa")
            im = im.resize((fw, fh), Image.Resampling.BOX).convert("RGBA")
            # realce leve para recuperar contraste perdido na redução
            rgb_s = im.convert("RGB").filter(ImageFilter.UnsharpMask(radius=1, percent=45, threshold=2))
            rgb_s.putalpha(im.getchannel("A"))
            im = rgb_s
            arr = np.zeros((th, tw, 4), float)
            arr[oy:oy + fh, ox:ox + fw] = np.array(im, float)
            cov[key], col[key] = arr[..., 3] / 255.0, arr[..., :3]
        total = sum(cov.values())
        opaque = total >= 0.5
        prio = {"leg_l": 0.0, "leg_r": 0.0, "torso": 0.05, "arm_gun": 0.12, "arm_light": 0.12}
        best = np.argmax(np.stack([cov[k] + prio[k] * (cov[k] > 0.2) for k in PART_ORDER]), 0)
        grids = {}
        for i, key in enumerate(PART_ORDER):
            sel = opaque & (best == i)
            idx = np.zeros((th, tw), int)
            if sel.any():
                d = ((to_lab(col[key][sel])[:, None, :] - pal_lab[None]) ** 2).sum(-1)
                idx[sel] = d.argmin(1) + 1
            grids[key] = idx
        for key in PART_ORDER:
            grids[key] = despeckle(grids[key])
        outline(grids, opaque)
        underpaint(grids)
        shadow = np.zeros((th, tw), int)
        sw = max(6, round(fw * 0.55)); sh = 2 if th <= 32 else 3
        cx, cy = tw / 2 - 0.5, th - foot_room - 0.5 + (0 if th <= 32 else 0.5)
        for y in range(th):
            for x in range(tw):
                if ((x - cx) / (sw / 2)) ** 2 + ((y - cy) / (sh / 2)) ** 2 <= 1:
                    shadow[y, x] = 1
        grids["shadow"] = shadow
        blocks.append(((tw, th), grids))
    write_lua(out_path, pal, blocks)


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


def outline(grids, opaque):
    """Contorno interno de 1 px com a cor mais escura (índice 1)."""
    owner = np.full(opaque.shape, -1)
    for i, k in enumerate(PART_ORDER):
        owner[grids[k] > 0] = i
    h, w = opaque.shape
    for i, k in enumerate(PART_ORDER):
        g = grids[k]
        new = g.copy()
        for y in range(h):
            for x in range(w):
                if g[y, x] == 0:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    o = owner[ny, nx] if 0 <= nx < w and 0 <= ny < h else -1
                    edge = o == -1
                    if k == "arm_gun" and o == 2 and dx == 1: edge = True
                    if k == "arm_light" and o == 2 and dx == -1: edge = True
                    if k.startswith("arm") and o in (0, 1): edge = True
                    if k == "leg_r" and o == 0 and dx == -1: edge = True
                    if edge:
                        new[y, x] = 1
                        break
        grids[k] = new


def underpaint(grids):
    """Pinta por baixo: tronco sob os braços e pernas sob o tronco (aparecem na animação)."""
    t = grids["torso"]
    for _ in range(2):
        src = t.copy()
        for arm in ("arm_gun", "arm_light"):
            a = grids[arm]
            for y, x in zip(*np.nonzero((a > 0) & (src == 0))):
                for dx, dy in ((1, 0), (-1, 0), (0, -1), (0, 1)):
                    ny, nx = y + dy, x + dx
                    if 0 <= ny < t.shape[0] and 0 <= nx < t.shape[1] and src[ny, nx] > 0:
                        t[y, x] = src[ny, nx]
                        break
    for leg in ("leg_l", "leg_r"):
        g = grids[leg]
        for _ in range(3):
            src = g.copy()
            for y, x in zip(*np.nonzero((src == 0) & (t > 0))):
                if y + 1 < g.shape[0] and src[y + 1, x] > 0:
                    g[y, x] = src[y + 1, x]


def write_lua(path, pal, blocks):
    out = ["-- Letra de cada cor: posição na string = índice da paleta ('.' = 0, transparente)",
           'local KEYS = "%s"' % KEYS, "local PALETTE = {", '  "000000", -- 0 . transparente']
    i = 1
    for name, keys, _r, _f in MATERIALS:
        for k in keys:
            out.append('  "%02x%02x%02x", -- %d %s %s' % (*pal[i - 1], i, k, name))
            i += 1
    out.append("}")
    out.append("local BASES = {")
    for (tw, th), grids in blocks:
        out.append('  ["%dx%d"] = {' % (tw, th))
        out.append("    w = %d, h = %d, amp = %d," % (tw, th, 2 if th >= 64 else 1))
        for key in ["shadow"] + PART_ORDER:
            out.append("    %s = {" % key)
            for row in grids[key]:
                out.append('      "%s",' % "".join(KEYS[v] for v in row))
            out.append("    },")
        out.append("  },")
    out.append("}")
    with open(path, "w", encoding="utf-8") as f:
        f.write("\n".join(out) + "\n")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
