"""Kit de cenário isométrico v2: estrada, lanchonete, motel e deslizamento (T-066, decisões 2, 32, 33, 35, 37).

Substitui o kit v1 (T-051, reprovado). Gera, só por código (Python + Pillow + numpy), as peças
listadas em docs/arte-kit-iso.md: chão (com variações e decalques), paredes em blocos na borda
da célula, telhados, objetos e vegetação, na projeção 2:1 do jogo (src/match/iso/iso_math.gd):
mundo (x, y, z) -> tela (x - y, (x + y) / 2 - z). Célula do mundo de 16 px = losango 32 x 16.

Escala (personagem 32x48 em quadro 48x48 tem ~47 px de altura, ~1,75 m): 1 m ~ 27 px de altura;
célula ~ 0,6 m. Andar = 76 px (1,6 personagem); porta 58 px; carro 7 x 3 células (112 x 48 px
do mundo, ~2,5 personagens de comprimento na tela); motel 2 andares (152 px) e lanchonete 98 px.

Peças de caixas (Box) são renderizadas com z-buffer (numpy): tampa, face +y e face +x de cada
caixa; a cor vem da função de material (rampa, nível) por pixel. Vegetação e pedras são
desenhadas em 2D (bolhas e camadas com luz do alto à esquerda). Cores só da PALETA.

Saída:
  assets/tiles/iso/<peca>.png          uma imagem por peça
  assets/tiles/iso/kit_iso.json        manifesto: tamanho, âncora, células, altura, caixa...
  art-source/iso/tiles/paleta_estrada_lanchonete_motel.gpl   paleta para o Aseprite
  --previa <pasta>: montagens (motel + lanchonete + estacionamento + estrada; deslizamento),
                    corte sem telhados e fachadas, recortes x3 e folha com todas as peças

Determinístico: mesma entrada, mesma saída.

Uso: python3 -I scripts/art/iso/gerar_cenario_iso.py [--saida <pasta>] [--paleta <pasta>]
                                                      [--previa <pasta>]
"""
import argparse
import json
import math
import os
import sys

sys.dont_write_bytecode = True

import numpy as np  # noqa: E402
from PIL import Image, ImageDraw  # noqa: E402

CELL = 16
TILE_W, TILE_H = 32, 16
WALL_T = 4  # espessura da parede (px do mundo), na borda de trás da célula
ANDAR = 76  # altura de um andar
DOOR_H = 58  # vão da porta
MOTEL_H = 2 * ANDAR  # fachada do motel (2 andares)
LANCH_H = 98  # fachada da lanchonete (com platibanda)
LANCH_ROOF = 86  # topo da laje da lanchonete
LANCH_INT_H = 84
ROOF_EAVE = 156  # beiral do telhado do motel
MOTEL_DEPTH = 6  # profundidade (células) do módulo de telhado do motel
Z_BALCAO = 28
Z_RECEPCAO = 30  # balcão da recepção do motel (~1,1 m)

# Paleta da região (40 cores). Sem vermelho (só sangue e olhos, nos personagens).
PALETA = [
    ("contorno", "1c1a17"),
    ("asfalto 0", "2e2f2d"), ("asfalto 1", "3a3b38"), ("asfalto 2", "474844"),
    ("asfalto 3", "555651"), ("asfalto 4", "64645e"),
    ("concreto 0", "77746a"), ("concreto 1", "8f8b7f"), ("concreto 2", "a8a395"),
    ("concreto 3", "c1bcab"),
    ("terra 0", "3b2b20"), ("terra 1", "54402e"), ("terra 2", "6e563d"), ("terra 3", "8a6f50"),
    ("verde 0", "1b2214"), ("verde 1", "26301b"), ("verde 2", "344123"), ("verde 3", "45552c"),
    ("verde 4", "5a6b36"), ("verde 5", "72814a"),
    ("creme 0", "7d715a"), ("creme 1", "9c8f70"), ("creme 2", "b8ab88"), ("creme 3", "d2c6a2"),
    ("marrom 0", "2f221c"), ("marrom 1", "45312a"), ("marrom 2", "5c4234"), ("marrom 3", "76563f"),
    ("azul 0", "2c3d52"), ("azul 1", "3f5670"), ("azul 2", "587594"),
    ("vidro 0", "1f282e"), ("vidro 1", "34444e"), ("vidro 2", "6c8290"),
    ("ambar 0", "7d6128"), ("ambar 1", "b38f3a"), ("ambar 2", "dcbc5c"),
    ("laranja 0", "a65a26"), ("laranja 1", "d9853a"),
    ("branco", "ece8da"),
]
_P = dict(PALETA)
RAMPS = {
    "asf": [_P[f"asfalto {i}"] for i in range(5)],
    "conc": [_P["asfalto 4"]] + [_P[f"concreto {i}"] for i in range(4)] + [_P["branco"]],
    "terra": [_P[f"terra {i}"] for i in range(4)],
    "verde": [_P[f"verde {i}"] for i in range(6)],
    "creme": [_P[f"creme {i}"] for i in range(4)] + [_P["branco"]],
    "marrom": [_P[f"marrom {i}"] for i in range(4)],
    "azul": [_P[f"azul {i}"] for i in range(3)] + [_P["vidro 2"]],
    "vidro": [_P[f"vidro {i}"] for i in range(3)],
    "ambar": [_P[f"ambar {i}"] for i in range(3)],
    "laranja": [_P["terra 2"], _P["laranja 0"], _P["laranja 1"]],
    "branco": [_P["concreto 2"], _P["concreto 3"], _P["branco"]],
    "escuro": [_P["contorno"], _P["asfalto 0"]],
}
OUTLINE = _P["contorno"]


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def rnd(*v):
    """Ruído fixo em [0, 1) a partir de inteiros (FNV-1a)."""
    h = 2166136261
    for x in v:
        h = ((h ^ (int(x) & 0xFFFFFFFF)) * 16777619) & 0xFFFFFFFF
    h ^= h >> 13
    h = (h * 0x5BD1E995) & 0xFFFFFFFF
    h ^= h >> 15
    return h / 4294967296.0


def vnoise(x, y, seed, period=None):
    """Ruído de valor suave (bilinear); com period, repete (tile sem emenda)."""
    i, j = math.floor(x), math.floor(y)
    fx, fy = x - i, y - j
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)

    def g(a, b):
        if period:
            a, b = a % period, b % period
            if a == 0 or b == 0:  # borda comum a todas as variações
                return rnd(a, b, 777)
        return rnd(a, b, seed)
    return (g(i, j) * (1 - fx) * (1 - fy) + g(i + 1, j) * fx * (1 - fy) +
            g(i, j + 1) * (1 - fx) * fy + g(i + 1, j + 1) * fx * fy)


def C(ramp, lvl):
    """Material constante; tampa um tom acima."""
    return lambda k, L, A, z: (ramp, lvl + 1 if k == "top" else lvl)


def seg_dist(px, py, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy + 1e-9)))
    return math.hypot(px - ax - t * dx, py - ay - t * dy)


def crack_paths(seed, x0, y0, length, n_branch, bounds):
    """Rachadura ramificada (passeio aleatório fixo): lista de segmentos."""
    segs = []
    stack = [(x0, y0, rnd(seed, 1) * 6.28, length, 0)]
    k = 0
    while stack:
        x, y, ang, ln, depth = stack.pop()
        steps = int(ln / 2.5)
        for s in range(steps):
            k += 1
            ang += (rnd(seed, k, 2) - 0.5) * 1.2
            nx, ny = x + math.cos(ang) * 2.5, y + math.sin(ang) * 2.5
            if not (bounds[0] <= nx <= bounds[2] and bounds[1] <= ny <= bounds[3]):
                break
            segs.append((x, y, nx, ny, depth))
            if depth < 2 and rnd(seed, k, 3) < n_branch:
                stack.append((nx, ny, ang + (rnd(seed, k, 4) - 0.5) * 2.4, ln * 0.45, depth + 1))
            x, y = nx, ny
    return segs


# Fonte 3 x 5 (letreiros e placas)
FONT = {
    "A": ["010", "101", "111", "101", "101"], "B": ["110", "101", "110", "101", "110"],
    "C": ["011", "100", "100", "100", "011"], "D": ["110", "101", "101", "101", "110"],
    "E": ["111", "100", "110", "100", "111"], "F": ["111", "100", "110", "100", "100"],
    "G": ["011", "100", "101", "101", "011"], "H": ["101", "101", "111", "101", "101"],
    "I": ["111", "010", "010", "010", "111"], "L": ["100", "100", "100", "100", "111"],
    "M": ["101", "111", "111", "101", "101"], "N": ["110", "101", "101", "101", "101"],
    "O": ["010", "101", "101", "101", "010"], "R": ["110", "101", "110", "101", "101"],
    "S": ["011", "100", "010", "001", "110"], "T": ["111", "010", "010", "010", "010"],
    "U": ["101", "101", "101", "101", "111"], "V": ["101", "101", "101", "101", "010"],
    "0": ["111", "101", "101", "101", "111"], "1": ["010", "110", "010", "010", "111"],
    "2": ["110", "001", "010", "100", "111"], "3": ["110", "001", "010", "001", "110"],
    "4": ["101", "101", "111", "001", "001"], "5": ["111", "100", "110", "001", "110"],
    "6": ["011", "100", "111", "101", "111"], "7": ["111", "001", "010", "010", "010"],
    "8": ["111", "101", "111", "101", "111"], "9": ["111", "101", "111", "001", "110"],
    " ": ["000"] * 5,
    "K": ["101", "101", "110", "101", "101"], "Ç": ["011", "100", "100", "100", "011"],  # Ç: cedilha à parte
}


def text_width(s, scale=1):
    return (len(s) * 4 - 1) * scale


def text_on(s, u, v, scale=1):
    """Pixel (u, v) do texto s (u da esquerda, v de cima, em px) aceso?"""
    if u < 0 or v < 0:
        return False
    u, v = int(u // scale), int(v // scale)
    ci, cu = divmod(u, 4)
    if ci >= len(s) or cu == 3 or v >= 5:
        return False
    return FONT.get(s[ci], FONT[" "])[v][cu] == "1"


# --------------------------------------------------------------------------------------
# Renderização de caixas (z-buffer em numpy)
# --------------------------------------------------------------------------------------

class Box:
    """Caixa local da peça: L (comprimento), A (largura), z (altura).
    mat(k, L, A, z) -> (rampa, nível) ou None (transparente); k em 'top', 'side' (normal +A),
    'end' (normal +L)."""

    def __init__(self, l0, a0, z0, l1, a1, z1, mat):
        self.l0, self.a0, self.z0, self.l1, self.a1, self.z1 = l0, a0, z0, l1, a1, z1
        self.mat = mat if callable(mat) else C(*mat)


FACE_ADJ = (0, 0, -1)  # tampa, face +y, face +x (um tom abaixo: luz da esquerda)


def footprint_bounds(cw, ch):
    return -CELL * ch, CELL * cw, 0, CELL // 2 * (cw + ch)


def render(boxes, cw, ch, orient="x", outline=False):
    """Imagem RGBA e âncora (pixel do canto (0, 0, 0) do mundo). Inclui o losango das células."""
    wb = []
    for b in boxes:
        if orient == "x":
            wb.append((b.l0, b.a0, b.z0, b.l1, b.a1, b.z1, b))
        else:
            wb.append((b.a0, b.l0, b.z0, b.a1, b.l1, b.z1, b))
    fx0, fx1, fy0, fy1 = footprint_bounds(cw, ch)
    minsx = min([fx0] + [x0 - y1 for x0, y0, z0, x1, y1, z1, _ in wb])
    maxsx = max([fx1] + [x1 - y0 for x0, y0, z0, x1, y1, z1, _ in wb])
    minsy = min([fy0] + [(x0 + y0) / 2 - z1 for x0, y0, z0, x1, y1, z1, _ in wb])
    maxsy = max([fy1] + [(x1 + y1) / 2 - z0 for x0, y0, z0, x1, y1, z1, _ in wb])
    ax, ay = -math.floor(minsx), -math.floor(minsy)
    W, H = math.ceil(maxsx) + ax, math.ceil(maxsy) + ay
    dep = np.full((H, W), -1e9)
    bid = np.full((H, W), -1, dtype=np.int32)
    face = np.zeros((H, W), dtype=np.int8)
    PX, PY, PZ = np.zeros((H, W)), np.zeros((H, W)), np.zeros((H, W))
    for n, (x0, y0, z0, x1, y1, z1, b) in enumerate(wb):
        px0 = max(0, math.floor(ax + x0 - y1))
        px1 = min(W, math.ceil(ax + x1 - y0))
        py0 = max(0, math.floor(ay + (x0 + y0) / 2 - z1))
        py1 = min(H, math.ceil(ay + (x1 + y1) / 2 - z0))
        if px1 <= px0 or py1 <= py0:
            continue
        SX, SY = np.meshgrid(np.arange(px0, px1) + 0.5 - ax, np.arange(py0, py1) + 0.5 - ay)
        sl = (slice(py0, py1), slice(px0, px1))
        cands = []
        s = SY + z1
        X, Y = s + SX / 2, s - SX / 2
        cands.append((0, (X >= x0) & (X < x1) & (Y >= y0) & (Y < y1), X, Y, np.full_like(X, z1)))
        if z1 > z0:
            X = SX + y1
            Z = (X + y1) / 2 - SY
            cands.append((1, (X >= x0) & (X < x1) & (Z >= z0) & (Z < z1), X, np.full_like(X, y1 - 1e-3), Z))
            Y = x1 - SX
            Z = (x1 + Y) / 2 - SY
            cands.append((2, (Y >= y0) & (Y < y1) & (Z >= z0) & (Z < z1), np.full_like(Y, x1 - 1e-3), Y, Z))
        for f, m, X, Y, Z in cands:
            D = X + Y + Z
            w = m & (D > dep[sl])
            if not w.any():
                continue
            dep[sl][w] = D[w]
            bid[sl][w] = n
            face[sl][w] = f
            PX[sl][w], PY[sl][w], PZ[sl][w] = X[w], Y[w], Z[w]
    img = np.zeros((H, W, 4), dtype=np.uint8)
    keys = ({0: "top", 1: "side", 2: "end"} if orient == "x" else {0: "top", 1: "end", 2: "side"})
    ys, xs = np.nonzero(bid >= 0)
    for py, px in zip(ys.tolist(), xs.tolist()):
        b = wb[bid[py, px]][6]
        f = int(face[py, px])
        x, y, z = PX[py, px], PY[py, px], PZ[py, px]
        L, A = (x, y) if orient == "x" else (y, x)
        c = b.mat(keys[f], L, A, z)
        if c is None:
            continue
        ramp = RAMPS[c[0]]
        lvl = max(0, min(len(ramp) - 1, c[1] + FACE_ADJ[f]))
        img[py, px] = rgb(ramp[lvl]) + (255,)
    if outline:
        img = outline_img(img)
    return img, (ax, ay)


def outline_img(img):
    a = img[:, :, 3] > 0
    edge = np.zeros_like(a)
    edge[1:, :] |= a[1:, :] & ~a[:-1, :]
    edge[:-1, :] |= a[:-1, :] & ~a[1:, :]
    edge[:, 1:] |= a[:, 1:] & ~a[:, :-1]
    edge[:, :-1] |= a[:, :-1] & ~a[:, 1:]
    edge[0, :] |= a[0, :]
    edge[-1, :] |= a[-1, :]
    edge[:, 0] |= a[:, 0]
    edge[:, -1] |= a[:, -1]
    out = img.copy()
    out[edge] = rgb(OUTLINE) + (255,)
    return out


# --------------------------------------------------------------------------------------
# Sprites 2D (vegetação, pedras): canvas com a área das células e margens
# --------------------------------------------------------------------------------------

class Canvas:
    def __init__(self, cw, ch, up, margin=0, down=0):
        self.W = CELL * (cw + ch) + 2 * margin
        self.H = CELL // 2 * (cw + ch) + up + down
        self.ax, self.ay = CELL * ch + margin, up
        self.img = np.zeros((self.H, self.W, 4), dtype=np.uint8)
        self.zb = np.full((self.H, self.W), -1e9)
        self.cw, self.ch = cw, ch

    def screen(self, x, y, z=0.0):
        return self.ax + x - y, self.ay + (x + y) / 2 - z

    def put(self, mask, lvl_map, ramp, depth=None):
        """Pinta onde mask, nível lvl_map (array int) da rampa; depth opcional (z-buffer)."""
        r = RAMPS[ramp]
        lv = np.clip(lvl_map, 0, len(r) - 1)
        if depth is not None:
            mask = mask & (depth > self.zb)
            self.zb[mask] = depth[mask]
        for i, h in enumerate(r):
            m = mask & (lv == i)
            if m.any():
                self.img[m] = rgb(h) + (255,)

    def grid(self):
        return np.meshgrid(np.arange(self.W) + 0.5, np.arange(self.H) + 0.5)


def noise_grid(W, H, seed, scale=1):
    """Ruído fixo por pixel (array H x W em [0, 1))."""
    ys, xs = np.mgrid[0:H, 0:W]
    xs, ys = xs // scale, ys // scale
    h = (xs.astype(np.uint64) * np.uint64(73856093)) ^ (ys.astype(np.uint64) * np.uint64(19349663)) ^ np.uint64(seed * 83492791 & 0xFFFFFFFF)
    h = (h ^ (h >> np.uint64(13))) * np.uint64(0x5BD1E995) & np.uint64(0xFFFFFFFF)
    h ^= h >> np.uint64(15)
    return (h & np.uint64(0xFFFF)).astype(np.float64) / 65536.0


def blob_layer(cv, spheres, ramp, seed, base_lvl, spread, rough=0.35, facets=0, depth_bias=0.0):
    """Bolhas (esferas na tela): cx, cy, r. Luz do alto à esquerda. facets > 0: pedra facetada."""
    X, Y = cv.grid()
    N = noise_grid(cv.W, cv.H, seed)
    N2 = noise_grid(cv.W, cv.H, seed + 1, 2)
    for si, (cx, cy, r) in enumerate(spheres):
        d2 = (X - cx) ** 2 + (Y - cy) ** 2
        m = d2 < r * r
        if not m.any():
            continue
        if facets:
            # normal do ponto de semente mais perto (faces planas)
            pts = [(cx + (rnd(seed, si, k, 1) - 0.5) * 1.6 * r, cy + (rnd(seed, si, k, 2) - 0.5) * 1.6 * r)
                   for k in range(facets)]
            best = np.full(X.shape, 1e9)
            QX, QY = np.zeros_like(X), np.zeros_like(Y)
            for qx, qy in pts:
                dd = (X - qx) ** 2 + (Y - qy) ** 2
                w = dd < best
                best[w] = dd[w]
                QX[w], QY[w] = qx, qy
            nx, ny = (QX - cx) / r, (QY - cy) / r
        else:
            nx, ny = (X - cx) / r, (Y - cy) / r
        nz = np.sqrt(np.clip(1 - nx * nx - ny * ny, 0, 1))
        shade = -0.55 * nx - 0.45 * ny + 0.7 * nz
        shade = shade + (N - 0.5) * rough + (N2 - 0.5) * rough * 0.6
        lvl = np.round(base_lvl + shade * spread).astype(int)
        depth = cy + np.sqrt(np.clip(r * r - d2, 0, None)) * 0.5 + depth_bias
        cv.put(m, lvl, ramp, depth)


def canvas_piece(cv, outline=True):
    img = cv.img
    if outline:
        img = outline_img(img)
    return img, (cv.ax, cv.ay)


# --------------------------------------------------------------------------------------
# Chão (1 célula, tampa em z 0; coordenadas L, A em 0..16)
# --------------------------------------------------------------------------------------

def tile_screen(L, A):
    return L - A, (L + A) / 2


def asphalt(seed, cracks=(), patch=None, puddle=None, oil=None, lines=(), mud=0.0):
    """Asfalto: base sem emenda + rachaduras, remendo, poça, óleo, faixas e lama."""
    crack_segs = []
    for c in cracks:
        crack_segs += crack_paths(*c, (0, 0, 16, 16))

    def m(k, L, A, z):
        sx, sy = tile_screen(L, A)
        i, j = int(sx * 1), int(sy * 2)
        n = vnoise(L / 4, A / 4, seed, period=4)
        r = rnd(i, j, seed)
        lvl = 3
        if r < 0.07:
            lvl = 2
        elif r > 0.965:
            lvl = 4
        for ln in lines:  # (A0, A1, rampa, nível, tracejada)
            a0, a1, ramp, lv, dash = ln
            if a0 <= A < a1 and (not dash or (L % 16) < 9):
                if rnd(i, j, 21) < 0.18 or (n < 0.2 and rnd(i, j, 22) < 0.5):
                    return ("asf", 3)  # tinta gasta
                return (ramp, lv)
        if puddle:
            cx, cy, rx, ry = puddle
            d = ((L - cx) / rx) ** 2 + ((A - cy) / ry) ** 2 + (vnoise(L / 2, A / 2, seed + 5) - 0.5) * 0.5
            if d < 1:
                if d > 0.75:
                    return ("asf", 0)
                if (sx + sy * 2) % 9 < 1.2 and d < 0.6:
                    return ("vidro", 2)
                return ("vidro", 1) if sy < (cy + cx) / 2 - 1 else ("vidro", 0)
        if patch:
            p0, q0, p1, q1 = patch
            if p0 <= L < p1 and q0 <= A < q1:
                if L < p0 + 0.7 or A < q0 + 0.7 or L >= p1 - 0.7 or A >= q1 - 0.7:
                    return ("asf", 0)
                return ("asf", 1) if r > 0.1 else ("asf", 2)
        if oil:
            cx, cy, rr = oil
            if (L - cx) ** 2 + ((A - cy) * 1.3) ** 2 < rr * rr * (0.7 + 0.6 * vnoise(L, A, seed + 9)):
                return ("asf", 0) if r > 0.08 else ("vidro", 1)
        for x0, y0, x1, y1, d in crack_segs:
            dd = seg_dist(L, A, x0, y0, x1, y1)
            if dd < 0.4 - d * 0.1:
                return ("escuro", 1)
            if dd < 0.75 - d * 0.2:
                return ("asf", 4 if (x1 - x0) * (A - y0) - (y1 - y0) * (L - x0) > 0 else 1)
        if mud and n < mud and rnd(i, j, seed + 3) < 0.6:
            return ("terra", 1) if r > 0.2 else ("terra", 2)
        return ("asf", lvl)
    return m


def concrete_slab(seed, crack=False, stains=0.0, curb=False):
    segs = crack_paths(seed, 3, 13, 18, 0.3, (0, 0, 16, 16)) if crack else []

    def m(k, L, A, z):
        sx, sy = tile_screen(L, A)
        i, j = int(sx), int(sy * 2)
        r = rnd(i, j, seed)
        if curb and A >= 13:
            if A >= 15:
                return ("asf", 1)  # sombra do meio-fio
            return ("conc", 3) if A < 14 else ("conc", 2)
        if L < 0.8 or A < 0.8:
            return ("conc", 0)  # junta
        if L < 1.4 or A < 1.4:
            return ("conc", 3)  # borda da placa
        for x0, y0, x1, y1, d in segs:
            if seg_dist(L, A, x0, y0, x1, y1) < 0.45:
                return ("conc", 0)
        n = vnoise(L / 5, A / 5, seed, period=None)
        if stains and n < stains:
            return ("conc", 1) if r > 0.3 else ("creme", 1)
        if r < 0.08:
            return ("conc", 1)
        if r > 0.94:
            return ("conc", 3)
        return ("conc", 2)
    return m


def grass(seed, dry=0.0, flowers=0.0, dirt=0.0):
    def m(k, L, A, z):
        sx, sy = tile_screen(L, A)
        i = int(sx + 16)
        off = rnd(i, seed, 3) * 4
        j = int((sy * 1 + off) // 3)
        r = rnd(i, j, seed)
        r2 = rnd(int(sx * 2), int(sy * 2), seed + 1)
        n = vnoise(L / 6, A / 6, seed, period=None)
        if dirt and n < dirt:
            return ("terra", 1) if r2 > 0.3 else ("terra", 2)
        if flowers and r2 < flowers:
            return ("creme", 3) if r2 < flowers / 2 else ("ambar", 2)
        if dry and r < dry:
            return ("creme", 1) if r2 > 0.5 else ("ambar", 0)
        lvl = 2 + (r > 0.45) + (r > 0.85) + (n > 0.6)
        if r2 < 0.1:
            lvl = 1
        return ("verde", lvl)
    return m


def dirt(seed, wet=0.0, pebbles=0.08, tracks=False):
    def m(k, L, A, z):
        sx, sy = tile_screen(L, A)
        r = rnd(int(sx), int(sy * 2), seed)
        n = vnoise(L / 7, A / 7, seed)
        if tracks and (5 <= A < 7 or 10 <= A < 12):
            if int(L) % 3 == 0:
                return ("terra", 0)
            return ("terra", 1)
        if wet and n < wet:
            if r < 0.15:
                return ("vidro", 1)
            return ("terra", 0) if r > 0.4 else ("terra", 1)
        if r < pebbles:
            return ("conc", 1) if r < pebbles / 2 else ("terra", 3)
        return ("terra", 1 + (n > 0.6 and r > 0.3) if r > 0.07 else 0)
    return m


def gravel(seed, grassy=0.0):
    def m(k, L, A, z):
        sx, sy = tile_screen(L, A)
        i, j = int(sx), int(sy * 2)
        r = rnd(i // 2, j // 2, seed)
        r2 = rnd(i, j, seed + 1)
        if grassy and vnoise(L / 4, A / 4, seed, period=4) < grassy:
            return ("verde", 2 + (r2 > 0.6))
        if r < 0.35:
            return ("conc", 1 + (r2 > 0.6))  # pedrinha clara (2 px)
        if r < 0.55:
            return ("terra", 2)
        if r2 < 0.1:
            return ("asf", 1)
        return ("conc", 0) if r2 > 0.4 else ("terra", 1)
    return m


def floor_lanchonete(k, L, A, z):
    sx, sy = tile_screen(L, A)
    r = rnd(int(sx), int(sy * 2), 10)
    if int(L) % 4 == 0 and int(A) % 4 == 0 and False:
        return ("asf", 1)
    dark = (int(L // 4) + int(A // 4)) % 2 == 0
    n = vnoise(L / 5, A / 5, 10, period=None)
    if dark:
        return ("asf", 1) if r > 0.08 else ("asf", 2)
    if n < 0.25 and r < 0.5:
        return ("creme", 2)  # sujeira de barro
    return ("conc", 4) if r > 0.1 else ("conc", 3)


def floor_carpete(k, L, A, z):
    i, j = int(L), int(A)
    if (L - 11) ** 2 + (A - 5) ** 2 < 7:
        return ("marrom", 0)  # mancha
    if (i + j) % 6 == 0 or (i - j) % 6 == 0:
        return ("verde", 1)
    return ("verde", 2) if rnd(i, j, 11) > 0.08 else ("verde", 1)


# --------------------------------------------------------------------------------------
# Decalques do chão (camada "decoracao"; transparente fora)
# --------------------------------------------------------------------------------------

def decal_crack(seed, size, n_branch=0.2):
    segs = crack_paths(seed, size * 0.2, size * 0.3, size * 2.2, n_branch, (0, 0, size, size))
    segs += crack_paths(seed + 1, size * 0.7, size * 0.6, size * 1.2, n_branch, (0, 0, size, size))

    def m(k, L, A, z):
        best = 9
        dep = 0
        for x0, y0, x1, y1, d in segs:
            dd = seg_dist(L, A, x0, y0, x1, y1)
            if dd < best:
                best, dep = dd, d
        if best < 0.38 - dep * 0.1:
            return ("escuro", 1)
        if best < 0.7 - dep * 0.2:
            return ("asf", 1)
        if best < 1.2 - dep * 0.3 and rnd(int(L * 2), int(A * 2), seed) < 0.25:
            return ("asf", 4)
        return None
    return m


def decal_blob(seed, lx, ly, kind):
    cx, cy = lx / 2, ly / 2

    def m(k, L, A, z):
        d = ((L - cx) / (lx / 2 - 1)) ** 2 + ((A - cy) / (ly / 2 - 1)) ** 2
        d += (vnoise(L / 3, A / 3, seed) - 0.5) * 0.9
        r = rnd(int(L * 2), int(A * 2), seed)
        if kind == "poca":
            if d >= 1:
                return None
            if d > 0.8:
                return ("asf", 0)
            sx, sy = tile_screen(L, A)
            if (sx + 2 * sy) % 13 < 1.5 and d < 0.6:
                return ("vidro", 2)
            return ("vidro", 1) if d > 0.45 else ("vidro", 0)
        if kind == "lama":
            if d >= 1:
                return ("terra", 1) if d < 1.25 and r < 0.35 else None
            if d < 0.35 and r < 0.25:
                return ("vidro", 1)
            return ("terra", 1 + (r > 0.55) + (r > 0.92)) if d < 0.7 else ("terra", 0 + (r > 0.4))
        if kind == "oleo":
            if d >= 1:
                return None
            return ("escuro", 1) if r > 0.07 else ("azul", 1)
        if kind == "remendo":
            if not (1 <= L < lx - 1 and 1 <= A < ly - 1):
                return None
            if L < 1.8 or A < 1.8 or L >= lx - 1.8 or A >= ly - 1.8:
                return ("asf", 1)
            return ("asf", 2) if r > 0.1 else ("asf", 3)
        if kind == "terra":
            if d >= 1:
                return None
            return ("terra", 1 + (r > 0.5)) if r > 0.1 else ("conc", 1)
        return None
    return m


def decal_scatter(seed, lx, ly, kind):
    """Lixo, folhas ou galhos espalhados."""
    items = []
    n = int(lx * ly / (40 if kind == "lixo" else 12))
    for t in range(n):
        x, y = 1 + rnd(seed, t, 1) * (lx - 2), 1 + rnd(seed, t, 2) * (ly - 2)
        items.append((x, y, rnd(seed, t, 3), rnd(seed, t, 4)))

    def m(k, L, A, z):
        for x, y, a, b in items:
            if kind == "galhos":
                ang = a * 3.14
                ex, ey = x + math.cos(ang) * (3 + b * 4), y + math.sin(ang) * (3 + b * 4)
                if seg_dist(L, A, x, y, ex, ey) < 0.45:
                    return ("marrom", 1 + (b > 0.5))
                continue
            if kind == "folhas":
                if (L - x) ** 2 + (A - y) ** 2 < 0.7:
                    return ("ambar", 0) if a < 0.3 else (("terra", 2) if a < 0.7 else ("verde", 3))
                continue
            # lixo: papel (branco), lata (azul/ambar), sacola (escuro), embalagem
            if a < 0.45:
                if abs(L - x) < 2.0 and abs(A - y) < 1.4:
                    return ("branco", 1 + (L - x > 0)) if b < 0.6 else ("creme", 2)
            elif a < 0.7:
                if (L - x) ** 2 + (A - y) ** 2 < 0.9:
                    return ("azul", 2) if b < 0.5 else ("ambar", 1)
            elif a < 0.85:
                if (L - x) ** 2 + (A - y) ** 2 < 4:
                    return ("escuro", 1) if (L - x) + (A - y) > -0.6 else ("asf", 2)
            else:
                if abs(L - x) < 1.0 and abs(A - y) < 1.6:
                    return ("laranja", 1) if b < 0.4 else ("verde", 4)
        return None
    return m


# --------------------------------------------------------------------------------------
# Paredes (bloco na borda de trás da célula: L 0..16, A 0..WALL_T)
# --------------------------------------------------------------------------------------

def siding(L, z, seed=0):
    """Tábuas horizontais claras (lap siding) com sujeira."""
    i, zi = int(L), int(z)
    b = zi % 5
    r = rnd(i, zi, 35 + seed)
    streak = rnd(i, 36) < 0.22 and rnd(i, zi // 7, 37) < 0.6
    if z < 14 and r < (14 - z) / 22:
        return ("creme", 1) if r > 0.1 else ("terra", 2)  # respingo de barro
    if b == 0:
        return ("creme", 0)
    if b == 4:
        return ("creme", 3) if not streak else ("creme", 2)
    if streak or r < 0.04:
        return ("creme", 1)
    return ("creme", 2)


def motel_door(L, z, zb):
    """Porta do quarto (madeira escura) com placa de número, maçaneta e luminária."""
    if not (3 <= L < 13):
        return None
    if z < zb + DOOR_H:
        if L < 4 or L >= 12 or z >= zb + DOOR_H - 1:
            return ("creme", 4)  # batente
        if 10 <= L < 11 and zb + 26 <= z < zb + 29:
            return ("ambar", 2)  # maçaneta
        if 6 <= L < 10 and zb + 44 <= z < zb + 49:
            if 7 <= L < 9 and int(z) % 2 == 0 and z < zb + 48:
                return ("escuro", 0)  # número (2 dígitos pequenos)
            return ("ambar", 1)  # placa
        if (5 <= L < 11 and int(z - zb) in (8, 26, 30, 52)) or (int(L) in (5, 10) and 8 <= z - zb < 52):
            return ("marrom", 1)  # almofadas
        return ("marrom", 2) if rnd(int(L), int(z), 38) > 0.08 else ("marrom", 1)
    if 7 <= L < 9 and zb + 61 <= z < zb + 65:
        return ("ambar", 2) if z < zb + 63 else ("asf", 2)  # luminária
    return None


def window_glass(L, z, l0, l1, z0, z1, curtain=True, broken=False, seed=0):
    """Vidro com reflexo e cortina; quebrada: buraco escuro com cacos."""
    cx, cz = (l0 + l1) / 2, (z0 + z1) / 2
    if broken:
        d = math.hypot((L - cx) * 2.2, z - cz - 2) + (rnd(int(L), int(z), seed + 40) - 0.5) * 6
        if d < 9:
            return ("escuro", 0)
        if d < 11:
            return ("vidro", 2)
        ang = math.atan2(z - cz, L - cx)
        if abs((ang * 5) % 1.0 - 0.5) < 0.06 and d < 22:
            return ("vidro", 2)
    if curtain and (L < l0 + 3 or L >= l1 - 3):
        return ("creme", 1) if int(L) % 2 else ("creme", 0)
    if (L * 2 + (z1 - z)) % 14 < 1.5:
        return ("vidro", 2)
    return ("vidro", 1) if z > cz + 4 else ("vidro", 0)


def wall_motel_ext(tipo, floors=2):
    def m(k, L, A, z):
        if k != "side":
            return ("creme", 3) if k == "top" else ("creme", 1)
        if z >= floors * ANDAR - 4:
            return ("creme", 4) if z >= floors * ANDAR - 2 else ("creme", 3)  # testeira
        if z < 6:
            return ("conc", 1) if rnd(int(L), int(z), 39) > 0.2 else ("conc", 0)  # fundação
        if floors > 1 and ANDAR - 2 <= z < ANDAR + 3:
            return ("marrom", 2) if z >= ANDAR else ("marrom", 1)  # faixa entre andares
        zb = 0 if z < ANDAR else ANDAR
        if tipo == "porta":
            c = motel_door(L, z, zb)
            if c:
                return c
        if tipo in ("janela", "janela_quebrada"):
            w0, w1 = zb + 26, zb + 56
            if 2 <= L < 14 and w0 - 2 <= z < w1 + 1:
                if z < w0:
                    return ("creme", 4)  # peitoril
                if L < 3 or L >= 13 or z >= w1 - 1 or abs(z - (w0 + w1) / 2) < 0.6:
                    return ("creme", 4)
                return window_glass(L, z, 3, 13, w0, w1 - 1, broken=(tipo == "janela_quebrada" and zb == 0))
            if 3 <= L < 13 and w0 - 14 < z < w0 - 2 and rnd(int(L), 41) < 0.35:
                return ("creme", 1)  # escorrido abaixo da janela
        return siding(L, z)
    return m


def wall_motel_int(tipo):
    def m(k, L, A, z):
        if k != "side":
            return ("creme", 2) if k == "top" else ("creme", 1)
        i, zi = int(L), int(z)
        if tipo == "porta" and 3 <= L < 13 and z < DOOR_H:
            if L < 4 or L >= 12 or z >= DOOR_H - 1:
                return ("marrom", 3)
            if 10 <= L < 11 and 26 <= z < 29:
                return ("ambar", 1)
            return ("marrom", 2)
        if tipo in ("janela", "janela_quebrada") and 2 <= L < 14 and 24 <= z < 56:
            if L < 3 or L >= 13 or z < 26 or z >= 55:
                return ("creme", 3)
            return window_glass(L, z, 3, 13, 26, 55, broken=tipo == "janela_quebrada")
        if z < 5:
            return ("marrom", 2) if z >= 1 else ("marrom", 1)  # rodapé
        if z >= ANDAR - 3:
            return ("creme", 3)
        if (rnd(i, zi // 3, 36) < 0.05) or (z < 20 and rnd(i, zi, 37) < (20 - z) / 40):
            return ("verde", 2)  # mofo
        return ("creme", 1) if i % 4 == 0 else ("creme", 2)  # papel listrado
    return m


def wall_lanch_ext(tipo):
    def m(k, L, A, z):
        i, zi = int(L), int(z)
        if k != "side":
            if k == "top":
                return ("conc", 3) if rnd(i, int(A), 44) > 0.2 else ("terra", 2)
            return ("creme", 2)
        rust = rnd(i, 45) < 0.14 and z > 88 - rnd(i, 46) * 26
        if z >= LANCH_H - 2:
            return ("conc", 3) if rnd(i, 47) > 0.3 else ("terra", 2)  # rufo
        if z >= 88:
            return ("terra", 2) if rust and rnd(i, zi, 48) < 0.7 else ("creme", 3)  # platibanda
        if tipo in ("janela", "janela_quebrada", "tabuas") and 22 <= z < 62:
            if z < 24 or z >= 60 or L < 1 or L >= 15:
                return ("conc", 3)  # caixilho de alumínio
            if tipo == "tabuas":
                if int(z - 24) % 9 == 0:
                    return ("marrom", 0)
                if (int(L) in (3, 12)) and int(z - 24) % 9 == 4:
                    return ("conc", 2)  # prego
                return ("marrom", 2) if int(z - 24) // 9 % 2 else ("marrom", 3)
            return window_glass(L, z, 1, 15, 24, 60, curtain=False, broken=tipo == "janela_quebrada", seed=i)
        if tipo == "porta" and 2 <= L < 14 and z < DOOR_H + 2:
            if L < 3.5 or L >= 12.5 or z >= DOOR_H:
                return ("conc", 3)
            if z < 6:
                return ("conc", 2)  # chapa de chute
            if 28 <= z < 30:
                return ("conc", 4)  # barra
            if 6 <= L < 10 and 40 <= z < 46:
                return ("branco", 2) if not text_on("A", L - 6, 45 - z) else ("asf", 1)  # aviso
            return window_glass(L, z, 3.5, 12.5, 6, DOOR_H, curtain=False)
        if 66 <= z < 69 or 71 <= z < 73:
            return ("azul", 1) if not rust else ("terra", 1)  # faixas
        if z < 5:
            return ("conc", 0)
        if z < 20:
            if i % 2 == 0:
                return ("conc", 2)
            return ("conc", 3) if rnd(i, zi, 49) > 0.25 else ("creme", 1)  # inox canelado sujo
        if z < 22:
            return ("azul", 1)
        if rust and rnd(i, zi, 50) < 0.8:
            return ("terra", 2) if z > 74 else ("creme", 1)
        if z < 30 and rnd(i, zi, 51) < (30 - z) / 18:
            return ("creme", 1)
        return ("creme", 3) if rnd(i, zi, 52) > 0.06 else ("creme", 2)
    return m


def wall_lanch_int(tipo):
    def m(k, L, A, z):
        i, zi = int(L), int(z)
        if k != "side":
            return ("creme", 2)
        if tipo == "porta" and 2 <= L < 14 and z < DOOR_H:
            if L < 3.5 or L >= 12.5 or z >= DOOR_H - 1:
                return ("conc", 2)
            if (L - 8) ** 2 + (z - 40) ** 2 < 7:
                return ("vidro", 2) if L < 8 else ("vidro", 1)  # visor
            return ("marrom", 3) if zi % 14 == 0 else ("marrom", 2)
        if tipo in ("janela", "janela_quebrada") and 1 <= L < 15 and 22 <= z < 62:
            if z < 24 or z >= 60 or L < 2 or L >= 14:
                return ("conc", 3)
            if int(z) % 4 == 0:
                return ("creme", 2)  # persiana
            return window_glass(L, z, 2, 14, 24, 60, curtain=False, broken=tipo == "janela_quebrada")
        if z < 32:  # azulejo
            if i % 4 == 0 or zi % 4 == 0:
                return ("conc", 2)
            return ("branco", 2) if (i // 4 + zi // 4) % 2 else ("azul", 2)
        if z < 34:
            return ("azul", 1)
        if z >= LANCH_INT_H - 3:
            return ("conc", 3)
        if rnd(i, zi, 53) < 0.05:
            return ("creme", 1)
        return ("creme", 3)
    return m


WALLS = {
    "motel_ext": (wall_motel_ext, MOTEL_H, ("lisa", "porta", "janela", "janela_quebrada")),
    "motel_int": (wall_motel_int, ANDAR, ("lisa", "porta", "janela")),
    "lanchonete_ext": (wall_lanch_ext, LANCH_H, ("lisa", "porta", "janela", "janela_quebrada", "tabuas")),
    "lanchonete_int": (wall_lanch_int, LANCH_INT_H, ("lisa", "porta", "janela")),
}


def wall_boxes(style, tipo):
    fn, h, _ = WALLS[style]
    return [Box(0, 0, 0, CELL, WALL_T, h, fn(tipo))]


def corner_boxes(style):
    fn, h, _ = WALLS[style]
    face = fn("lisa")

    def m(k, L, A, z):
        if k == "top":
            return face("top", L, A, z)
        return face("side", (L if k == "side" else A) + 6, A, z)
    return [Box(0, 0, 0, WALL_T, WALL_T, h, m)]


# --------------------------------------------------------------------------------------
# Telhados
# --------------------------------------------------------------------------------------

def roof_motel_boxes(end=False, depth=MOTEL_DEPTH):
    """Módulo do telhado de duas águas (1 célula ao longo de L, depth células em A, beiral de 8)."""
    D = depth * CELL
    peak = D / 2
    boxes = []
    for a in range(-8, D + 8):
        zr = ROOF_EAVE + 0.5 * (peak + 8 - abs(a + 0.5 - peak))
        z0 = zr - 3 if (a < 0 or a >= D) else MOTEL_H

        def m(k, L, A, z, zr=zr, a=a):
            if k == "end":
                if z >= zr - 3:
                    return ("marrom", 1)
                if abs(a + 0.5 - peak) < 6 and zr - 16 < z < zr - 6:
                    return ("asf", 1) if int(z) % 2 else ("creme", 2)  # respiro
                return siding(L + a, z, 3)
            row = int((a + 8) // 4)
            i = int(L) + (3 if row % 2 else 0)
            r = rnd(int(L), a, 55)
            if (a + 8) % 4 == 0 or i % 6 == 0:
                return ("marrom", 1)
            if vnoise(L / 5, a / 5, 56) < 0.18 and r < 0.6:
                return ("verde", 2)  # musgo
            if r < 0.07:
                return ("marrom", 3)
            return ("marrom", 2) if k == "top" else ("marrom", 1)
        boxes.append(Box(0, a, z0, CELL, a + 1, zr, m))
    return boxes


def roof_flat_boxes(seed, dirty=False):
    def m(k, L, A, z):
        if k != "top":
            return ("asf", 2)
        sx, sy = tile_screen(L, A)
        r = rnd(int(sx), int(sy * 2), seed)
        n = rnd(int(sx) // 3, int(sy) // 2, seed + 1)
        if dirty:
            if (L - 9) ** 2 + ((A - 7) * 1.4) ** 2 < 14:
                return ("vidro", 1) if r > 0.2 else ("vidro", 2)  # poça
            if r < 0.04:
                return ("branco", 1)  # papel
        if r < 0.12:
            return ("conc", 1)  # brita
        return ("asf", 3) if n > 0.4 else ("asf", 2)
    return [Box(0, 0, LANCH_ROOF - 4, CELL, CELL, LANCH_ROOF, m)]


# --------------------------------------------------------------------------------------
# Motel: passarela, escada
# --------------------------------------------------------------------------------------

def wood(k, L, A, z, base=2):
    r = rnd(int(L), int(A), int(z), 60)
    if k == "top":
        return ("marrom", base + 1) if r > 0.1 else ("marrom", base)
    return ("marrom", base) if r > 0.08 else ("marrom", base - 1)


def passarela_boxes(pilar=False):
    deck_z = ANDAR
    D = 48

    def deck(k, L, A, z):
        if k == "top":
            if int(A) % 5 == 0:
                return ("marrom", 1)
            return ("marrom", 3) if rnd(int(L) // 4, int(A) // 5, 61) > 0.3 else ("marrom", 2)
        return ("marrom", 1)
    b = [Box(0, WALL_T, deck_z - 5, CELL, D, deck_z, deck)]
    b.append(Box(0, D - 3, deck_z + 26, CELL, D - 1, deck_z + 28, lambda k, L, A, z: wood(k, L, A, z, 2)))
    b.append(Box(0, D - 3, deck_z + 3, CELL, D - 1, deck_z + 5, lambda k, L, A, z: wood(k, L, A, z, 2)))
    for l in (1, 5, 9, 13):
        b.append(Box(l, D - 2.5, deck_z, l + 1, D - 1.5, deck_z + 26, ("marrom", 2)))
    if pilar:
        b.append(Box(0, D - 4, 0, 4, D, deck_z + 28, lambda k, L, A, z: wood(k, L, A, z, 2)))
    return b


def escada_boxes():
    n, run = 14, 8
    rise = ANDAR / n
    b = []
    for s in range(n):
        top = (s + 1) * rise
        b.append(Box(s * run, 6, max(0, top - 4), s * run + run, 30, top,
                     lambda k, L, A, z: ("marrom", 3) if k == "top" else ("marrom", 1)))
        for a0 in (4, 30):  # longarinas
            b.append(Box(s * run, a0, max(0, top - 9), s * run + run, a0 + 2, top + 1,
                         lambda k, L, A, z: wood(k, L, A, z, 2)))
        if s % 2 == 0:  # corrimão: pilarete a cada 2 degraus
            b.append(Box(s * run + 3, 30.5, top, s * run + 4, 31.5, top + 26, ("marrom", 2)))
        b.append(Box(s * run, 30, top + 24, s * run + run, 32, top + 27, ("marrom", 2)))
    b.append(Box(n * run - 4, 4, 0, n * run, 8, ANDAR, ("marrom", 1)))
    b.append(Box(n * run - 4, 28, 0, n * run, 32, ANDAR, ("marrom", 1)))
    b.append(Box(0, 30, 0, 3, 33, 28, ("marrom", 2)))
    return b


# --------------------------------------------------------------------------------------
# Carros (L 0..112, A 0..48; frente em +L)
# --------------------------------------------------------------------------------------

CAR_COLORS = {"azul": ("azul", 1), "creme": ("creme", 2), "verde": ("verde", 3),
              "cinza": ("conc", 2), "marrom": ("marrom", 2)}


def car_boxes(kind, color, seed, mud=0.25):
    ramp, base = CAR_COLORS[color]
    LEN = 112
    wheels = (22, 90)

    def paint(k, L, A, z, lvl=0):
        i, zi = int(L), int(z)
        r = rnd(i, int(A), zi, seed)
        if k != "top" and z < 9 + mud * 18 and rnd(i, zi, seed + 1) < mud * 1.6 * (1 - (z - 7) / (9 + mud * 18)):
            return ("terra", 1 + (r > 0.5))  # lama
        if r < 0.006:
            return ("terra", 2)  # ferrugem
        if k == "top":
            if vnoise(L / 6, A / 6, seed) < 0.1 + mud * 0.25 and r < 0.5:
                return (ramp, base + lvl)  # poeira
            return (ramp, base + 1 + lvl)
        return (ramp, base + lvl)

    def body(k, L, A, z):
        i = int(L)
        if k == "end":  # frente
            if 13 <= z < 17 and (5 <= A < 11 or 37 <= A < 43):
                return ("branco", 2) if z >= 15 else ("branco", 1)  # faróis
            if 10 <= z < 17 and 13 <= A < 35:
                return ("asf", 0) if int(A) % 2 else ("conc", 1)  # grade
            return paint(k, L, A, z)
        if k == "side":
            for c in wheels:
                d = (L - c) ** 2 + ((z - 9) * 1.1) ** 2
                if d < 110 and z < 17:
                    return ("escuro", 0)  # caixa de roda
            if 17 <= z < 18:
                return ("conc", 2)  # friso
            if kind != "picape" and i in (40, 66) and z >= 8:
                return (ramp, max(0, base - 1))  # vãos das portas
            if 19 <= z < 20 and (i in (44, 45) or i in (70, 71)):
                return ("conc", 3)  # maçanetas
            if 7 <= z < 9 and 3 <= L < 6:
                return ("ambar", 1)  # lanterna traseira (âmbar)
        return paint(k, L, A, z)

    def glass(k, L, A, z, cab):
        c0, c1, z0, z1 = cab
        if k == "top":
            return paint(k, L, A, z, 0)
        if k == "end":
            if 7 <= A < 41 and z < z1 - 1:
                return ("vidro", 2) if (A + z) % 10 < 1.5 else ("vidro", 1)
            return paint(k, L, A, z)
        pill = [c0, c0 + 1, c1 - 2, c1 - 1]
        if kind == "sedan":
            pill += [56, 57]
        elif kind == "perua":
            pill += [36, 37, 60, 61]
        if int(L) in pill or z >= z1 - 1.5 or z < z0 + 1:
            return paint(k, L, A, z)
        return ("vidro", 2) if (L + z) % 16 < 2 else ("vidro", 0 + (z > (z0 + z1) / 2))

    b = []
    for c in wheels:
        for a0, a1 in ((3, 9), (39, 45)):
            def tire(k, L, A, z, c=c):
                d = math.hypot(L - c, z - 8)
                if k == "side" and d < 4.5:
                    return ("conc", 2) if d < 2 else ("conc", 1)  # aro
                return ("escuro", 1)
            b += [Box(c - 8, a0, 3, c + 8, a1, 13, tire), Box(c - 5, a0, 0, c + 5, a1, 16, tire),
                  Box(c - 7, a0, 1, c + 7, a1, 15, tire)]
    b.append(Box(2, 4, 7, LEN - 2, 44, 22, body))
    b.append(Box(LEN - 2, 5, 6, LEN + 1, 43, 12, ("conc", 3)))  # para-choque
    b.append(Box(-1, 5, 6, 2, 43, 12, ("conc", 3)))
    b.append(Box(LEN - 10, 2, 22, LEN - 8, 6, 26, ("escuro", 1)))  # espelho

    if kind == "picape":
        cab = (56, 80, 22, 39)
        b.append(Box(4, 4, 22, 54, 7, 30, lambda k, L, A, z: paint(k, L, A, z)))  # caçamba
        b.append(Box(4, 41, 22, 54, 44, 30, lambda k, L, A, z: paint(k, L, A, z)))
        b.append(Box(2, 4, 22, 5, 44, 30, lambda k, L, A, z: paint(k, L, A, z)))
        b.append(Box(5, 7, 22, 54, 41, 23, lambda k, L, A, z: ("asf", 1) if int(A) % 4 else ("asf", 0)))
        b.append(Box(56, 6, 22, 80, 42, 39, lambda k, L, A, z: glass(k, L, A, z, cab)))
    else:
        if kind == "sedan":
            steps = [(32, 84, 22, 27), (35, 80, 27, 33), (38, 77, 33, 37)]
        else:  # perua
            steps = [(8, 84, 22, 27), (9, 80, 27, 33), (10, 77, 33, 38)]
        z1 = steps[-1][3]
        for c0, c1, za, zb in steps:
            cab = (steps[0][0] + 2, c1, 22, z1)
            b.append(Box(c0, 6, za, c1, 42, zb, lambda k, L, A, z, cab=cab: glass(k, L, A, z, cab)))
        if kind == "perua":
            b.append(Box(16, 8, z1, 70, 10, z1 + 2, ("conc", 2)))  # bagageiro
            b.append(Box(16, 38, z1, 70, 40, z1 + 2, ("conc", 2)))
    return b


# --------------------------------------------------------------------------------------
# Objetos de caixas
# --------------------------------------------------------------------------------------

def metal_rust(ramp, lvl, seed, rust=0.08):
    def m(k, L, A, z):
        r = rnd(int(L), int(A), int(z), seed)
        if r < rust:
            return ("terra", 2) if r < rust / 2 else ("terra", 1)
        return (ramp, lvl + (1 if k == "top" else 0))
    return m


def maquina_boxes(orient):
    def body(k, L, A, z):
        if k == "side":
            u = L if orient == "x" else 28 - L
            if 4 <= u < 22 and 16 <= z < 50:
                if 16 <= u < 21 and 24 <= z < 46:
                    if int(z) % 3 == 0 and 17 <= u < 20:
                        return ("ambar", 2)  # botões
                    return ("conc", 1)
                if 5 <= u < 15 and 18 <= z < 48:
                    if 28 <= z < 33:
                        return ("ambar", 1)  # faixa
                    if text_on("COLA", (u - 5) * 2, (46 - z)):
                        return ("azul", 2)
                    return ("branco", 2) if z > 33 else ("branco", 1)
                return ("conc", 3)
            if 6 <= u < 20 and 5 <= z < 11:
                return ("escuro", 0)  # saída
        return metal_rust("azul", 1, 70, 0.04)(k, L, A, z)
    return [Box(2, 2, 0, 26, 16, 54, body)]


def freezer_boxes(orient):
    def body(k, L, A, z):
        u = L if orient == "x" else 30 - L
        if k == "top":
            if int(u) in (15, 16):
                return ("conc", 2)
            return ("branco", 2) if rnd(int(L), int(A), 71) > 0.06 else ("branco", 1)
        if k == "side":
            if 16 <= z < 24:
                tw = text_width("GELO", 1)
                if text_on("GELO", u - (16 - tw / 2), 23 - z):
                    return ("azul", 1)
            if z < 3:
                return ("asf", 2)
            if z > 28:
                return ("conc", 3)
            if 6 <= z < 12 and rnd(int(L), int(z), 72) < 0.25:
                return ("vidro", 2)  # gelo/condensação
        return ("branco", 1) if k == "side" else ("conc", 3)
    return [Box(2, 2, 0, 30, 16, 30, body)]


def mesa_piquenique_boxes():
    def tampo(k, L, A, z):
        if k == "top" and int(A) % 5 == 0:
            return ("marrom", 1)
        return wood(k, L, A, z, 2)
    b = [Box(2, 14, 18, 46, 34, 20, tampo)]
    for a0, a1 in ((5, 11), (37, 43)):
        b.append(Box(4, a0, 11, 44, a1, 13, tampo))
    for l in (8, 38):
        b.append(Box(l, 7, 9, l + 2, 41, 11, ("marrom", 1)))
        b.append(Box(l, 13, 0, l + 2, 16, 18, ("marrom", 1)))
        b.append(Box(l, 32, 0, l + 2, 35, 18, ("marrom", 1)))
    return b


def cacamba_boxes(orient):
    def body(k, L, A, z):
        u = L if orient == "x" else 56 - L
        r = rnd(int(L), int(A), int(z), 73)
        if r < 0.06:
            return ("terra", 2)
        if k == "side":
            if int(u) % 8 == 0:
                return ("verde", 2)  # nervuras
            if 14 <= z < 19 and (8 <= u < 18 or 38 <= u < 48):
                return ("escuro", 1)  # encaixe da empilhadeira
            if z < 3:
                return ("escuro", 1)
        return ("verde", 3)

    def lid(k, L, A, z):
        if k == "top":
            return ("verde", 2) if int(L) % 14 else ("verde", 1)
        return ("verde", 1)
    return [Box(2, 2, 2, 54, 30, 32, body), Box(1, 1, 32, 55, 31, 34, lid),
            Box(6, 4, 0, 10, 8, 2, ("escuro", 1)), Box(46, 24, 0, 50, 28, 2, ("escuro", 1))]


def lixeira_boxes(tombada=False):
    def can(k, L, A, z):
        if k == "top":
            if tombada:
                return ("conc", 2)
            return ("conc", 3) if (L - 8) ** 2 + (A - 8) ** 2 > 3 else ("conc", 1)
        zz = z
        if int(zz) % 5 == 0:
            return ("conc", 1)
        return ("conc", 2) if rnd(int(L), int(A), int(z), 74) > 0.08 else ("terra", 2)
    if tombada:
        return [Box(1, 5, 0, 22, 11, 8, can), Box(2, 4, 1, 21, 12, 7, can),
                Box(22, 5, 0, 24, 11, 8, ("escuro", 0)),
                Box(23, 2, 0, 30, 9, 2, lambda k, L, A, z: ("branco", 1) if int(L + A) % 3 else ("escuro", 1))]
    return [Box(3, 1, 0, 13, 15, 24, can), Box(1, 3, 0, 15, 13, 24, can), Box(2, 2, 0, 14, 14, 24, can),
            Box(1, 1, 24, 15, 15, 26, ("conc", 2)), Box(7, 7, 26, 9, 9, 28, ("conc", 1))]


def saco_lixo_canvas(seed):
    cv = Canvas(1, 1, 24, 4)
    cx, cy = cv.screen(8, 8)
    blob_layer(cv, [(cx - 2, cy - 5, 7), (cx + 3, cy - 4, 6), (cx, cy - 10, 4)], "asf", seed, 1, 2.6, 0.2)
    return canvas_piece(cv)


def cone_boxes():
    b = [Box(1, 1, 0, 13, 13, 2, ("laranja", 0))]
    for s in range(9):
        h = 5 - s * 0.5
        lvl = ("branco", 2) if s in (4, 5) else ("laranja", 2)
        b.append(Box(7 - h, 7 - h, 2 + 2 * s, 7 + h, 7 + h, 4 + 2 * s, lambda k, L, A, z, c=lvl: (c[0], c[1] - (k != "top"))))
    return b


def cavalete_boxes(orient):
    def board(k, L, A, z, text=None):
        u = L if orient == "x" else 64 - L
        if k != "side":
            return ("branco", 1)
        if text:
            if text_on("ESTRADA", u - 19, 30 - z) or text_on("FECHADA", u - 19, 23 - z):
                return ("escuro", 0)
            return ("branco", 2) if rnd(int(L), int(z), 75) > 0.08 else ("creme", 2)
        return ("laranja", 2) if int((u + z) // 4) % 2 == 0 else ("branco", 2)
    b = []
    for l in (4, 57):
        b.append(Box(l, 1, 0, l + 3, 15, 3, ("laranja", 1)))
        b.append(Box(l, 7, 0, l + 3, 9, 42, ("branco", 1)))
    b.append(Box(0, 9, 35, 64, 10, 41, board))
    b.append(Box(10, 9, 17, 54, 10, 32, lambda k, L, A, z: board(k, L, A, z, True)))
    b.append(Box(0, 9, 7, 64, 10, 13, board))
    b.append(Box(4, 6, 42, 8, 10, 47, ("ambar", 2)))
    return b


def guard_rail_boxes(torto=False):
    def beam(k, L, A, z, z0):
        if k == "top":
            return ("conc", 2)
        zz = z - z0
        lvl = 1 if zz < 2 else (4 if zz < 4 else (2 if zz < 6 else (4 if zz < 8 else 3)))
        if rnd(int(L), int(z), 76) < 0.05:
            return ("terra", 2)
        return ("conc", lvl - 1)
    b = []
    if torto:
        for s in range(8):
            t = s / 7
            da, dz = t * t * 10, t * t * 9
            z0 = 12 - dz
            b.append(Box(s * 4, 6 + da, z0, s * 4 + 4, 8 + da, z0 + 10, lambda k, L, A, z, z0=z0: beam(k, L, A, z, z0)))
        b.append(Box(2, 2, 0, 5, 5, 22, ("conc", 0)))
        b.append(Box(20, 4, 0, 23, 7, 14, ("conc", 0)))
    else:
        b.append(Box(0, 6, 12, 32, 8, 22, lambda k, L, A, z: beam(k, L, A, z, 12)))
        b.append(Box(2, 2, 0, 5, 5, 22, ("conc", 0)))
        b.append(Box(5, 3, 14, 6, 6, 20, ("conc", 0)))
    return b


def poste_sodio_boxes():
    def cabeca(k, L, A, z):
        if k != "top" and z < 108:
            return ("ambar", 2)
        return ("asf", 2)
    return [Box(5, 5, 0, 11, 11, 4, ("conc", 1)), Box(7, 7, 4, 9, 9, 114, ("conc", 0)),
            Box(9, 7, 111, 18, 9, 113, ("conc", 0)), Box(14, 5, 106, 22, 11, 111, cabeca)]


WIRE_Z = 166
WIRE_AS = (-6, 8, 22)


def poste_madeira_boxes():
    def pole(k, L, A, z):
        if 150 <= z < 152:
            return ("conc", 1)
        r = rnd(int(L), int(A), int(z) // 3, 77)
        return ("marrom", 2) if r > 0.25 else ("marrom", 1)
    b = [Box(6, 6, 0, 10, 10, 178, pole), Box(5, -10, 160, 11, 26, 163, lambda k, L, A, z: wood(k, L, A, z, 2))]
    for a in WIRE_AS:
        b.append(Box(7, a - 1, 163, 9, a + 1, WIRE_Z, ("branco", 1)))
    b.append(Box(10, 4, 128, 16, 12, 146, lambda k, L, A, z: ("conc", 1 + (int(z) % 6 == 0))))  # transformador
    b.append(Box(10, 7, 146, 11, 8, 162, ("escuro", 1)))
    return b


def fios_boxes(span=8):
    n = span * CELL
    b = []
    for a in WIRE_AS:
        for l in range(n):
            t = (l + 0.5) / n
            z = WIRE_Z - 12 * (1 - (2 * t - 1) ** 2)
            b.append(Box(8 + l, a, z - 1, 9 + l, a + 1, z, ("escuro", 0)))
    return b


def placa_boxes(kind, orient):
    """Placas de estrada: 'curva' (amarela), 'obras' (laranja), 'velocidade' (branca)."""
    def board(k, L, A, z):
        u = L if orient == "x" else 16 - L
        if k != "side":
            return ("conc", 1)
        cx, cz = 8, 44
        if kind == "velocidade":
            if not (2 <= u < 14 and 32 <= z < 54):
                return None
            if u < 3 or u >= 13 or z < 33 or z >= 53:
                return ("escuro", 1)
            if text_on("60", u - 4.5, 47 - z, 1) and z < 48:
                return ("escuro", 0)
            if 49 <= z < 51 and 5 <= u < 11:
                return ("escuro", 1)
            return ("branco", 2)
        d = abs(u - cx) + abs(z - cz)
        if d > 10:
            return None
        if d > 9:
            return ("escuro", 1)
        col = ("ambar", 2) if kind == "curva" else ("laranja", 2)
        if kind == "curva" and (abs(u - cx - (z - cz) * 0.3) < 1 and abs(z - cz) < 5 or (abs(z - cz - 4) < 1 and cx - 2 <= u < cx + 3)):
            return ("escuro", 0)
        if kind == "obras" and ((u - cx) ** 2 + (z - cz - 4) ** 2 < 2 or (abs(u - cx) < 1 and cz - 4 <= z < cz + 3)
                                or (abs((u - cx) + (z - cz + 3)) < 1 and cz - 7 < z < cz - 2)):
            return ("escuro", 0)
        return col
    return [Box(7, 7, 0, 9, 9, 50, ("conc", 0)), Box(0, 9, 32, 16, 10, 56, board)]


def letreiro_motel_boxes(orient):
    n = 64

    def board(k, L, A, z):
        u = L if orient == "x" else n - L
        if k != "side":
            return ("marrom", 2)
        if u < 2 or u >= n - 2 or z < 86 or z >= 110:
            return ("creme", 3) if rnd(int(L), int(z), 78) > 0.2 else ("terra", 2)  # moldura
        tw = text_width("MOTEL", 3)
        if text_on("MOTEL", u - (n / 2 - tw / 2), 105 - z, 3):
            return ("ambar", 2) if int(z) % 3 else ("ambar", 1)  # néon apagado
        return ("azul", 0) if rnd(int(L), int(z), 79) > 0.1 else ("vidro", 0)

    def sub(k, L, A, z):
        u = L if orient == "x" else n - L
        if k != "side":
            return ("asf", 2)
        tw = text_width("VAGAS", 1)
        if text_on("VAGAS", u - (n / 2 - tw / 2), 79 - z):
            return ("ambar", 1)
        return ("escuro", 1)
    return [Box(30, 6, 0, 34, 10, 84, ("conc", 0)), Box(0, 8, 84, n, 12, 112, board),
            Box(16, 9, 71, 48, 11, 82, sub), Box(22, 9, 82, 23, 10, 84, ("conc", 0)),
            Box(41, 9, 82, 42, 10, 84, ("conc", 0))]


def placa_lanchonete_boxes(orient):
    def board(k, L, A, z):
        u = L if orient == "x" else 48 - L
        if k != "side":
            return ("conc", 2)
        if u < 2 or u >= 46 or z < 52 or z >= 66:
            return ("azul", 1)
        tw = text_width("LANCHONETE", 1)
        if text_on("LANCHONETE", u - (24 - tw / 2), 62 - z):
            return ("azul", 0)
        return ("creme", 3) if rnd(int(L), int(z), 80) > 0.12 else ("terra", 2)
    return [Box(6, 7, 0, 8, 9, 52, ("conc", 0)), Box(40, 7, 0, 42, 9, 52, ("conc", 0)),
            Box(0, 6, 50, 48, 10, 68, board)]


def letreiro_lanchonete_boxes(orient, scale=4):
    """Letras soltas sobre a platibanda (elevação = topo da laje)."""
    s = "LANCHONETE"
    tw = text_width(s, scale)
    n = 10 * CELL
    off = (n - tw) / 2
    b = [Box(4, 6, 0, n - 4, 7, 6, ("conc", 0))]
    for l in range(16, n - 8, 32):
        b.append(Box(l, 6, 0, l + 1, 8, 12, ("conc", 0)))
    zt = 12 + 5 * scale
    for ci, ch in enumerate(s):
        for v in range(5):
            for cu in range(3):
                if FONT[ch][v][cu] != "1":
                    continue
                u0 = off + (ci * 4 + cu) * scale
                l0 = u0 if orient == "x" else n - u0 - scale
                z1 = zt - v * scale
                b.append(Box(l0, 8, z1 - scale, l0 + scale, 10, z1,
                             lambda k, L, A, z: ("ambar", 2) if k == "top" else ("ambar", 1)))
    return b


def ar_condicionado_boxes():
    def m(k, L, A, z):
        if k == "top":
            if (L - 14) ** 2 + (A - 14) ** 2 < 64:
                return ("asf", 1) if int(L + A) % 2 else ("conc", 1)  # grade do ventilador
            return ("conc", 3)
        if 4 <= z < 16 and int(L + A) % 3 == 0:
            return ("conc", 0)  # aletas
        return metal_rust("conc", 2, 81, 0.1)(k, L, A, z)
    return [Box(2, 2, 0, 28, 28, 18, m), Box(6, 30, 0, 9, 33, 4, ("escuro", 1))]


def tronco_boxes(length=64, r=6):
    def bark(k, L, A, z):
        if k == "end":
            d = math.hypot(A - 8, z - r)
            return ("creme", 2) if int(d * 1.2) % 2 else ("terra", 3)
        rr = rnd(int(L) // 2, int(A + z), 82)
        return ("marrom", 1 + (rr > 0.6)) if rr > 0.1 else ("marrom", 0)
    b = []
    for h, w in ((r, r * 0.55), (r * 0.8, r * 0.85), (r * 0.5, r)):
        b.append(Box(0, 8 - w, r - h, length, 8 + w, r + h, bark))
    b.append(Box(length * 0.3, 8 + r - 1, r, length * 0.3 + 2, 8 + r + 6, r + 2, ("marrom", 1)))  # galho
    return b


def toco_boxes():
    def m(k, L, A, z):
        if k == "top":
            d = math.hypot(L - 8, A - 8)
            return ("creme", 2) if int(d) % 2 else ("terra", 3)
        return ("marrom", 1 + (rnd(int(L + A), int(z) // 2, 83) > 0.5))
    return [Box(3, 4, 0, 13, 12, 10, m), Box(4, 3, 0, 12, 13, 10, m)]


def balcao_boxes():
    def body(k, L, A, z):
        if z < 3:
            return ("asf", 1)
        if z >= Z_BALCAO - 5:
            return ("conc", 4)  # friso cromado
        if k == "side" and int(L) % 8 == 0:
            return ("azul", 0)
        return ("azul", 1) if rnd(int(L), int(z), 84) > 0.08 else ("creme", 1)

    def tampo(k, L, A, z):
        if k == "top":
            return ("branco", 1) if rnd(int(L), int(A), 85) < 0.12 else ("branco", 2)
        return ("conc", 3)
    return [Box(0, 3, 0, 16, 13, Z_BALCAO - 3, body), Box(0, 2, Z_BALCAO - 3, 16, 14, Z_BALCAO, tampo)]


def banquinho_boxes():
    return [Box(5, 5, 0, 11, 11, 1, ("conc", 2)), Box(7, 7, 1, 9, 9, 15, ("conc", 3)),
            Box(4, 4, 15, 12, 12, 18, lambda k, L, A, z: ("azul", 2) if k == "top" else ("azul", 1))]


def mesa_boxes():
    def tampo(k, L, A, z):
        if k != "top":
            return ("conc", 3)
        if (L - 6) ** 2 + (A - 8) ** 2 < 5:
            return ("terra", 2)
        if (L - 6) ** 2 + (A - 8) ** 2 < 11:
            return ("branco", 2)
        if (L - 11.5) ** 2 + (A - 4.5) ** 2 < 2.5:
            return ("branco", 2)
        if L < 2 or A < 2 or L >= 14 or A >= 14:
            return ("conc", 4)
        return ("azul", 2)
    return [Box(4, 4, 0, 12, 12, 1, ("conc", 2)), Box(7, 7, 1, 9, 9, 19, ("conc", 2)), Box(1, 1, 19, 15, 15, 21, tampo)]


def caixa_boxes():
    zb = Z_BALCAO

    def corpo(k, L, A, z):
        if k == "top":
            return ("asf", 2)
        if k == "side" and zb + 2 <= z < zb + 6 and int(L) % 2 == 1 and int(z) % 2 == 0 and 5 <= L < 11:
            return ("conc", 3)
        return ("asf", 1)

    def gaveta(k, L, A, z):
        if k == "top":
            return ("ambar", 0) if int(L) % 3 == 0 else ("asf", 0)
        return ("asf", 2)
    return [Box(4, 3, zb, 12, 10, zb + 7, corpo),
            Box(5, 4, zb + 7, 9, 7, zb + 11, lambda k, L, A, z: ("ambar", 0) if k != "top" else ("asf", 2)),
            Box(4, 10, zb, 12, 14, zb + 3, gaveta)]


def telefone_boxes():
    zb = Z_BALCAO
    return [Box(5, 6, zb, 11, 11, zb + 3, lambda k, L, A, z: ("asf", 2 if k == "top" else 1)),
            Box(4, 6, zb + 3, 12, 8, zb + 5, ("escuro", 1))]


def cama_boxes():
    def colchao(k, L, A, z):
        i, j = int(L), int(A)
        if k == "top":
            if L >= 18:
                return ("azul", 0) if (i - j) % 7 == 0 else ("azul", 1)
            return ("branco", 1) if rnd(i, j, 60) < 0.15 else ("branco", 2)
        if L >= 18 and z >= 9:
            return ("azul", 0)
        return ("branco", 1)

    def cabeceira(k, L, A, z):
        if k == "top":
            return ("marrom", 3)
        return ("marrom", 1) if int(A) % 8 == 0 or int(z) % 8 == 0 else ("marrom", 2)
    return [Box(0, 1, 0, 48, 31, 7, lambda k, L, A, z: ("marrom", 3 if k == "top" else 2)),
            Box(2, 2, 7, 47, 30, 13, colchao),
            Box(3, 6, 13, 13, 26, 16, lambda k, L, A, z: ("branco", 2 if k == "top" else 1)),
            Box(0, 0, 0, 3, 32, 26, cabeceira)]


def criado_mudo_boxes():
    def m(k, L, A, z):
        if k == "top":
            return ("marrom", 3)
        if int(z) in (6, 12):
            return ("marrom", 1)
        if k == "side" and 9 <= z < 10 and 7 <= L < 9:
            return ("ambar", 1)
        return ("marrom", 2)
    return [Box(2, 2, 0, 14, 12, 18, m)]


def placa_trilha_boxes():
    def board(k, L, A, z):
        if k == "top":
            return ("marrom", 3)
        if k == "side" and ((4 <= L < 10 and 20 <= z < 22) or (10 <= L < 13 and abs(z - 21) < (13 - L))):
            return ("branco", 1)
        return ("marrom", 2)
    return [Box(7, 7, 0, 9, 9, 26, ("marrom", 1)), Box(2, 6, 15, 14, 8, 28, board)]


def caixa_papelao_boxes():
    def m(k, L, A, z):
        if k == "top" and abs(A - 7) < 0.6:
            return ("creme", 3)  # fita
        if rnd(int(L), int(A), int(z), 86) < 0.08:
            return ("terra", 2)
        return ("creme", 1) if k != "top" else ("creme", 2)
    return [Box(2, 2, 0, 14, 12, 10, m)]


def pneu_boxes():
    def m(k, L, A, z):
        if k == "top" and (L - 8) ** 2 + (A - 8) ** 2 < 10:
            return ("escuro", 0)
        return ("escuro", 1) if rnd(int(L), int(A), 87) > 0.2 else ("asf", 1)
    return [Box(2, 4, 0, 14, 12, 4, m), Box(4, 2, 0, 12, 14, 4, m), Box(3, 3, 0, 13, 13, 4, m)]


# --- objetos de interação (T-060) ---

def telefone_parede_boxes():
    """Telefone de parede da lanchonete (bege), fone pendurado pelo fio. Fica na célula da parede,
    encostado nela (A de WALL_T a WALL_T + 3)."""
    a0 = WALL_T

    def corpo(k, L, A, z):
        if k == "top":
            return ("creme", 3)
        if k == "side" and 7 <= L < 10 and 41 <= z < 47 and int(L) % 2 == 1 and int(z) % 2 == 1:
            return ("asf", 1)  # teclado
        if k == "side" and 6 <= L < 11 and 48 <= z < 49:
            return ("creme", 0)
        return ("creme", 2)

    def gancho(k, L, A, z):
        return ("asf", 2) if k == "top" else ("asf", 1)

    def fio(k, L, A, z):
        return ("escuro", 1) if int(z) % 2 else ("asf", 1)

    def fone(k, L, A, z):
        if k == "top":
            return ("creme", 2)
        if z < 24 or z >= 30:
            return ("creme", 1)  # bocal e auricular
        return ("creme", 2)
    return [Box(6, a0, 38, 11, a0 + 3, 50, corpo),
            Box(4, a0, 42, 6, a0 + 2, 49, gancho),
            Box(7, a0 + 3, 31, 8, a0 + 4, 38, fio),
            Box(6, a0 + 3, 22, 9, a0 + 5, 31, fone)]


def radio_boxes():
    """Rádio de balcão (caixa de madeira, alto-falante e dial âmbar, antena)."""
    zb = Z_BALCAO

    def corpo(k, L, A, z):
        if k == "top":
            return ("marrom", 3)
        if k == "side":
            if 5 <= L < 9 and zb + 1 <= z < zb + 6:
                return ("escuro", 1) if int(z) % 2 == 0 else ("marrom", 0)  # alto-falante
            if 10 <= L < 12 and zb + 3 <= z < zb + 5:
                return ("ambar", 1) if int(L) != 11 else ("ambar", 0)  # dial
            if 10 <= L < 12 and zb + 1 <= z < zb + 2:
                return ("creme", 3)  # botões
        return ("marrom", 2)
    return [Box(4, 7, zb, 13, 11, zb + 7, corpo),
            Box(11, 8, zb + 7, 12, 9, zb + 17, lambda k, L, A, z: ("conc", 3 if k == "top" else 2))]


def prato_boxes(zb=Z_BALCAO):
    """Prato com comida pela metade (sanduíche mordido e batatas) e garfo."""
    cx, ca = 8, 8

    def m(k, L, A, z):
        d = (L - cx) ** 2 + (A - ca) ** 2
        if d >= 4.6 ** 2:
            if k == "top" and 12.5 <= L < 13.5 and 5 <= A < 11:
                return ("conc", 3)  # garfo
            return None
        if k != "top":
            return ("conc", 3)
        if d >= 3.6 ** 2:
            return ("branco", 2) if L + A < 16 else ("branco", 1)  # aba
        if 5 <= L < 9 and 6 <= A < 10 and not ((L - 9) ** 2 + (A - 8) ** 2 < 3):
            if A < 7 or L < 6:
                return ("ambar", 1)  # pão
            return ("terra", 1) if rnd(int(L), int(A), 91) < 0.5 else ("terra", 2)  # recheio
        if 9 <= L < 11 and 5 <= A < 10 and rnd(int(L), int(A), 92) < 0.55:
            return ("ambar", 2)  # batatas
        if rnd(int(L), int(A), 93) < 0.12:
            return ("creme", 2)  # migalhas
        return ("branco", 2)
    return [Box(2, 2, zb, 14, 14, zb + 1, m)]


def bilhete_boxes(seed, zb=0, ang=0.35):
    """Papel/bilhete genérico (documentos): folha girada com linhas escritas e uma dobra."""
    ca, sa = math.cos(ang), math.sin(ang)

    def m(k, L, A, z):
        u = (L - 8) * ca + (A - 8) * sa
        v = -(L - 8) * sa + (A - 8) * ca
        if abs(u) > 3.6 or abs(v) > 4.8:
            return None
        if abs(v) < 0.5:
            return ("creme", 2)  # dobra
        row = v + 4.8
        if abs(u) < 2.7 and 0.8 < row < 9 and int(row) % 2 == 1 and rnd(int(u * 2), int(row), seed) < 0.75:
            if int(row) == 7 and u > 0.5:
                return ("creme", 3)  # linha curta
            return ("asf", 2)  # escrita
        return ("creme", 3) if u + v < 3 else ("branco", 2)
    return [Box(0, 0, zb, CELL, CELL, zb, m)]


def balcao_recepcao_boxes():
    """Balcão da recepção do motel (módulo): madeira em painéis, tampo claro."""
    zr = Z_RECEPCAO

    def corpo(k, L, A, z):
        if z < 3:
            return ("marrom", 0)  # rodapé
        if k == "side" and int(L) % 4 == 0:
            return ("marrom", 1)
        if k == "side" and (int(z) == 14 or int(z) == 15):
            return ("marrom", 3)  # friso
        return ("marrom", 2) if rnd(int(L), int(z), 94) > 0.1 else ("marrom", 1)

    def tampo(k, L, A, z):
        if k == "top":
            return ("creme", 2) if rnd(int(L), int(A), 95) < 0.15 else ("creme", 3)
        return ("creme", 1)
    return [Box(0, 3, 0, 16, 13, zr - 2, corpo), Box(0, 2, zr - 2, 16, 14, zr, tampo)]


def livro_hospedes_boxes():
    """Livro de hóspedes aberto sobre o balcão da recepção, com caneta."""
    zr = Z_RECEPCAO

    def capa(k, L, A, z):
        return ("marrom", 1) if k == "top" else ("marrom", 0)

    def paginas(k, L, A, z):
        if k != "top":
            return ("creme", 2)
        if 7.6 <= L < 8.4:
            return ("creme", 1)  # lombada
        lp = L - 4 if L < 8 else L - 8.5
        if 0.5 < lp < 3.2 and int(A * 2) % 3 == 0 and rnd(int(L * 2), int(A * 2), 96) < 0.8:
            return ("azul", 1) if L >= 8 and A > 8 else ("asf", 3)  # nomes; o último em tinta azul
        return ("branco", 2) if L < 8 else ("branco", 1)

    def caneta(k, L, A, z):
        return ("escuro", 1) if L < 13 else ("conc", 3)
    return [Box(3, 4, zr, 13, 12, zr + 1, capa),
            Box(3.5, 4.5, zr + 1, 12.5, 11.5, zr + 2, paginas),
            Box(10, 12.5, zr, 14, 13.5, zr + 1, caneta)]


def placa_trilha_ashford_boxes(orient):
    """Placa de madeira TRILHA DE SERVIÇO / ASHFORD 9 KM (5 células, dois postes)."""
    n = 80
    l1, l2 = "TRILHA DE SERVIÇO", "ASHFORD 9 KM"
    u1, u2 = n / 2 - text_width(l1) / 2, n / 2 - text_width(l2) / 2 - 3
    ced = u1 + l1.index("Ç") * 4 + 1  # cedilha

    def board(k, L, A, z):
        u = L if orient == "x" else n - L
        if k != "side":
            return ("marrom", 3)
        if u < 1.5 or u >= n - 1.5 or z < 25 or z >= 46:
            return ("marrom", 1)  # moldura
        if text_on(l1, u - u1, 43 - z) or (int(u) == int(ced) and 38 <= z < 39):
            return ("creme", 3)
        if text_on(l2, u - u2, 33 - z):
            return ("creme", 3)
        au = u - (u2 + text_width(l2) + 3)  # seta para a direita
        if 0 <= au < 5 and (abs(z - 31) < 0.6 or (au >= 2 and abs(z - 31) < 5 - au)):
            return ("creme", 3)
        g = vnoise(u / 6, z / 1.5, 97)
        return ("marrom", 2) if g > 0.3 else ("marrom", 1)
    b = []
    for l in (8, 69):
        b.append(Box(l, 6, 0, l + 3, 9, 48, lambda k, L, A, z: ("marrom", 2 if k == "top" else 1)))
    b.append(Box(0, 9, 24, n, 11, 47, board))
    return b


# --------------------------------------------------------------------------------------
# Vegetação e pedras (2D)
# --------------------------------------------------------------------------------------

def pinheiro(seed, H, wmax, cells=1):
    cv = Canvas(cells, cells, H + 4, margin=max(0, wmax - 8 * cells))
    cxw = cells * 8
    bx, by = cv.screen(cxw, cxw)
    X, Y = cv.grid()
    N = noise_grid(cv.W, cv.H, seed)
    trunk = (np.abs(X - bx) < 2.5) & (Y > by - H * 0.3) & (Y < by + 1)
    cv.put(trunk, np.where(X < bx, 2, 1), "marrom", np.where(trunk, 0.0, 0.0))
    tiers = 7
    top = by - H
    canopy_bottom = by - H * 0.14
    span = canopy_bottom - top
    for t in range(tiers):
        f = (t + 1) / tiers
        y0 = top + span * (t / tiers) * 0.85
        y1 = top + span * (f * 0.9 + 0.1)
        w = wmax * (0.25 + 0.75 * f)
        tt = np.clip((Y - y0) / (y1 - y0), 0, 1)
        jag = (noise_grid(cv.W, cv.H, seed + t, 2) - 0.5) * 5 + np.sin(X * 0.9 + t) * 1.5
        half = w * tt + jag * tt
        m = (Y >= y0) & (Y < y1 + 2 * (N - 0.5)) & (np.abs(X - bx) < half)
        u = (X - bx) / np.maximum(half, 1)
        shade = -0.9 * u + 0.6 - 1.2 * tt ** 3 + (N - 0.5) * 1.1
        lvl = np.round(1.6 + shade * 1.3).astype(int)
        cv.put(m, lvl, "verde", Y * 0 + t)
    img, anc = canvas_piece(cv)
    return img, anc


def arvore(seed, H, R, autumn=False):
    cv = Canvas(1, 1, H + 4, margin=max(0, R + 4 - 8))
    bx, by = cv.screen(8, 8)
    X, Y = cv.grid()
    trunk = (np.abs(X - bx - (Y - by) * 0.05) < 3) & (Y > by - H * 0.55) & (Y < by + 1)
    cv.put(trunk, np.where(X < bx, 2, 1), "marrom", np.zeros_like(X))
    for t in range(3):  # galhos
        ang = -1.2 + t * 1.2
        ex, ey = bx + math.sin(ang) * R * 0.6, by - H * 0.5 - math.cos(ang) * R * 0.4
        d = np.abs((X - bx) * (ey - (by - H * 0.4)) - (Y - (by - H * 0.4)) * (ex - bx)) / math.hypot(ex - bx, ey - by + H * 0.4)
        within = (Y < by - H * 0.4) & (Y > ey) & (np.minimum(X, bx) <= np.maximum(X, ex) + 1) & (np.abs(X - (bx + ex) / 2) < abs(ex - bx) / 2 + 1)
        cv.put((d < 1.2) & within, np.full(X.shape, 1), "marrom", np.full(X.shape, 0.5))
    cy = by - H + R
    sph = []
    for s in range(14):
        a, rr = rnd(seed, s, 1) * 6.28, math.sqrt(rnd(seed, s, 2)) * R * 0.65
        sph.append((bx + math.cos(a) * rr, cy + math.sin(a) * rr * 0.8, R * (0.3 + rnd(seed, s, 3) * 0.2)))
    sph.sort(key=lambda s: s[1])
    blob_layer(cv, sph, "verde", seed, 2.6, 2.2, 0.9, depth_bias=1000)
    if autumn:
        img = cv.img
        N = noise_grid(cv.W, cv.H, seed + 7, 2)
        a = img[:, :, 3] > 0
        light = a & (N < 0.35) & (Y < by - H * 0.45)
        for c in (RAMPS["verde"][4], RAMPS["verde"][5]):
            mm = light & np.all(img[:, :, :3] == rgb(c), axis=2)
            img[mm] = rgb(RAMPS["ambar"][1] if c == RAMPS["verde"][5] else RAMPS["ambar"][0]) + (255,)
    return canvas_piece(cv)


def arbusto(seed, R, n=7):
    cv = Canvas(1, 1, int(R * 2.2) + 2, margin=max(0, int(R) - 6))
    bx, by = cv.screen(8, 8)
    sph = []
    for s in range(n):
        a, rr = rnd(seed, s, 1) * 6.28, math.sqrt(rnd(seed, s, 2)) * R * 0.6
        sph.append((bx + math.cos(a) * rr * 1.3, by - R * 0.8 + math.sin(a) * rr * 0.6, R * (0.4 + rnd(seed, s, 3) * 0.25)))
    blob_layer(cv, sph, "verde", seed, 2.4, 2.0, 0.9)
    return canvas_piece(cv)


def tufo(seed, n=16, h=10, dry=False):
    cv = Canvas(1, 1, h + 3, margin=0)
    bx, by = cv.screen(8, 8)
    img = cv.img
    for s in range(n):
        x0 = bx + (rnd(seed, s, 1) - 0.5) * 14
        y0 = by + (rnd(seed, s, 2) - 0.5) * 5
        ln = h * (0.5 + rnd(seed, s, 3) * 0.5)
        lean = (rnd(seed, s, 4) - 0.5) * 1.2
        col = RAMPS["verde"][2 + int(rnd(seed, s, 5) * 4)]
        if dry and rnd(seed, s, 6) < 0.4:
            col = RAMPS["creme"][1]
        for t in range(int(ln)):
            px, py = int(round(x0 + lean * t)), int(round(y0 - t))
            for dx in ((0, 1) if t < ln * 0.6 else (0,)):
                if 0 <= px + dx < cv.W and 0 <= py < cv.H:
                    img[py, px + dx] = rgb(col if t > 1 else RAMPS["verde"][1]) + (255,)
    return img, (cv.ax, cv.ay)


def pedra(seed, R, cells=1, cluster=1):
    cv = Canvas(cells, cells, int(R * 2) + 4, margin=max(0, int(R) - 8 * cells + 2))
    bx, by = cv.screen(8 * cells, 8 * cells)
    sph = []
    for s in range(cluster):
        dx = (rnd(seed, s, 1) - 0.5) * R * (1.2 if cluster > 1 else 0)
        rr = R * (1 if s == 0 else 0.55)
        sph.append((bx + dx, by - rr * 0.35 + (rnd(seed, s, 2) - 0.5) * 3, rr))
    sph.sort(key=lambda s: s[1])
    blob_layer(cv, sph, "conc", seed, 0.3, 3.0, 0.12, facets=11)
    # base achatada: corta o que fica abaixo do chão
    X, Y = cv.grid()
    cv.img[(Y > by + 3)] = 0
    return canvas_piece(cv)


def heightfield(seed, cw, peak, rocks=0.06, logs=(), wet=True):
    """Monte de terra do deslizamento (colunas de 2 x 2 px) com pedras e troncos.
    A tampa de cada coluna é sombreada pela inclinação (luz do alto à esquerda: +y claro, +x escuro)."""
    size = cw * CELL
    n = size // 2
    boxes = []
    hs, rk = {}, {}
    for i in range(n):
        for j in range(n):
            cx, cy = (i + 0.5) * 2 - size / 2, (j + 0.5) * 2 - size / 2
            d = math.hypot(cx * (1 + 0.3 * math.sin(j * 0.2 + seed)), cy) / (size / 2)
            d += (vnoise(i / 6, j / 6, seed) - 0.5) * 0.5
            h = peak * max(0.0, 1 - d) ** 1.1 + (vnoise(i / 2, j / 2, seed + 4) - 0.5) * 3
            rv = vnoise(i / 2.5, j / 2.5, seed + 1)
            rock = rv > 1 - rocks * 2.2 and h > 6
            if rock:
                h += 6 * (rv - (1 - rocks * 2.2)) / (rocks * 2.2)
            hs[(i, j)] = h
            rk[(i, j)] = rock
    for (i, j), h in hs.items():
        if h < 1:
            continue
        hi = int(h)
        g = lambda a, b: hs.get((a, b), 0.0)
        slope = (g(i, j - 1) - g(i, j + 1)) * 0.35 - (g(i - 1, j) - g(i + 1, j)) * 0.35
        rock = rk[(i, j)]

        def m(k, L, A, z, rock=rock, i=i, j=j, hi=hi, slope=slope):
            r = rnd(i, j, int(z), seed + 3)
            if rock:
                if k == "top":
                    return ("conc", max(0, min(3, int(round(1.5 + slope * 0.8 + (r - 0.5))))))
                return ("conc", 0) if r > 0.3 else ("terra", 1)
            if k == "top":
                if wet and hi < 3 and r < 0.3:
                    return ("vidro", 1)
                if r < 0.04:
                    return ("conc", 1)
                if r < 0.09:
                    return ("verde", 2)
                v = 1.4 + slope + (vnoise(i / 3, j / 3, seed + 5) - 0.5) * 1.2 + (r - 0.5) * 0.6
                return ("terra", max(0, min(3, int(round(v)))))
            return ("terra", 1) if r > 0.25 else (("terra", 0) if r > 0.08 else ("conc", 0))
        boxes.append(Box(2 * i, 2 * j, 0, 2 * i + 2, 2 * j + 2, hi, m))
    for l0, a0, l1, a1, zz in logs:
        def bark(k, L, A, z):
            if k == "end":
                return ("creme", 2) if int(math.hypot(A - a0 - 2, z - zz - 2)) % 2 else ("terra", 3)
            return ("marrom", 1 + (rnd(int(L) // 2, int(A + z), 88) > 0.5))
        boxes.append(Box(l0, a0, zz, l1, a1, zz + 5, bark))
    return boxes


# --------------------------------------------------------------------------------------
# Catálogo
# --------------------------------------------------------------------------------------

def catalog():
    P = []

    def floor(nome, prio, mat, desc, orients=("-",)):
        P.append(dict(nome=nome, grupo="chao", camada="chao", prioridade=prio, nl=1, na=1, altura=0,
                      orients=orients, boxes=lambda o, mat=mat: [Box(0, 0, 0, CELL, CELL, 0, mat)],
                      contorno=False, solido=False, descricao=desc))

    # chão
    floor("chao_asfalto_a", 1, asphalt(1), "Asfalto")
    floor("chao_asfalto_b", 1, asphalt(2, cracks=[(21, 2, 4, 20, 0.3)]), "Asfalto com rachadura")
    floor("chao_asfalto_c", 1, asphalt(3, patch=(3, 4, 13, 12)), "Asfalto com remendo")
    floor("chao_asfalto_d", 1, asphalt(4, puddle=(8, 8, 6, 4.5)), "Asfalto com poça")
    floor("chao_asfalto_e", 2, asphalt(5, oil=(9, 7, 4), cracks=[(23, 12, 3, 10, 0.2)]), "Asfalto com mancha de óleo")
    floor("chao_asfalto_f", 2, asphalt(6, mud=0.35), "Asfalto sujo de lama")

    for nome, desc, fn in (
            ("chao_asfalto_faixa", "Faixa central amarela dupla (contínua)",
             lambda o: asphalt(7, lines=[(4.5, 6.5, "ambar", 1, False), (9.5, 11.5, "ambar", 1, False)])),
            ("chao_asfalto_faixa_trac", "Faixa central amarela tracejada",
             lambda o: asphalt(8, lines=[(7, 9, "ambar", 1, True)])),
            ("chao_asfalto_borda", "Linha branca contínua da borda", lambda o: asphalt(9, lines=[(2, 4, "branco", 1, False)])),
            ("chao_asfalto_vaga", "Linha de vaga do estacionamento", lambda o: asphalt(12, lines=[(0, 2, "branco", 1, False)]))):
        for o in ("x", "y"):
            P.append(dict(nome=f"{nome}_{o}", grupo="chao", camada="chao", prioridade=1, nl=1, na=1, altura=0,
                          orients=(o,), suffix=False, boxes=lambda oo, fn=fn: [Box(0, 0, 0, CELL, CELL, 0, fn(oo))],
                          contorno=False, solido=False, descricao=desc))
    floor("chao_calcada", 1, concrete_slab(13), "Calçada de placas de concreto")
    floor("chao_calcada_b", 1, concrete_slab(14, crack=True, stains=0.22), "Calçada trincada e manchada")
    for o in ("x", "y"):
        P.append(dict(nome=f"chao_calcada_meiofio_{o}", grupo="chao", camada="chao", prioridade=2, nl=1, na=1,
                      altura=0, orients=(o,), suffix=False,
                      boxes=lambda oo: [Box(0, 0, 0, CELL, CELL, 0, concrete_slab(15, curb=True))],
                      contorno=False, solido=False, descricao="Calçada com meio-fio (borda de baixo)"))
    floor("chao_grama", 1, grass(16), "Grama")
    floor("chao_grama_b", 1, grass(17, dry=0.08), "Grama com capim seco")
    floor("chao_grama_c", 2, grass(18, flowers=0.03, dirt=0.2), "Grama falhada com florzinhas")
    floor("chao_terra", 1, dirt(19), "Terra")
    floor("chao_terra_b", 1, dirt(20, pebbles=0.15), "Terra com pedrinhas")
    floor("chao_lama", 1, dirt(21, wet=0.45), "Lama molhada")
    floor("chao_lama_trilha", 2, dirt(22, wet=0.25, tracks=True), "Lama com marcas de pneu")
    floor("chao_cascalho", 1, gravel(23), "Cascalho")
    floor("chao_cascalho_b", 2, gravel(24, grassy=0.3), "Cascalho com mato")
    floor("chao_lanchonete", 1, floor_lanchonete, "Piso xadrez da lanchonete")
    floor("chao_motel_carpete", 1, floor_carpete, "Carpete do quarto do motel")

    def obj(nome, prio, nl, na, altura, boxes, desc, orients=("-",), contorno=True, camada="objeto",
            solido=True, grupo="objeto", **extra):
        P.append(dict(nome=nome, grupo=grupo, camada=camada, prioridade=prio, nl=nl, na=na, altura=altura,
                      orients=orients, boxes=boxes, contorno=contorno, solido=solido, descricao=desc, **extra))

    # decalques
    def decal(nome, nl, na, mat, desc, prio=1):
        obj(nome, prio, nl, na, 0, [Box(0, 0, 0, nl * CELL, na * CELL, 0, mat)], desc, contorno=False,
            camada="decoracao", solido=False, grupo="decoracao")
    decal("decal_rachadura_a", 3, 3, decal_crack(31, 48), "Rachadura grande ramificada")
    decal("decal_rachadura_b", 2, 2, decal_crack(32, 32, 0.3), "Rachadura média")
    decal("decal_poca_a", 3, 2, decal_blob(33, 48, 32, "poca"), "Poça d'água")
    decal("decal_poca_b", 2, 2, decal_blob(34, 32, 32, "poca"), "Poça pequena")
    decal("decal_remendo", 3, 2, decal_blob(35, 48, 32, "remendo"), "Remendo de asfalto")
    decal("decal_oleo", 2, 2, decal_blob(36, 32, 32, "oleo"), "Mancha de óleo")
    decal("decal_lama_a", 4, 4, decal_blob(37, 64, 64, "lama"), "Lama espalhada (deslizamento, carros)")
    decal("decal_lama_b", 3, 2, decal_blob(38, 48, 32, "lama"), "Lama espalhada pequena")
    decal("decal_terra", 2, 2, decal_blob(39, 32, 32, "terra"), "Terra solta sobre o asfalto")
    decal("decal_lixo_a", 2, 2, decal_scatter(40, 32, 32, "lixo"), "Lixo espalhado")
    decal("decal_lixo_b", 3, 3, decal_scatter(41, 48, 48, "lixo"), "Lixo espalhado (mais)")
    decal("decal_folhas", 2, 2, decal_scatter(42, 32, 32, "folhas"), "Folhas secas", 2)
    decal("decal_galhos", 3, 3, decal_scatter(43, 48, 48, "galhos"), "Galhos quebrados")

    # paredes
    for style, (fn, h, tipos) in WALLS.items():
        lado = "frente (fachada)" if style.endswith("ext") else "fundo (interior)"
        for tipo in tipos:
            prio = 1 if tipo in ("lisa", "porta", "janela") else 2
            P.append(dict(nome=f"parede_{style}_{tipo}", grupo="parede", camada="parede", prioridade=prio,
                          nl=1, na=1, altura=h, orients=("x", "y"), boxes=wall_boxes(style, tipo),
                          contorno=False, solido=tipo != "porta",
                          descricao=f"Parede {style.split('_')[0]} {tipo.replace('_', ' ')}, face {lado}"))
        if style.endswith("ext"):
            P.append(dict(nome=f"canto_{style}", grupo="parede", camada="parede", prioridade=1, nl=1, na=1,
                          altura=h, orients=("-",), boxes=corner_boxes(style), contorno=False, solido=True,
                          descricao="Pilar de canto externo (fecha frente + lateral)"))

    # telhados
    obj("telhado_motel", 1, 1, MOTEL_DEPTH, ROOF_EAVE + 32, roof_motel_boxes(), "Telhado do motel (módulo de 1 célula)",
        ("x", "y"), contorno=False, camada="telhado", solido=False, grupo="telhado", elevacao=MOTEL_H)
    obj("telhado_motel_fim", 1, 1, MOTEL_DEPTH, ROOF_EAVE + 32, roof_motel_boxes(end=True),
        "Telhado do motel, ponta com oitão (vai na última célula)", ("x", "y"), contorno=False, camada="telhado",
        solido=False, grupo="telhado", elevacao=MOTEL_H)
    obj("telhado_lanchonete", 1, 1, 1, LANCH_ROOF, roof_flat_boxes(90), "Laje da lanchonete (manta e brita)",
        contorno=False, camada="telhado", solido=False, grupo="telhado", elevacao=LANCH_ROOF - 4)
    obj("telhado_lanchonete_b", 2, 1, 1, LANCH_ROOF, roof_flat_boxes(91, dirty=True), "Laje com poça e lixo",
        contorno=False, camada="telhado", solido=False, grupo="telhado", elevacao=LANCH_ROOF - 4)

    def elevated(boxes, dz):
        for b in boxes:
            b.z0 += dz
            b.z1 += dz
        return boxes
    obj("ar_condicionado_teto", 1, 2, 2, LANCH_ROOF + 18, elevated(ar_condicionado_boxes(), LANCH_ROOF),
        "Ar-condicionado sobre a laje", camada="telhado", solido=False, grupo="telhado", elevacao=LANCH_ROOF)
    obj("letreiro_lanchonete", 1, 10, 1, LANCH_ROOF + 32,
        lambda o: elevated(letreiro_lanchonete_boxes(o), LANCH_ROOF),
        "Letreiro de letras soltas sobre a platibanda (néon apagado, âmbar)", ("x", "y"), contorno=True,
        camada="sobreposicao", solido=False, elevacao=LANCH_ROOF)

    # motel
    obj("passarela", 1, 1, 3, ANDAR + 28, passarela_boxes(), "Passarela do 2º andar com guarda-corpo (módulo)",
        ("x", "y"), contorno=False, solido=False, elevacao=ANDAR - 5)
    obj("passarela_pilar", 1, 1, 3, ANDAR + 28, passarela_boxes(True), "Passarela com pilar de apoio",
        ("x", "y"), contorno=False, solido=False)
    obj("escada", 1, 7, 2, ANDAR + 27, escada_boxes(), "Escada externa até a passarela (sobe para +L)",
        ("x", "y"), contorno=False)

    # carros
    for nome, kind, color, seed, mud, desc in (
            ("carro_a", "sedan", "azul", 101, 0.2, "Sedã azul abandonado"),
            ("carro_b", "perua", "creme", 102, 0.3, "Perua bege (a da lanterna)"),
            ("carro_c", "picape", "verde", 103, 0.3, "Picape verde"),
            ("carro_d", "sedan", "cinza", 104, 0.15, "Sedã cinza empoeirado"),
            ("carro_e", "perua", "marrom", 105, 0.25, "Perua marrom"),
            ("carro_f", "picape", "creme", 106, 0.7, "Picape bege enlameada (deslizamento)")):
        obj(nome, 1, 7, 3, 40, car_boxes(kind, color, seed, mud), desc, ("x", "y"))

    # deslizamento
    obj("deslizamento_a", 1, 2, 2, 34, heightfield(80, 2, 26), "Monte de terra e pedras", contorno=False)
    obj("deslizamento_b", 1, 2, 2, 34, heightfield(90, 2, 22, logs=[(2, 12, 30, 16, 12)]),
        "Monte de terra com tronco", contorno=False)
    obj("deslizamento_grande", 1, 8, 8, 64,
        heightfield(95, 8, 54, rocks=0.05, logs=[(10, 40, 90, 45, 30), (50, 70, 120, 75, 18), (30, 90, 70, 95, 22)]),
        "Monte grande de terra, pedras e troncos (bloqueia a estrada)", contorno=False)

    # objetos da parada
    obj("maquina_refrigerante", 1, 2, 1, 54, maquina_boxes, "Máquina de refrigerante", ("x", "y"))
    obj("freezer_gelo", 1, 2, 1, 30, freezer_boxes, "Freezer de gelo", ("x", "y"))
    obj("mesa_piquenique", 1, 3, 3, 20, mesa_piquenique_boxes(), "Mesa de piquenique", ("x", "y"))
    obj("cacamba", 1, 4, 2, 34, cacamba_boxes, "Caçamba de lixo", ("x", "y"))
    obj("lixeira", 1, 1, 1, 28, lixeira_boxes(), "Lata de lixo de metal")
    obj("lixeira_tombada", 2, 2, 1, 8, lixeira_boxes(True), "Lata de lixo tombada", ("x", "y"), solido=False)
    obj("caixa_papelao", 2, 1, 1, 10, caixa_papelao_boxes(), "Caixa de papelão", solido=False)
    obj("pneu", 2, 1, 1, 4, pneu_boxes(), "Pneu velho", solido=False)
    obj("poste", 1, 1, 1, 114, poste_sodio_boxes(), "Poste com luz de sódio", contorno=False)
    obj("poste_madeira", 1, 1, 1, 178, poste_madeira_boxes(), "Poste de madeira com transformador", contorno=False)
    obj("fios", 1, 8, 1, WIRE_Z, fios_boxes(), "Fios entre dois postes de madeira (8 células)", ("x", "y"),
        contorno=False, camada="sobreposicao", solido=False, elevacao=WIRE_Z - 13)
    obj("placa_curva", 2, 1, 1, 56, lambda o: placa_boxes("curva", o), "Placa de curva (amarela)", ("x", "y"),
        contorno=False)
    obj("placa_obras", 1, 1, 1, 56, lambda o: placa_boxes("obras", o), "Placa de obras (laranja)", ("x", "y"),
        contorno=False)
    obj("placa_velocidade", 2, 1, 1, 56, lambda o: placa_boxes("velocidade", o), "Placa de velocidade",
        ("x", "y"), contorno=False)
    obj("cone", 1, 1, 1, 20, cone_boxes(), "Cone de trânsito", solido=False)
    obj("cavalete", 1, 4, 1, 47, cavalete_boxes, "Cavalete ESTRADA FECHADA", ("x", "y"))
    obj("guard_rail", 1, 2, 1, 22, guard_rail_boxes(), "Guard-rail (módulo de 2 células)", ("x", "y"))
    obj("guard_rail_torto", 1, 2, 1, 22, guard_rail_boxes(True), "Guard-rail torto/quebrado", ("x", "y"))
    obj("placa_motel", 1, 4, 1, 112, letreiro_motel_boxes("x"), "Letreiro do motel (MOTEL / VAGAS, néon apagado)",
        contorno=True, camada="sobreposicao")
    obj("placa_motel_y", 2, 4, 1, 112, letreiro_motel_boxes("y"), "Letreiro do motel girado", orients=("y",),
        contorno=True, camada="sobreposicao", suffix=False)
    obj("placa_lanchonete", 2, 3, 1, 68, placa_lanchonete_boxes, "Placa da lanchonete em dois postes", ("x", "y"),
        contorno=True, camada="sobreposicao")
    obj("placa_trilha", 2, 1, 1, 28, placa_trilha_boxes(), "Placa da trilha de serviço", contorno=True)

    # interior
    obj("balcao", 1, 1, 1, Z_BALCAO, balcao_boxes(), "Balcão da lanchonete (módulo)", ("x", "y"))
    obj("banquinho", 1, 1, 1, 18, banquinho_boxes(), "Banquinho giratório do balcão")
    obj("mesa", 1, 1, 1, 21, mesa_boxes(), "Mesa com prato pela metade e xícara")
    obj("caixa_registradora", 1, 1, 1, Z_BALCAO + 11, caixa_boxes(), "Caixa registradora com gaveta aberta",
        elevacao=Z_BALCAO, sobre="balcao", solido=False)
    obj("telefone", 1, 1, 1, Z_BALCAO + 5, telefone_boxes(), "Telefone (mudo) sobre o balcão",
        elevacao=Z_BALCAO, sobre="balcao", solido=False)
    obj("cama", 1, 3, 2, 26, cama_boxes(), "Cama do motel (salvar)", ("x", "y"))
    obj("criado_mudo", 2, 1, 1, 18, criado_mudo_boxes(), "Criado-mudo do quarto")

    # objetos de interação (T-060)
    obj("telefone_parede", 1, 1, 1, 50, telefone_parede_boxes(), "Telefone de parede da lanchonete (fone pendurado)",
        ("x", "y"), solido=False, elevacao=22)
    obj("radio", 1, 1, 1, Z_BALCAO + 17, radio_boxes(), "Rádio de balcão", elevacao=Z_BALCAO, sobre="balcao",
        solido=False)
    obj("prato", 1, 1, 1, Z_BALCAO + 1, prato_boxes(), "Prato com comida pela metade (sobre o balcão)",
        elevacao=Z_BALCAO, sobre="balcao", solido=False)
    obj("bilhete", 1, 1, 1, 0, bilhete_boxes(98), "Papel/bilhete no chão (documentos)", solido=False)
    obj("bilhete_balcao", 1, 1, 1, Z_BALCAO, bilhete_boxes(99, Z_BALCAO, -0.25),
        "Papel/bilhete sobre o balcão (documentos)", elevacao=Z_BALCAO, sobre="balcao", solido=False)
    obj("balcao_recepcao", 1, 1, 1, Z_RECEPCAO, balcao_recepcao_boxes(), "Balcão da recepção do motel (módulo)",
        ("x", "y"))
    obj("livro_hospedes", 1, 1, 1, Z_RECEPCAO + 2, livro_hospedes_boxes(), "Livro de hóspedes aberto, com caneta",
        elevacao=Z_RECEPCAO, sobre="balcao_recepcao", solido=False)
    obj("placa_trilha_ashford", 1, 5, 1, 48, placa_trilha_ashford_boxes,
        "Placa TRILHA DE SERVIÇO / ASHFORD 9 KM", ("x", "y"))

    # natureza (2D)
    def nat(nome, prio, nl, fn, desc, solido=True, h=0, camada="objeto"):
        P.append(dict(nome=nome, grupo="natureza", camada=camada, prioridade=prio, nl=nl, na=nl, altura=h,
                      orients=("-",), sprite=fn, contorno=False, solido=solido, descricao=desc))
    nat("pinheiro_a", 1, 1, lambda: pinheiro(201, 150, 30), "Pinheiro alto", h=150)
    nat("pinheiro_b", 1, 1, lambda: pinheiro(202, 120, 26), "Pinheiro médio", h=120)
    nat("pinheiro_c", 2, 1, lambda: pinheiro(203, 80, 18), "Pinheiro jovem", h=80)
    nat("arvore_a", 1, 1, lambda: arvore(204, 104, 42), "Árvore de copa larga", h=104)
    nat("arvore_b", 2, 1, lambda: arvore(205, 88, 34, autumn=True), "Árvore amarelando", h=88)
    nat("arbusto_a", 1, 1, lambda: arbusto(206, 15, 9), "Arbusto", h=32)
    nat("arbusto_b", 1, 1, lambda: arbusto(207, 9, 5), "Arbusto pequeno", h=20)
    nat("tufo_grama_a", 1, 1, lambda: tufo(208), "Tufo de capim", solido=False, h=9)
    nat("tufo_grama_b", 1, 1, lambda: tufo(209, 20, 13, dry=True), "Tufo de capim alto e seco", solido=False, h=12)
    nat("tufo_grama_c", 2, 1, lambda: tufo(210, 9, 6), "Mato na rachadura", solido=False, h=6)
    nat("pedra_a", 1, 1, lambda: pedra(211, 7), "Pedra pequena", solido=False, h=10)
    nat("pedra_b", 1, 2, lambda: pedra(212, 15, 2), "Pedra grande", h=24)
    nat("pedra_c", 2, 2, lambda: pedra(213, 12, 2, 3), "Pedras amontoadas", h=20)
    nat("saco_lixo", 2, 1, lambda: saco_lixo_canvas(214), "Saco de lixo", solido=False, h=14)
    obj("tronco", 1, 4, 1, 12, tronco_boxes(), "Tronco caído", ("x", "y"), grupo="natureza")
    obj("toco", 2, 1, 1, 10, toco_boxes(), "Toco de árvore", grupo="natureza")
    return P


def bounds(boxes, orient):
    xs0 = min(b.l0 if orient != "y" else b.a0 for b in boxes)
    ys0 = min(b.a0 if orient != "y" else b.l0 for b in boxes)
    xs1 = max(b.l1 if orient != "y" else b.a1 for b in boxes)
    ys1 = max(b.a1 if orient != "y" else b.l1 for b in boxes)
    return [round(xs0, 2), round(ys0, 2), round(xs1, 2), round(ys1, 2)]


def build(saida):
    os.makedirs(saida, exist_ok=True)
    pecas, imgs = [], {}
    for p in catalog():
        for o in p["orients"]:
            nome = p["nome"] if (o == "-" or p.get("suffix") is False) else f"{p['nome']}_{o}"
            oo = "y" if o == "y" else "x"
            cw, ch = (p["nl"], p["na"]) if oo == "x" else (p["na"], p["nl"])
            if "sprite" in p:
                arr, anchor = p["sprite"]()
                box = [4, 4, 12, 12] if p["solido"] else [6, 6, 10, 10]
                box = [v * p["nl"] for v in box]
                altura = p["altura"]
            else:
                boxes = p["boxes"](oo) if callable(p["boxes"]) else p["boxes"]
                arr, anchor = render(boxes, cw, ch, oo, p["contorno"])
                box = bounds(boxes, oo)
                altura = int(math.ceil(max(b.z1 for b in boxes)))
            img = Image.fromarray(arr, "RGBA")
            img.save(os.path.join(saida, nome + ".png"), optimize=False)
            imgs[nome] = img
            e = {
                "nome": nome, "arquivo": nome + ".png", "grupo": p["grupo"], "camada": p["camada"],
                "prioridade": p["prioridade"], "tamanho": [img.width, img.height], "ancora": [int(anchor[0]), int(anchor[1])],
                "celulas": [cw, ch], "altura": altura, "caixa_mundo": box, "orientacao": "-" if o == "-" else oo,
                "solido": p["solido"], "provisorio": False, "descricao": p["descricao"],
            }
            for k in ("elevacao", "sobre"):
                if k in p:
                    e[k] = p[k]
            pecas.append(e)
    manifest = {
        "versao": 2,
        "tarefa": "T-066",
        "projecao": "iso 2:1; tela = (x - y, (x + y) / 2 - z)",
        "celula_mundo": CELL,
        "tile": [TILE_W, TILE_H],
        "escala": {"personagem_px": 47, "metro_px": 27, "andar": ANDAR, "carro_celulas": [7, 3]},
        "parede": {"andar": ANDAR, "espessura": WALL_T, "vao_porta": DOOR_H,
                   "altura": {k: v[1] for k, v in WALLS.items()},
                   "borda": "x: borda de cima (y = 0) da célula; y: borda esquerda (x = 0)"},
        "ancora": "pixel onde cai o canto (0, 0) do mundo da área da peça",
        "orientacao": "x: comprimento ao longo do x do mundo; y: girada (ao longo do y)",
        "camadas": ["chao", "decoracao", "parede", "objeto", "telhado", "sobreposicao"],
        "paleta": [h for _, h in PALETA],
        "pecas": pecas,
    }
    with open(os.path.join(saida, "kit_iso.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=1)
        f.write("\n")
    return manifest, imgs


def write_gpl(pasta):
    os.makedirs(pasta, exist_ok=True)
    with open(os.path.join(pasta, "paleta_estrada_lanchonete_motel.gpl"), "w", encoding="utf-8") as f:
        f.write("GIMP Palette\nName: Ashford - estrada, lanchonete e motel (T-066)\nColumns: 8\n#\n")
        for nome, h in PALETA:
            r, g, b = rgb(h)
            f.write(f"{r:3d} {g:3d} {b:3d}\t{nome}\n")


# --------------------------------------------------------------------------------------
# Prévias
# --------------------------------------------------------------------------------------

class Scene:
    def __init__(self, manifest, imgs, repo):
        self.info = {p["nome"]: p for p in manifest["pecas"]}
        self.imgs = imgs
        self.floor = {}
        self.decals = []
        self.items = []
        path = os.path.join(repo, "assets", "sprites", "iso", "protagonista_iso_48x48.png")
        self.prota = None
        if os.path.exists(path):
            sheet = Image.open(path).convert("RGBA")
            self.prota = sheet.crop((0, 0, 48, 48))

    def ground(self, names, i0, j0, i1, j1, seed=0, weights=None):
        names = names if isinstance(names, (list, tuple)) else [names]
        for i in range(i0, i1):
            for j in range(j0, j1):
                r = rnd(i, j, seed, 999)
                if weights:
                    acc, k = 0, 0
                    for k, w in enumerate(weights):
                        acc += w
                        if r < acc:
                            break
                    self.floor[(i, j)] = names[k]
                else:
                    self.floor[(i, j)] = names[int(r * len(names))]

    def put(self, nome, ci, cj):
        p = self.info[nome]
        if p["camada"] == "decoracao":
            self.decals.append((nome, ci, cj))
            return
        x0, y0, x1, y1 = p["caixa_mundo"]
        wx, wy = ci * CELL, cj * CELL
        z0 = p.get("elevacao", 0)
        self.items.append(dict(nome=nome, wx=wx, wy=wy, aabb=(wx + x0, wy + y0, z0, wx + x1, wy + y1, p["altura"])))

    def actor(self, ci, cj):
        wx, wy = ci * CELL, cj * CELL
        self.items.append(dict(nome=None, wx=wx, wy=wy, aabb=(wx - 5, wy - 5, 0, wx + 5, wy + 5, 46)))

    def wall(self, style, axis, line, a, b, doors=(), windows=(), special=None):
        special = special or {}
        for i in range(a, b):
            tipo = special.get(i) or ("porta" if i in doors else ("janela" if i in windows else "lisa"))
            nome = f"parede_{style}_{tipo}_{axis}"
            if axis == "x":
                self.put(nome, i, line)
            else:
                self.put(nome, line, i)

    def _rect(self, it):
        if it["nome"] is None:
            sx, sy = it["wx"] - it["wy"], (it["wx"] + it["wy"]) / 2
            return (sx - 24, sy - 46, sx + 24, sy + 2)
        p = self.info[it["nome"]]
        sx, sy = it["wx"] - it["wy"], (it["wx"] + it["wy"]) / 2
        ax, ay = p["ancora"]
        w, h = p["tamanho"]
        return (sx - ax, sy - ay, sx - ax + w, sy - ay + h)

    def order(self):
        items = self.items
        n = len(items)
        rects = [self._rect(it) for it in items]
        before = [set() for _ in range(n)]  # before[b] = {a: a desenha antes de b}

        def behind(a, b):
            ax0, ay0, az0, ax1, ay1, az1 = a
            bx0, by0, bz0, bx1, by1, bz1 = b
            if ax1 <= bx0:
                return True
            if bx1 <= ax0:
                return False
            if ay1 <= by0:
                return True
            if by1 <= ay0:
                return False
            if az1 <= bz0:
                return True
            if bz1 <= az0:
                return False
            return (ax0 + ax1 + ay0 + ay1) < (bx0 + bx1 + by0 + by1)
        for i in range(n):
            ri = rects[i]
            for j in range(i + 1, n):
                rj = rects[j]
                if ri[2] <= rj[0] or rj[2] <= ri[0] or ri[3] <= rj[1] or rj[3] <= ri[1]:
                    continue
                if behind(items[i]["aabb"], items[j]["aabb"]):
                    before[j].add(i)
                else:
                    before[i].add(j)
        key = [(it["aabb"][0] + it["aabb"][3] + it["aabb"][1] + it["aabb"][4], k) for k, it in enumerate(items)]
        done, out = [False] * n, []
        remaining = sorted(range(n), key=lambda k: key[k])
        while remaining:
            progressed = False
            nxt = []
            for k in remaining:
                if all(done[a] for a in before[k]):
                    done[k] = True
                    out.append(k)
                    progressed = True
                else:
                    nxt.append(k)
            if not progressed:  # ciclo: força o de menor profundidade
                k = nxt.pop(0)
                done[k] = True
                out.append(k)
            remaining = nxt
        return [items[k] for k in out]

    def render(self, skip=lambda nome: False):
        blits = []
        for (i, j), nome in sorted(self.floor.items(), key=lambda t: (t[0][0] + t[0][1], t[0][0])):
            sx, sy = (i - j) * CELL, (i + j) * CELL // 2
            ax, ay = self.info[nome]["ancora"]
            blits.append((self.imgs[nome], sx - ax, sy - ay))
        for nome, i, j in sorted(self.decals, key=lambda t: t[1] + t[2]):
            sx, sy = (i - j) * CELL, (i + j) * CELL // 2
            ax, ay = self.info[nome]["ancora"]
            blits.append((self.imgs[nome], sx - ax, sy - ay))
        for it in self.order():
            if it["nome"] is not None and skip(it["nome"]):
                continue
            sx, sy = it["wx"] - it["wy"], (it["wx"] + it["wy"]) // 2
            if it["nome"] is None:
                if self.prota:
                    blits.append((self.prota, int(sx) - 24, int(sy) - 46))
                continue
            ax, ay = self.info[it["nome"]]["ancora"]
            blits.append((self.imgs[it["nome"]], int(sx) - ax, int(sy) - ay))
        x0 = min(x for _, x, _ in blits) - 8
        y0 = min(y for _, _, y in blits) - 8
        x1 = max(x + im.width for im, x, _ in blits) + 8
        y1 = max(y + im.height for im, _, y in blits) + 8
        canvas = Image.new("RGBA", (x1 - x0, y1 - y0), rgb(OUTLINE) + (255,))
        for im, x, y in blits:
            canvas.alpha_composite(im, (x - x0, y - y0))
        return canvas, (x0, y0)


def scene_parada(manifest, imgs, repo):
    """Motel de 2 andares + lanchonete + estacionamento + estrada (no espírito da referência)."""
    s = Scene(manifest, imgs, repo)
    W, H = 58, 52
    s.ground(["chao_grama", "chao_grama_b", "chao_grama_c"], 0, 0, W, H, 1, (0.55, 0.3, 0.15))
    s.ground(["chao_cascalho", "chao_cascalho_b"], 8, 2, 42, 4, 2)
    s.ground(["chao_calcada", "chao_calcada_b"], 8, 10, 42, 14, 3, (0.8, 0.2))
    asf = ["chao_asfalto_a", "chao_asfalto_b", "chao_asfalto_c", "chao_asfalto_d", "chao_asfalto_e"]
    wts = (0.86, 0.06, 0.05, 0.0, 0.03)
    s.ground(asf, 4, 14, 52, 32, 4, wts)  # estacionamento
    s.ground(asf, 4, 32, 26, 36, 5, wts)  # entrada
    s.ground(["chao_calcada", "chao_calcada_b"], 24, 32, 44, 36, 6, (0.75, 0.25))
    s.ground(["chao_calcada", "chao_calcada_b"], 42, 20, 46, 36, 7, (0.75, 0.25))
    for i in range(10, 40, 4):  # vagas na frente do motel
        s.ground("chao_asfalto_vaga_y", i, 15, i + 1, 22)
    for j in range(16, 30, 4):  # vagas da direita
        s.ground("chao_asfalto_vaga_x", 46, j, 52, j + 1)
    # estrada (ao longo de x)
    s.ground(asf, 0, 37, W, 49, 8, wts)
    s.ground(["chao_calcada_meiofio_x"], 0, 36, W, 37)
    s.ground("chao_asfalto_borda_x", 0, 37, W, 38)
    s.ground("chao_asfalto_borda_x", 0, 48, W, 49)
    s.ground("chao_asfalto_faixa_x", 0, 43, W, 44)
    s.ground(asf, 4, 36, 26, 37, 9, wts)  # entrada corta a calçada
    s.ground(["chao_cascalho", "chao_cascalho_b"], 0, 49, W, 50, 10)
    # interiores
    s.ground("chao_motel_carpete", 10, 4, 38, 10)
    s.ground("chao_lanchonete", 28, 22, 42, 32)

    # decalques
    for nome, i, j in (("decal_rachadura_a", 14, 25), ("decal_rachadura_b", 33, 17), ("decal_poca_a", 20, 28),
                       ("decal_remendo", 8, 29), ("decal_oleo", 23, 18), ("decal_lixo_a", 26, 12),
                       ("decal_lixo_b", 43, 33), ("decal_rachadura_a", 6, 44), ("decal_rachadura_b", 30, 39),
                       ("decal_poca_b", 40, 45), ("decal_remendo", 18, 40), ("decal_rachadura_a", 48, 41),
                       ("decal_poca_b", 47, 25), ("decal_oleo", 37, 17), ("decal_folhas", 2, 12),
                       ("decal_lixo_a", 9, 33), ("decal_rachadura_b", 52, 20), ("decal_terra", 1, 30)):
        s.put(nome, i, j)

    # motel: x 10..38, y 4..10 (2 andares); passarela y 10..13; escada x 3..10
    s.wall("motel_int", "x", 4, 10, 38)
    s.wall("motel_int", "y", 10, 4, 10)
    for i in range(14, 38, 4):
        s.wall("motel_int", "y", i, 4, 10)
    s.wall("motel_ext", "y", 38, 4, 10, windows=(6,))
    s.wall("motel_ext", "x", 10, 10, 38, doors=range(11, 38, 4), windows=range(13, 38, 4),
           special={21: "janela_quebrada"})
    s.put("canto_motel_ext", 38, 10)
    for i in range(10, 38):
        s.put("passarela_pilar_x" if (i - 10) % 5 == 0 or i == 37 else "passarela_x", i, 10)
    s.put("escada_x", 3, 10)
    for i in range(10, 38):
        s.put("telhado_motel_fim_x" if i == 37 else "telhado_motel_x", i, 4)
    s.put("cama_x", 11, 5)
    s.put("criado_mudo", 11, 8)
    s.put("cama_x", 15, 5)
    s.put("maquina_refrigerante_x", 26, 10)
    s.put("freezer_gelo_x", 29, 11)
    s.put("lixeira", 33, 11)
    s.put("caixa_papelao", 18, 12)

    # lanchonete: x 28..42, y 22..32
    s.wall("lanchonete_int", "x", 22, 28, 42, doors=(38,))
    s.wall("lanchonete_int", "y", 28, 22, 32, windows=(26, 27))
    s.wall("lanchonete_ext", "x", 32, 28, 42, doors=(33,), windows=(29, 30, 31, 35, 36, 37, 39, 40),
           special={28: "tabuas", 36: "janela_quebrada"})
    s.wall("lanchonete_ext", "y", 42, 22, 32, windows=(25, 26, 28, 29), special={28: "janela_quebrada"})
    s.put("canto_lanchonete_ext", 42, 32)
    for i in range(30, 40):
        s.put("balcao_x", i, 25)
    s.put("caixa_registradora", 31, 25)
    s.put("telefone", 37, 25)
    for i in (30, 32, 34, 36, 38):
        s.put("banquinho", i, 26)
    for i, j in ((30, 30), (33, 30), (36, 30), (40, 27)):
        s.put("mesa", i, j)
    for i in range(28, 42):
        for j in range(22, 32):
            s.put("telhado_lanchonete_b" if rnd(i, j, 5) < 0.15 else "telhado_lanchonete", i, j)
    s.put("ar_condicionado_teto", 37, 24)
    s.put("letreiro_lanchonete_x", 30, 31)
    s.put("cacamba_x", 43, 23)
    s.put("lixeira", 43, 27)
    s.put("lixeira", 44, 28)
    s.put("lixeira_tombada_x", 43, 30)
    s.put("saco_lixo", 47, 23)
    s.put("saco_lixo", 47, 24)
    s.put("mesa_piquenique_x", 22, 28)
    s.put("mesa_piquenique_y", 43, 33)

    # carros
    s.put("carro_c_y", 15, 15)
    s.put("carro_a_y", 19, 15)
    s.put("carro_d_x", 45, 19)
    s.put("carro_b_x", 6, 39)

    # postes, fios, placas
    for i in range(2, W - 8, 8):
        s.put("poste_madeira", i, 35)
        s.put("fios_x", i, 35)
    s.put("poste", 9, 23)
    s.put("placa_motel", 2, 31)
    s.put("placa_velocidade_x", 52, 35)
    s.put("placa_curva_x", 54, 50)

    # natureza
    for k, (i, j) in enumerate(((1, 1), (5, 0), (44, 1), (48, 3), (53, 1), (56, 6), (55, 12), (0, 6))):
        s.put(("pinheiro_a", "pinheiro_b", "pinheiro_c")[k % 3], i, j)
    for i, j in ((47, 8), (50, 10), (0, 18)):
        s.put("arvore_a" if i % 2 else "arvore_b", i, j)
    for k in range(40):
        i, j = int(rnd(k, 1, 7) * W), int(rnd(k, 2, 7) * H)
        nome = s.floor.get((i, j), "")
        if nome.startswith("chao_grama"):
            s.put(("tufo_grama_a", "tufo_grama_b", "arbusto_a", "arbusto_b")[k % 4], i, j)
    for i, j in ((12, 27), (30, 18), (21, 41), (9, 46), (50, 30)):
        s.put("tufo_grama_c", i, j)
    s.put("pneu", 45, 31)
    s.put("cone", 25, 33)
    s.actor(25.5, 36.5)
    return s


def scene_deslizamento(manifest, imgs, repo):
    s = Scene(manifest, imgs, repo)
    W, H = 52, 40
    s.ground(["chao_grama", "chao_grama_b", "chao_grama_c"], 0, 0, W, H, 11, (0.5, 0.35, 0.15))
    s.ground(["chao_terra", "chao_terra_b", "chao_lama"], 8, 0, 34, 13, 12)
    asf = ["chao_asfalto_a", "chao_asfalto_b", "chao_asfalto_c", "chao_asfalto_d", "chao_asfalto_f"]
    s.ground(asf, 0, 15, W, 27, 13, (0.76, 0.06, 0.04, 0.0, 0.14))
    s.ground("chao_cascalho", 0, 13, W, 15, 14)
    s.ground("chao_cascalho_b", 0, 27, W, 29, 15)
    s.ground("chao_asfalto_borda_x", 0, 15, W, 16)
    s.ground("chao_asfalto_borda_x", 0, 26, W, 27)
    s.ground("chao_asfalto_faixa_x", 0, 21, W, 22)
    s.ground(["chao_lama", "chao_terra"], 13, 13, 31, 19, 16)
    s.ground("chao_lama_trilha", 8, 20, 32, 21)
    for nome, i, j in (("decal_lama_a", 12, 18), ("decal_lama_a", 26, 19), ("decal_lama_b", 31, 23),
                       ("decal_lama_b", 8, 22), ("decal_rachadura_a", 36, 16), ("decal_rachadura_a", 2, 22),
                       ("decal_poca_a", 6, 23), ("decal_poca_b", 34, 17), ("decal_galhos", 9, 19),
                       ("decal_galhos", 30, 16), ("decal_lixo_a", 27, 23), ("decal_terra", 40, 21),
                       ("decal_rachadura_b", 44, 23), ("decal_remendo", 46, 17)):
        s.put(nome, i, j)
    # deslizamento
    s.put("deslizamento_grande", 9, 1)
    s.put("deslizamento_grande", 18, 3)
    s.put("deslizamento_grande", 13, 8)
    s.put("deslizamento_grande", 21, 10)
    for nome, i, j in (("deslizamento_a", 12, 13), ("deslizamento_b", 27, 13), ("deslizamento_a", 28, 9),
                       ("deslizamento_b", 17, 17), ("deslizamento_a", 6, 6), ("deslizamento_b", 30, 6)):
        s.put(nome, i, j)
    for nome, i, j in (("pedra_b", 29, 17), ("pedra_c", 11, 17), ("pedra_a", 33, 20), ("pedra_a", 15, 21),
                       ("pedra_b", 4, 10), ("tronco_x", 6, 20), ("tronco_y", 32, 10), ("toco", 8, 11),
                       ("pinheiro_c", 24, 6), ("pedra_a", 25, 18)):
        s.put(nome, i, j)
    # guard-rail
    for i in range(0, 8, 2):
        s.put("guard_rail_x", i, 13)
    s.put("guard_rail_torto_x", 8, 13)
    for i in range(36, W, 2):
        s.put("guard_rail_x", i, 13)
    s.put("guard_rail_torto_x", 32, 13)
    # carros, sinalização
    s.put("carro_f_x", 9, 21)
    s.put("carro_b_x", 25, 20)
    s.put("cavalete_y", 34, 15)
    s.put("cone", 33, 20)
    s.put("cone", 36, 19)
    s.put("cone", 7, 19)
    s.put("placa_obras_x", 20, 21)
    s.put("placa_curva_y", 40, 13)
    s.put("lixeira_tombada_y", 30, 24)
    # árvores
    for k, (i, j) in enumerate(((2, 1), (5, 3), (36, 2), (41, 5), (46, 2), (49, 8), (2, 31), (8, 34),
                                (15, 30), (21, 33), (28, 31), (35, 34), (42, 30), (48, 33), (44, 37), (12, 38))):
        s.put(("pinheiro_a", "pinheiro_b", "pinheiro_c", "pinheiro_a")[k % 4], i, j)
    s.put("arvore_b", 38, 9)
    s.put("arvore_a", 25, 36)
    for k in range(50):
        i, j = int(rnd(k, 1, 9) * W), int(rnd(k, 2, 9) * H)
        nome = s.floor.get((i, j), "")
        if nome.startswith("chao_grama"):
            s.put(("tufo_grama_a", "tufo_grama_b", "arbusto_a", "arbusto_b", "tufo_grama_a")[k % 5], i, j)
    s.actor(38.5, 22.5)
    return s


def scene_interacao(manifest, imgs, repo):
    """Objetos de interação (T-060): lanchonete, recepção do motel e placa da trilha, com o protagonista."""
    s = Scene(manifest, imgs, repo)
    s.ground(["chao_grama", "chao_grama_b", "chao_terra"], 0, 0, 24, 16, 21, (0.5, 0.3, 0.2))
    s.ground("chao_lanchonete", 0, 0, 11, 9)
    s.ground("chao_motel_carpete", 12, 0, 22, 9)
    s.wall("lanchonete_int", "x", 0, 0, 11)
    s.wall("lanchonete_int", "y", 0, 0, 9)
    s.wall("motel_int", "x", 0, 12, 22)
    s.put("telefone_parede_x", 9, 0)
    s.put("telefone_parede_y", 0, 6)
    for i in range(2, 9):
        s.put("balcao_x", i, 3)
    s.put("radio", 2, 3)
    s.put("caixa_registradora", 3, 3)
    s.put("prato", 5, 3)
    s.put("bilhete_balcao", 7, 3)
    for i in (3, 5, 7):
        s.put("banquinho", i, 4)
    for i in range(14, 19):
        s.put("balcao_recepcao_x", i, 3)
    s.put("livro_hospedes", 16, 3)
    s.put("placa_trilha_ashford_x", 4, 12)
    s.put("bilhete", 15, 12)
    s.put("bilhete", 6, 7)
    s.actor(6.5, 5.5)
    return s


def sheet(manifest, imgs):
    """Folha com todas as peças e o nome embaixo (x2)."""
    pad, label, maxw = 6, 12, 900
    rows, row, w = [], [], 0
    for p in manifest["pecas"]:
        im = imgs[p["nome"]]
        cw = max(im.width, 3 * len(p["nome"]) + 4)
        if row and w + cw + pad > maxw:
            rows.append(row)
            row, w = [], 0
        row.append((p["nome"], im, cw))
        w += cw + pad
    rows.append(row)
    Ht = sum(max(im.height for _, im, _ in r) + label + pad for r in rows) + pad
    out = Image.new("RGBA", (maxw + 2 * pad, Ht), (40, 38, 34, 255))
    y = pad
    pos = []
    for r in rows:
        x = pad
        hmax = max(im.height for _, im, _ in r)
        for nome, im, cw in r:
            out.alpha_composite(im, (x, y + hmax - im.height))
            pos.append((nome, x, y + hmax + 1))
            x += cw + pad
        y += hmax + label + pad
    big = out.resize((out.width * 2, out.height * 2), Image.NEAREST)
    d = ImageDraw.Draw(big)
    for nome, x, yy in pos:
        d.text((x * 2, yy * 2), nome, fill=(220, 216, 196, 255))
    return big


def save_preview(img, origin, pasta, nome, crops=()):
    """crops: (célula x, célula y, largura, altura) em px de tela, centrados na célula."""
    img.save(os.path.join(pasta, nome + "_x1.png"))
    img.resize((img.width * 2, img.height * 2), Image.NEAREST).save(os.path.join(pasta, nome + "_x2.png"))
    for k, (ci, cj, w, h) in enumerate(crops):
        cx, cy = (ci - cj) * CELL - origin[0], (ci + cj) * CELL // 2 - origin[1]
        c = img.crop((int(cx - w / 2), int(cy - h / 2), int(cx + w / 2), int(cy + h / 2)))
        c.resize((c.width * 3, c.height * 3), Image.NEAREST).save(os.path.join(pasta, f"{nome}_recorte{k + 1}_x3.png"))


def main():
    repo = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--saida", default=os.path.join(repo, "assets", "tiles", "iso"))
    ap.add_argument("--paleta", default=os.path.join(repo, "art-source", "iso", "tiles"))
    ap.add_argument("--previa", default=None)
    a = ap.parse_args()
    manifest, imgs = build(a.saida)
    write_gpl(a.paleta)
    print(f"{len(manifest['pecas'])} peças em {a.saida}")
    if a.previa:
        os.makedirs(a.previa, exist_ok=True)
        sc = scene_parada(manifest, imgs, repo)
        img, org = sc.render()
        save_preview(img, org, a.previa, "parada_fachada", [(36, 30, 560, 340), (20, 10, 560, 340),
                                                            (8, 13, 560, 340)])
        roofs = lambda n: n.startswith("telhado") or n.startswith("ar_condicionado") or n.startswith("letreiro_lanch") \
            or "_ext_" in n or n.startswith("canto_") or n.startswith("passarela") or n.startswith("escada")
        img2, _ = sc.render(roofs)
        img2.save(os.path.join(a.previa, "parada_corte_x1.png"))
        sd = scene_deslizamento(manifest, imgs, repo)
        img3, org3 = sd.render()
        save_preview(img3, org3, a.previa, "deslizamento", [(20, 16, 600, 360)])
        si = scene_interacao(manifest, imgs, repo)
        img4, org4 = si.render()
        save_preview(img4, org4, a.previa, "interacao", [(5, 3, 300, 170), (15, 4, 200, 120)])
        sheet(manifest, imgs).save(os.path.join(a.previa, "folha_pecas_x2.png"))
        print(f"prévias em {a.previa}")


if __name__ == "__main__":
    main()
