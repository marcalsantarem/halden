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
    ("sangue", "5a201b"),  # T-070: só no cervo morto, discreto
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
    "sangue": [_P["sangue"]],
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
    # T-070
    "J": ["001", "001", "001", "101", "010"], "P": ["110", "101", "110", "100", "100"],
    "Q": ["010", "101", "101", "110", "011"], "W": ["101", "101", "111", "111", "101"],
    "X": ["101", "101", "010", "101", "101"], "Y": ["101", "101", "010", "010", "010"],
    "Z": ["111", "001", "010", "100", "111"], "-": ["000", "000", "111", "000", "000"],
    "—": ["000", "000", "111", "000", "000"], ".": ["000", "000", "000", "000", "010"],
    "/": ["001", "001", "010", "100", "100"],
    ",": ["000", "000", "000", "010", "100"],  # T-084 (preços)
}

# Acentos (T-070): letra base + marca em 2 linhas acima (v -2, -1) ou cedilha abaixo (v 5, 6)
ACENTOS = {"Á": ("A", "agudo"), "À": ("A", "grave"), "Â": ("A", "circ"), "Ã": ("A", "til"),
           "É": ("E", "agudo"), "Ê": ("E", "circ"), "Í": ("I", "agudo"), "Ó": ("O", "agudo"),
           "Ô": ("O", "circ"), "Õ": ("O", "til"), "Ú": ("U", "agudo"), "Ç": ("C", "cedilha")}
MARCAS = {"agudo": {-2: "001", -1: "010"}, "grave": {-2: "100", -1: "010"},
          "circ": {-2: "010", -1: "101"}, "til": {-2: "011", -1: "110"}, "cedilha": {5: "010", 6: "110"}}


def text_width(s, scale=1):
    return (len(s) * 4 - 1) * scale


def text_on_pt(s, u, v, scale=1):
    """Como text_on, com acentos e cedilha desenhados (linhas v -2..6)."""
    if u < 0:
        return False
    u, v = int(u // scale), int(math.floor(v / scale))
    ci, cu = divmod(u, 4)
    if ci >= len(s) or cu == 3 or v < -2 or v > 6:
        return False
    base, marca = ACENTOS.get(s[ci], (s[ci], None))
    if 0 <= v < 5:
        return FONT.get(base, FONT[" "])[v][cu] == "1"
    return bool(marca) and v in MARCAS[marca] and MARCAS[marca][v][cu] == "1"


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
    # T-070: casa de manutenção (funções na seção do kit da floresta)
    "manutencao_ext": (lambda t: wall_manut_ext(t), ANDAR, ("lisa", "porta", "porta_cadeado", "janela", "janela_quebrada")),
    "manutencao_int": (lambda t: wall_manut_int(t), ANDAR, ("lisa", "porta", "janela", "ferramentas")),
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
              "cinza": ("conc", 2), "marrom": ("marrom", 2), "branco": ("branco", 1)}


def car_boxes(kind, color, seed, mud=0.25, abertas=(), bagagem=0, tanque=False, pintura=None):
    """abertas: portas abertas ('dianteira', 'traseira'; T-084); bagagem: malas no teto (ou na
    caçamba da picape); tanque: tampa do combustível aberta; pintura(k, L, A, z) -> cor ou None:
    pintura especial por cima da cor do carro (T-094, viatura)."""
    ramp, base = CAR_COLORS[color]
    LEN = 112
    wheels = (22, 90)
    DOORS = ({"dianteira": (56, 80)} if kind == "picape" else {"dianteira": (66, 92), "traseira": (40, 66)})
    vaos = [DOORS[d] for d in abertas]

    def no_vao(L):
        return any(d0 + 1 <= L < d1 - 1 for d0, d1 in vaos)

    def paint(k, L, A, z, lvl=0):
        i, zi = int(L), int(z)
        r = rnd(i, int(A), zi, seed)
        if k != "top" and z < 9 + mud * 18 and rnd(i, zi, seed + 1) < mud * 1.6 * (1 - (z - 7) / (9 + mud * 18)):
            return ("terra", 1 + (r > 0.5))  # lama
        if r < 0.006:
            return ("terra", 2)  # ferrugem
        if pintura:
            c = pintura(k, L, A, z)
            if c:
                return c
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
            if vaos and z >= 8 and no_vao(L):  # T-084: porta aberta, vê-se o banco
                return ("escuro", 1) if z < 11 else (("marrom", 1) if z < 19 else ("marrom", 0))
            if tanque and 9 <= L < 14 and 16 <= z < 21:
                return ("escuro", 0)  # bocal do tanque aberto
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
        if vaos and no_vao(L):  # T-084: sem o vidro da porta: interior escuro e encosto
            return ("marrom", 0) if z < z0 + 7 and int(L) % 12 < 9 else ("escuro", 1)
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
    if vaos or bagagem or tanque:
        b += car_extras(kind, paint, glass, vaos, bagagem, tanque, seed)
    return b


def car_extras(kind, paint, glass, vaos, bagagem, tanque, seed):
    """T-084: folhas das portas abertas (giradas 90° para +A, face externa em +L), malas
    amarradas no teto (ou na caçamba) e tampa do tanque aberta."""
    b = []
    ztop = {"sedan": 37, "perua": 38, "picape": 39}[kind]
    for d0, d1 in vaos:
        Lh, n = d1, d1 - d0  # dobradiça na frente da porta

        def folha(k, L, A, z, n=n):
            if k == "end":
                if 19 <= z < 20 and 44 + n - 6 <= A < 44 + n - 4:
                    return ("conc", 3)  # maçaneta
                if 17 <= z < 18:
                    return ("conc", 2)
                if A >= 44 + n - 1:
                    return paint("side", L, A, z, -1) if z >= 8 else None
            return paint(k, L, A, z)
        b.append(Box(Lh - 2, 44, 8, Lh, 44 + n, 22, folha))
        b.append(Box(Lh - 2, 44, 22, Lh, 46, ztop - 3, lambda k, L, A, z: paint(k, L, A, z)))
        b.append(Box(Lh - 2, 46, ztop - 5, Lh, 44 + n - 4, ztop - 3, lambda k, L, A, z: paint(k, L, A, z)))
        b.append(Box(Lh - 1.6, 46, 22, Lh - 0.4, 44 + n - 4, ztop - 5,
                     lambda k, L, A, z: ("vidro", 2) if (A + z) % 9 < 1.5 else ("vidro", 1)))
    if tanque:
        b.append(Box(14, 44, 16, 15, 49, 21, lambda k, L, A, z: paint(k, L, A, z)))
    cores = [("marrom", 2), ("azul", 1), ("verde", 3), ("creme", 2)]
    if kind == "sedan":
        slots, zb = [(40, 9, 57, 27, 7), (56, 15, 74, 35, 6), (44, 28, 58, 40, 5)], ztop
    elif kind == "perua":
        slots, zb = [(18, 11, 36, 31, 8), (36, 9, 54, 27, 7), (52, 15, 70, 37, 6), (24, 30, 40, 39, 5)], ztop + 2
    else:
        slots, zb = [(8, 9, 26, 27, 8), (26, 14, 44, 36, 7), (10, 28, 24, 40, 6)], 23
    for q, (l0, a0, l1, a1, h) in enumerate(slots[:bagagem]):
        c = cores[(q + seed) % len(cores)]

        def mala(k, L, A, z, c=c, l0=l0, l1=l1, zb=zb, h=h):
            if abs(L - (l0 + l1) / 2) < 0.8 or (k != "top" and abs(z - zb - h / 2) < 0.6):
                return ("conc", 3) if c[0] != "creme" else ("marrom", 1)  # zíper / costura
            r = rnd(int(L), int(A), int(z), seed + 7)
            return (c[0], c[1] + (1 if k == "top" else 0) - (r < 0.08))
        b.append(Box(l0, a0, zb, l1, a1, zb + h, mala))
        b.append(Box(l0 + 4, a0 + 2, zb + h, l1 - 4, a0 + 3, zb + h + 1.5, ("escuro", 1)))  # alça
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

def pinheiro(seed, H, wmax, cells=1, ramp="verde", sparse=0.0, base=1.6, trunk_h=0.3):
    cv = Canvas(cells, cells, H + 4, margin=max(0, wmax - 8 * cells))
    cxw = cells * 8
    bx, by = cv.screen(cxw, cxw)
    X, Y = cv.grid()
    N = noise_grid(cv.W, cv.H, seed)
    trunk = (np.abs(X - bx) < 2.5 - (1.0 if trunk_h > 0.5 else 0.0) * np.clip((by - Y) / H, 0, 1) * 1.5) \
        & (Y > by - H * trunk_h) & (Y < by + 1)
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
        lvl = np.round(base + shade * 1.3).astype(int)
        if sparse:
            m = m & (noise_grid(cv.W, cv.H, seed + 50 + t, 2) > sparse)
        cv.put(m, lvl, ramp, Y * 0 + t)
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


def arbusto(seed, R, n=7, base=2.4, ramp="verde"):
    cv = Canvas(1, 1, int(R * 2.2) + 2, margin=max(0, int(R) - 6))
    bx, by = cv.screen(8, 8)
    sph = []
    for s in range(n):
        a, rr = rnd(seed, s, 1) * 6.28, math.sqrt(rnd(seed, s, 2)) * R * 0.6
        sph.append((bx + math.cos(a) * rr * 1.3, by - R * 0.8 + math.sin(a) * rr * 0.6, R * (0.4 + rnd(seed, s, 3) * 0.25)))
    blob_layer(cv, sph, ramp, seed, base, 2.0, 0.9)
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
# Kit da floresta (T-070; roteiro 7.3; decisão 41): mata densa, trilha, lama com marcas de
# máquina pesada, madeireira abandonada, cervo morto, cerca com placa da Halden, casa de
# manutenção, pé de cabra, portões de tela, estrada de serviço de cascalho com os portões da
# Halden abertos e a trilha soterrada pelo deslizamento.
# --------------------------------------------------------------------------------------

TEXTO_PLACA_HALDEN = "PROPRIEDADE HALDEN|ÁREA DE CAPTAÇÃO"  # linhas separadas por "|" (a T-069 pode mudar)
Z_BANCADA = 26  # tampo da bancada da casa de manutenção


# --- chão ---

def forest_floor(seed, needles=0.22, moss=0.0, leaves=0.0):
    """Chão da mata: terra escura com agulhas de pinheiro, musgo ou folhas."""
    def m(k, L, A, z):
        sx, sy = tile_screen(L, A)
        i, j = int(sx), int(sy * 2)
        r = rnd(i, j, seed)
        r2 = rnd(i // 2, j // 2, seed + 1)
        n = vnoise(L / 4, A / 4, seed, period=4)
        if moss and n < moss:
            return ("verde", 1 + (r > 0.45) + (r > 0.85))
        if leaves and r2 < leaves:
            return ("ambar", 0) if r < 0.3 else (("terra", 3) if r < 0.65 else ("marrom", 3))
        if r < needles:
            return ("creme", 0) if rnd(i - 1, j - 1, seed) < needles else ("terra", 2)  # agulha
        if r > 0.97:
            return ("verde", 2)
        return ("terra", 0) if r < 0.15 or (n < 0.2 and r < 0.5) else ("terra", 1)
    return m


def trail(seed, roots=0, wet=0.0):
    """Trilha de terra batida; roots: raízes atravessando ao longo de L; wet: lama."""
    rts = [(3 + rnd(seed, t, 1) * 10, 1.2 + rnd(seed, t, 2) * 2, 0.25 + rnd(seed, t, 3) * 0.25,
            rnd(seed, t, 4) * 6.28, 1.2 - 0.3 * t) for t in range(roots)]

    def m(k, L, A, z):
        sx, sy = tile_screen(L, A)
        i, j = int(sx), int(sy * 2)
        r = rnd(i, j, seed)
        for a0, amp, fr, ph, w in rts:
            d = A - (a0 + amp * math.sin(L * fr + ph))
            if -w <= d < w:
                return ("marrom", 3) if d < -w * 0.3 else ("marrom", 2)
            if w <= d < w + 0.8:
                return ("terra", 0)  # sombra da raiz
        n = vnoise(L / 4, A / 4, seed, period=4)
        if wet and n < wet:
            return ("vidro", 1) if r < 0.2 else ("terra", 1)
        if r < 0.05:
            return ("conc", 2) if r < 0.025 else ("conc", 1)
        if r > 0.9:
            return ("terra", 3)
        return ("terra", 2) if n > 0.3 or r > 0.2 else ("terra", 1)
    return m


def edge(inner, outer, seed, side="n", depth=5.0):
    """Borda irregular: outer do lado n (A pequeno, fundo) ou s (A grande, frente); emenda ao longo de L."""
    def m(k, L, A, z):
        e = depth + (vnoise(L / 4, 0.0, seed, period=4) - 0.5) * 5 + (rnd(int(L), seed) - 0.5) * 1.2
        a = A if side == "n" else 16 - A
        if a < e:
            return outer(k, L, A, z)
        if a < e + 0.9:
            return ("terra", 1)
        return inner(k, L, A, z)
    return m


def mud_track(seed):
    """Lama com a marca de um pneu de máquina pesada ao longo de L (A 3..13), garras em V."""
    base = dirt(seed, wet=0.5)

    def m(k, L, A, z):
        a = A - 8
        sx, sy = tile_screen(L, A)
        r = rnd(int(sx), int(sy * 2), seed)
        if abs(a) < 5:
            if r < 0.06:
                return ("vidro", 1)
            return ("terra", 2) if (L + abs(a) * 0.9) % 4 < 1.5 else ("terra", 0)
        if abs(a) < 6.5:
            return ("terra", 3) if a < 0 else ("terra", 2)  # lama empurrada para as bordas
        return base(k, L, A, z)
    return m


def gravel_rut(seed):
    """Cascalho com sulco de roda (terra batida) ao longo de L."""
    base = gravel(seed)

    def m(k, L, A, z):
        if 5.5 + (vnoise(L / 4, 0.0, seed, period=4) - 0.5) <= A < 10.5:
            sx, sy = tile_screen(L, A)
            r = rnd(int(sx), int(sy * 2), seed + 2)
            if r < 0.12:
                return ("conc", 1)
            return ("terra", 1) if r > 0.45 else ("terra", 2)
        return base(k, L, A, z)
    return m


def floor_madeira(seed, dirty=False):
    """Tábuas ao longo de L (4 px), juntas escuras, veios; dirty: barro de botas."""
    def m(k, L, A, z):
        row = int(A // 4)
        u = (L + rnd(row, seed) * 16) % 16
        r = rnd(int(L), int(A * 2), seed)
        if A % 4 < 0.7:
            return ("marrom", 0)
        if u < 0.7:
            return ("marrom", 1)
        if dirty and vnoise(L / 4, A / 4, seed, period=4) < 0.35 and r < 0.6:
            return ("terra", 1) if r < 0.4 else ("terra", 2)
        g = vnoise(L / 6, A / 1.5, seed + row)
        return ("marrom", 3) if g > 0.62 else (("marrom", 1) if r < 0.07 else ("marrom", 2))
    return m


def buried_floor(seed):
    """Terra revirada e molhada do deslizamento (T-080: mais escura que a trilha), com lama brilhando,
    pedras claras e gravetos."""
    def m(k, L, A, z):
        sx, sy = tile_screen(L, A)
        i, j = int(sx), int(sy * 2)
        r = rnd(i, j, seed)
        r2 = rnd(i // 2, j // 2, seed + 1)
        n = vnoise(L / 4, A / 4, seed, period=4)
        if r2 < 0.045:
            return ("conc", 3 + (r > 0.6))  # pedra clara
        if r2 > 0.96:
            return ("marrom", 2 + (r > 0.5))  # graveto
        if n < 0.32:
            return ("vidro", 1) if r < 0.05 else (("vidro", 0) if r < 0.6 else ("marrom", 0))  # lama encharcada
        if r < 0.3:
            return ("marrom", 0)
        return ("terra", (r > 0.55) + (r > 0.94))
    return m


# --- decalques ---

def decal_mata(seed, lx, ly, kind):
    """agulhas, folhas, raizes (grade carimbada), revirada, serragem, pneu (por pixel)."""
    g = {}
    R = 2

    def put(x, y, col, over=True):
        if 0 <= x < lx and 0 <= y < ly:
            key = (int(x * R), int(y * R))
            if over or key not in g:
                g[key] = col

    def line(x0, y0, x1, y1, col):
        n = int(math.hypot(x1 - x0, y1 - y0) * R * 2) + 1
        for t in range(n + 1):
            put(x0 + (x1 - x0) * t / n, y0 + (y1 - y0) * t / n, col)

    if kind in ("agulhas", "folhas"):
        for t in range(int(lx * ly / (5 if kind == "agulhas" else 9))):
            x, y = rnd(seed, t, 1) * lx, rnd(seed, t, 2) * ly
            a, b = rnd(seed, t, 3), rnd(seed, t, 4)
            if ((x / lx - 0.5) ** 2 + (y / ly - 0.5) ** 2) * 4 > 0.55 + b * 0.5:
                continue  # borda rala
            if kind == "agulhas":
                if b < 0.04:  # pinha
                    for dx in (0, 0.5, 1):
                        for dy in (0, 0.5, 1, 1.5):
                            put(x + dx, y + dy, ("marrom", 2) if dy < 1 else ("marrom", 1))
                    continue
                ang, ln = a * 6.28, 1.5 + b * 2
                col = ("creme", 0) if b < 0.45 else (("terra", 3) if b < 0.75 else ("ambar", 0))
                line(x, y, x + math.cos(ang) * ln, y + math.sin(ang) * ln, col)
            else:
                if b < 0.15:  # graveto
                    ang, ln = a * 3.14, 3 + b * 20
                    line(x, y, x + math.cos(ang) * ln, y + math.sin(ang) * ln, ("marrom", 1))
                    continue
                col = ("ambar", 0) if a < 0.35 else (("terra", 2) if a < 0.6 else (("marrom", 3) if a < 0.85 else ("creme", 1)))
                for dx in (0, 0.5, 1, 1.5):
                    for dy in (0, 0.5, 1):
                        put(x + dx - dy, y + dy, col)
    elif kind == "raizes":  # raízes saindo de uma árvore fora do decalque (lado L = 0)
        for t in range(5):
            x, y = 0.0, ly * 0.3 + rnd(seed, t, 1) * ly * 0.4
            ang = (rnd(seed, t, 2) - 0.5) * 1.2
            w = 1.6 - t * 0.15
            steps = int(lx * (0.6 + rnd(seed, t, 5) * 0.35) / 1.5)
            for s in range(steps):
                ang += (rnd(seed, t, s, 3) - 0.5) * 0.5
                ww = w * (1 - s / steps) + 0.5
                d = -ww
                while d <= ww:
                    put(x, y + d, ("marrom", 3) if d < -ww * 0.3 else ("marrom", 2))
                    d += 0.5
                put(x, y + ww + 0.5, ("terra", 0), over=False)
                x, y = x + math.cos(ang) * 1.5, y + math.sin(ang) * 1.5
    if g:
        return lambda k, L, A, z: g.get((int(L * R), int(A * R)))

    cx, cy = lx / 2, ly / 2

    def blob(L, A, s=0.8):
        return ((L - cx) / (lx / 2 - 1)) ** 2 + ((A - cy) / (ly / 2 - 1)) ** 2 + (vnoise(L / 4, A / 4, seed) - 0.5) * s

    def m(k, L, A, z):
        r = rnd(int(L * 2), int(A * 2), seed)
        if kind == "revirada":
            d = blob(L, A)
            if d >= 1:
                return None
            ang = math.atan2(A - cy, (L - cx) * 0.8)
            if abs(math.sin(ang * 7 + seed)) < 0.12 and d > 0.25:
                return ("terra", 0)  # sulcos
            if d > 0.85 and r < 0.3:
                return ("verde", 2)  # capim arrancado
            n = vnoise(L / 1.6, A / 1.6, seed + 1)
            if n > 0.62:
                return ("terra", 3) if n > 0.72 else ("terra", 2)  # torrões
            if n < 0.3:
                return ("terra", 0) if r > 0.3 else ("escuro", 1)
            return ("terra", 1)
        if kind == "serragem":
            d = blob(L, A, 0.9)
            if d >= 1:
                return ("creme", 1) if d < 1.2 and r < 0.2 else None
            if r < 0.08:
                return ("marrom", 3)  # lasca
            return ("creme", 2 + (r > 0.7)) if d < 0.6 else ("creme", 1 + (r > 0.5))
        if kind == "pneu":  # par de rodas ao longo de L, somem nas pontas
            fade = min(1.0, L / 14, (lx - L) / 14)
            for c in (ly * 0.25, ly * 0.75):
                a = A - c - (vnoise(L / 6, c, seed) - 0.5) * 2
                if abs(a) < 6:
                    if r > fade:
                        return None
                    if r < 0.05:
                        return ("vidro", 1)
                    return ("terra", 2) if (L + abs(a) * 0.9) % 4 < 1.5 else ("terra", 0)
                if abs(a) < 7.5 and r < fade * 0.8:
                    return ("terra", 3) if a < 0 else ("terra", 2)
            return None
        return None
    return m


# --- vegetação (2D) ---

def arbusto_seco(seed):
    """Arbusto meio seco: folhagem escura com manchas âmbar e creme."""
    img, anc = arbusto(seed, 13, 8, base=1.8)
    h, w = img.shape[:2]
    N = noise_grid(w, h, seed + 7, 2)
    for c, to in ((RAMPS["verde"][3], RAMPS["ambar"][0]), (RAMPS["verde"][4], RAMPS["creme"][1]),
                  (RAMPS["verde"][2], RAMPS["terra"][2])):
        mm = (N < 0.5) & np.all(img[:, :, :3] == rgb(c), axis=2) & (img[:, :, 3] > 0)
        img[mm] = rgb(to) + (255,)
    return img, anc


def _px(cv, x, y, col):
    x, y = int(round(x)), int(round(y))
    if 0 <= x < cv.W and 0 <= y < cv.H:
        cv.img[y, x] = rgb(col) + (255,)


def draw_fronds(cv, bx, by, seed, n, R, dry=False):
    """Folhas de samambaia em leque (arqueadas, com folíolos); luz do alto à esquerda."""
    fr = []
    for f in range(n):
        ang = math.pi * (0.1 + 0.8 * (f + rnd(seed, f, 1) * 0.7) / n)
        fr.append((abs(ang - math.pi / 2), ang, f))
    fr.sort(reverse=True)  # as do lado primeiro, as do meio por cima
    for _, ang, f in fr:
        ln = R * (0.65 + rnd(seed, f, 2) * 0.35)
        dx, dy = math.cos(ang), -math.sin(ang) * 0.8
        droop = 0.55 + rnd(seed, f, 3) * 0.3
        yellow = dry and rnd(seed, f, 4) < 0.5
        for t in range(int(ln)):
            tt = t / ln
            x = bx + dx * t
            y = by + dy * t + tt * tt * ln * droop
            tx, ty = dx, dy + 2 * tt * droop
            nn = math.hypot(tx, ty)
            qx, qy = -ty / nn, tx / nn
            leaf = (1 - tt) * 3.2 + 0.6
            if t % 2 == 0 and t > 1:
                for s in (-1, 1):
                    up = qy * s < 0
                    for q in range(1, int(leaf) + 1):
                        if yellow and tt > 0.35:
                            col = RAMPS["ambar"][0] if up else RAMPS["creme"][0]
                        elif q < leaf - 0.5:
                            col = RAMPS["verde"][4 if up else 3]
                        else:
                            col = RAMPS["verde"][5 if up else 2]
                        _px(cv, x + qx * q * s + tx / nn * q * 0.5, y + qy * q * s + ty / nn * q * 0.5, col)
            _px(cv, x, y, RAMPS["creme"][0] if yellow else RAMPS["verde"][2])


def draw_blades(cv, bx, by, seed, n, h, spread, dry=0.0):
    for s in range(n):
        x0 = bx + (rnd(seed, s, 1) - 0.5) * spread
        y0 = by + (rnd(seed, s, 2) - 0.5) * spread * 0.35
        ln = h * (0.5 + rnd(seed, s, 3) * 0.5)
        lean = (rnd(seed, s, 4) - 0.5) * 1.2
        col = RAMPS["verde"][2 + int(rnd(seed, s, 5) * 4)]
        if rnd(seed, s, 6) < dry:
            col = RAMPS["creme"][1]
        for t in range(int(ln)):
            _px(cv, x0 + lean * t, y0 - t, col if t > 1 else RAMPS["verde"][1])


def samambaia(seed, n, R, dry=False):
    cv = Canvas(1, 1, int(R * 0.9) + 4, margin=max(0, int(R) - 14))
    bx, by = cv.screen(8, 8)
    draw_fronds(cv, bx, by + 1, seed, n, R, dry)
    return cv.img, (cv.ax, cv.ay)


def sub_bosque(seed, dry=False):
    """Moita baixa de 2 x 2 células: folhagem, capim e samambaias."""
    cv = Canvas(2, 2, 26, margin=6)
    bx, by = cv.screen(16, 16)
    sph = []
    for s in range(9):
        sph.append((bx + (rnd(seed, s, 1) - 0.5) * 34, by - 5 + (rnd(seed, s, 2) - 0.5) * 10,
                    5 + rnd(seed, s, 3) * 4))
    sph.sort(key=lambda t: t[1])
    blob_layer(cv, sph, "verde", seed, 1.6 if dry else 1.9, 1.8, 0.9)
    if dry:
        X, Y = cv.grid()
        N = noise_grid(cv.W, cv.H, seed + 7, 2)
        img = cv.img
        for c, to in ((RAMPS["verde"][3], RAMPS["ambar"][0]), (RAMPS["verde"][4], RAMPS["creme"][1])):
            mm = (N < 0.4) & np.all(img[:, :, :3] == rgb(c), axis=2) & (img[:, :, 3] > 0)
            img[mm] = rgb(to) + (255,)
    cv.img = outline_img(cv.img)
    for k, (dx, dy) in enumerate(((-12, 2), (10, 4), (0, 7))):
        draw_fronds(cv, bx + dx, by + dy, seed + 10 + k, 6, 11, dry)
    draw_blades(cv, bx, by + 5, seed + 20, 14, 9, 40, 0.5 if dry else 0.1)
    return cv.img, (cv.ax, cv.ay)


# --- objetos de caixas ---

def bark_mat(seed, ac, zc, r, fresh=True):
    def m(k, L, A, z):
        if k == "end":
            d = math.hypot(A - ac, z - zc)
            if d > r - 1.2:
                return ("marrom", 1)  # casca
            return ("creme", 2) if int(d * 1.3) % 2 else (("creme", 1) if fresh else ("terra", 3))
        rr = rnd(int(L) // 3, int(A + z), seed)
        return ("marrom", 1 + (rr > 0.6) + (rr > 0.93)) if rr > 0.08 else ("marrom", 0)
    return m


def tora(l0, l1, ac, zc, r, seed, fresh=True):
    mat = bark_mat(seed, ac, zc, r, fresh)
    return [Box(l0, ac - w, zc - h, l1, ac + w, zc + h, mat) for h, w in ((r, r * 0.55), (r * 0.8, r * 0.85), (r * 0.5, r))]


def slide_mound(seed, cw, peak, rocks=(), logs=(), trees=(), roots=10):
    """Monte do deslizamento (T-080): terra escura molhada em colunas de 2 x 2 px, encostas bem
    sombreadas (luz do alto à esquerda: +y claro, +x escuro), pé encharcado, pedras claras, toras com
    corte claro, raízes e pinheiros tombados por cima. Lê como monte na neblina do dia.
    rocks: (L, A, raio) em px; logs: (L0, A0, L1, A1, raio) ao longo de L ou de A;
    trees: (L0, A0, L1, A1, raio) com a raiz (torrão) em (L0, A0) e a copa seca na outra ponta."""
    size = cw * CELL
    n = size // 2
    hs = {}
    for i in range(n):
        for j in range(n):
            cx, cy = (i + 0.5) * 2 - size / 2, (j + 0.5) * 2 - size / 2
            d = math.hypot(cx, cy) / (size / 2) + (vnoise(i / 5, j / 5, seed) - 0.5) * 0.35
            h = peak * max(0.0, 1 - d * d) ** 0.75
            h *= 0.82 + 0.36 * vnoise(i / 7, j / 7, seed + 2)  # corcovas
            h += (vnoise(i / 2, j / 2, seed + 4) - 0.5) * 3
            hs[(i, j)] = h if h >= 1 else 0.0
    surf = lambda L, A: hs.get((int(L // 2), int(A // 2)), 0.0)
    rk = {}
    for L0, A0, r in rocks:  # pedras: bolhas que sobem do terreno
        for i in range(int((L0 - r) // 2), int((L0 + r) // 2) + 1):
            for j in range(int((A0 - r) // 2), int((A0 + r) // 2) + 1):
                if (i, j) not in hs:
                    continue
                dd = math.hypot((i + 0.5) * 2 - L0, (j + 0.5) * 2 - A0)
                if dd < r:
                    hs[(i, j)] += math.sqrt(r * r - dd * dd) * 0.7
                    rk[(i, j)] = True
    g = lambda a, b: hs.get((a, b), 0.0)
    boxes = []
    for (i, j), h in hs.items():
        if h < 1:
            continue
        hi = int(h)
        # encosta: > 0 de frente para a luz (+y e -x), < 0 na sombra
        sl = math.tanh(((g(i, j - 1) - g(i, j + 1)) + (g(i + 1, j) - g(i - 1, j))) * 0.22)
        rock = rk.get((i, j), False)
        low = h < peak * 0.18

        def m(k, L, A, z, rock=rock, i=i, j=j, hi=hi, sl=sl, low=low):
            r = rnd(i, j, int(z), seed + 3)
            if rock:
                if k == "top":
                    return ("conc", 2 + (sl > -0.3) + (sl > 0.4)) if r > 0.08 else ("conc", 1)
                if z < 3:
                    return ("marrom", 0)
                return ("conc", 2 if r > 0.25 else 1) if k == "side" else ("conc", 1 + (r > 0.8))
            if k != "top":  # paredes das colunas: barro escuro com faixas mais claras (camadas)
                if z < 3:
                    return ("vidro", 0) if r < 0.3 else ("marrom", 0)
                band = vnoise(L / 6 + A / 6, z / 3, seed + 6)
                if k == "side":
                    return ("terra", 2) if band > 0.7 else (("terra", 1) if r > 0.2 else ("conc", 2))
                return ("terra", 1) if band > 0.75 else ("marrom", 1)
            if low:  # pé do monte encharcado
                if r < 0.25:
                    return ("vidro", 1 + (r < 0.05))
                return ("marrom", 0) if r < 0.6 else ("terra", 0)
            if r < 0.035:
                return ("conc", 3)  # pedrisco claro
            if r < 0.06:
                return ("verde", 1 + (r < 0.05))  # capim arrancado
            v = sl + (vnoise(i / 3, j / 3, seed + 5) - 0.5) * 0.5 + (r - 0.5) * 0.25
            if vnoise(i / 1.5, j / 6, seed + 8) < 0.16 and sl < 0.3:
                return ("vidro", 0)  # escorrido molhado
            if v < -0.45:
                return ("marrom", 0)
            if v < -0.1:
                return ("terra", 0)
            if v < 0.25:
                return ("terra", 1)
            if v < 0.6:
                return ("terra", 2)
            return ("terra", 3) if v < 0.85 or hi < peak * 0.5 else ("creme", 0)
        boxes.append(Box(2 * i, 2 * j, 0, 2 * i + 2, 2 * j + 2, hi, m))

    def rest(pts, r):  # altura do eixo de um tronco apoiado (parte enterrada)
        zs = sorted(surf(L, A) for L, A in pts)
        return zs[int(len(zs) * 0.6)] + r * 0.35

    def trunk(L0, A0, L1, A1, r, sd, cut=True):
        along_l = abs(L1 - L0) >= abs(A1 - A0)
        pts = [(L0 + (L1 - L0) * t / 12, A0 + (A1 - A0) * t / 12) for t in range(13)]
        zc = rest(pts, r)
        ac = (A0 + A1) / 2 if along_l else (L0 + L1) / 2
        lo, hi_ = (min(L0, L1), max(L0, L1)) if along_l else (min(A0, A1), max(A0, A1))

        def bark(k, L, A, z):
            u, w = (L, A) if along_l else (A, L)
            cap = (k == "end") if along_l else (k == "side")
            if cap and cut:
                d = math.hypot(w - ac, z - zc)
                if d > r - 1.2:
                    return ("marrom", 1)
                return ("creme", 3) if int(d * 1.3) % 2 else ("creme", 2)  # corte claro com anéis
            rr = rnd(int(u) // 3, int(w + z), sd)
            if k == "top" and rr > 0.85:
                return ("marrom", 3)
            return ("marrom", 1 + (rr > 0.55)) if rr > 0.08 else ("marrom", 0)
        out = []
        for hh, ww in ((r, r * 0.55), (r * 0.8, r * 0.85), (r * 0.5, r)):
            if along_l:
                out.append(Box(lo, ac - ww, zc - hh, hi_, ac + ww, zc + hh, bark))
            else:
                out.append(Box(ac - ww, lo, zc - hh, ac + ww, hi_, zc + hh, bark))
        return out, zc, along_l

    for t, (L0, A0, L1, A1, r) in enumerate(logs):
        boxes += trunk(L0, A0, L1, A1, r, seed + 20 + t)[0]
    for t, (L0, A0, L1, A1, r) in enumerate(trees):
        tb, zc, along_l = trunk(L0, A0, L1, A1, r, seed + 30 + t, cut=False)
        boxes += tb
        sd = seed + 40 + t
        R0 = r * 2.8  # torrão com raízes em pé na ponta (L0, A0)
        zr = zc + r * 0.6
        c0 = A0 if along_l else L0

        def raiz(k, L, A, z, c0=c0, zr=zr, sd=sd, along_l=along_l):
            w = A if along_l else L
            rr = rnd(int(L), int(A), int(z), sd)
            ang = math.atan2(z - zr, w - c0)
            if abs(math.sin(ang * 5 + 0.7)) < 0.2 and math.hypot(w - c0, z - zr) > R0 * 0.35:
                return ("marrom", 2 + (k == "top"))  # raízes
            if rr < 0.1:
                return ("conc", 3)  # pedra presa no torrão
            return ("terra", (rr > 0.35) + (rr > 0.85)) if k != "top" else ("terra", 1 + (rr > 0.6))
        step = 1 if L1 >= L0 and along_l or A1 >= A0 and not along_l else -1
        for a in range(-int(R0), int(R0), 2):
            hh = math.sqrt(max(0.0, R0 * R0 - (a + 1) ** 2))
            z0, z1 = max(0.0, zr - hh), zr + hh
            if along_l:
                lb = L0 - 3 if step > 0 else L0
                boxes.append(Box(lb, c0 + a, z0, lb + 3, c0 + a + 2, z1, raiz))
            else:
                ab = A0 - 3 if step > 0 else A0
                boxes.append(Box(c0 + a, ab, z0, c0 + a + 2, ab + 3, z1, raiz))
        # galhos quebrados ao longo do tronco e copa seca na ponta (L1, A1)
        length = abs(L1 - L0) if along_l else abs(A1 - A0)
        for q in range(3):
            u = (L0 if along_l else A0) + step * length * (0.3 + 0.2 * q)
            side = 1 if q % 2 else -1
            if along_l:
                boxes.append(Box(u, c0 + side * r - (6 if side < 0 else 0), zc - 1, u + 2,
                                 c0 + side * r + (6 if side > 0 else 0), zc + 1, ("marrom", 1)))
            else:
                boxes.append(Box(c0 + side * r - (6 if side < 0 else 0), u, zc - 1,
                                 c0 + side * r + (6 if side > 0 else 0), u + 2, zc + 1, ("marrom", 1)))
            boxes.append(Box(*((u, c0 - 1) if along_l else (c0 - 1, u)), zc + r - 1,
                             *((u + 2, c0 + 1) if along_l else (c0 + 1, u + 2)), zc + r + 5, ("marrom", 2)))
        for q in range(26):
            f = 0.75 + rnd(sd, q, 1) * 0.3
            u = (L0 if along_l else A0) + step * length * f
            w = c0 + (rnd(sd, q, 2) - 0.5) * r * 5
            zz = zc - r * 0.3 + rnd(sd, q, 3) * r * 2.2
            s = 2 + rnd(sd, q, 4) * 3
            seca = rnd(q, sd, 5) < 0.45
            LL, AA = (u, w) if along_l else (w, u)
            LL, AA = min(max(LL, 0), size - s), min(max(AA, 0), size - s)
            boxes.append(Box(LL, AA, zz, LL + s, AA + s, zz + s,
                             lambda k, L, A, z, seca=seca, sd=sd: ("marrom", 1 + (k == "top")) if seca else
                             ("verde", 1 + (k == "top") + (rnd(int(L), int(A), int(z), sd) > 0.6))))
    for q in range(roots):  # raízes soltas espetadas no barro
        L = 8 + rnd(seed, q, 11) * (size - 16)
        A = 8 + rnd(seed, q, 12) * (size - 16)
        z0 = surf(L, A)
        if z0 < 4:
            continue
        dl, da = (rnd(seed, q, 13) - 0.5) * 3, (rnd(seed, q, 14) - 0.5) * 3
        for s in range(5):
            boxes.append(Box(L + dl * s, A + da * s, z0 - 1 + s * 1.5, L + dl * s + 1.5, A + da * s + 1.5,
                             z0 + 1 + s * 1.5, ("marrom", 2 + (s == 4))))
    return boxes


def arvore_caida_boxes():
    """Pinheiro caído ao longo de L (7 x 2 células): raiz com terra em L 2..10, copa seca na ponta."""
    ac, zc, r = 16, 8, 7
    b = []
    moss = bark_mat(561, ac, zc, r, fresh=False)

    def casca(k, L, A, z):
        if k != "end" and vnoise(L / 6, (A + z) / 4, 562) < 0.2:
            return ("verde", 2)  # musgo
        return moss(k, L, A, z)
    b += [Box(10, ac - w, zc - h, 104, ac + w, zc + h, casca) for h, w in ((r, r * 0.55), (r * 0.8, r * 0.85), (r * 0.5, r))]
    R0, zc0 = 15, 15

    def raiz(k, L, A, z):
        rr = rnd(int(L), int(A), int(z), 563)
        if k == "top":
            return ("terra", 1 + (rr > 0.5)) if rr > 0.08 else ("verde", 2)
        ang = math.atan2(z - zc0, A - ac)
        if abs(math.sin(ang * 6)) < 0.18 and math.hypot(A - ac, z - zc0) > 6:
            return ("marrom", 2)  # raízes
        if rr < 0.08:
            return ("conc", 1)  # pedra
        return ("terra", (rr > 0.3) + (rr > 0.8))
    for a in range(-R0, R0, 2):
        hh = math.sqrt(max(0, R0 * R0 - (a + 1) ** 2))
        b.append(Box(2, ac + a, max(0, zc0 - hh), 10, ac + a + 2, zc0 + hh, raiz))
    for l in (34, 56, 76):  # galhos quebrados
        b.append(Box(l, ac + r - 1, zc - 1, l + 2, ac + r + 6, zc + 1, ("marrom", 1)))
        b.append(Box(l + 8, ac - 1, zc + r - 1, l + 10, ac + 1, zc + r + 6, ("marrom", 1)))
    for t in range(46):  # copa seca
        l, a, zz = 88 + rnd(564, t, 1) * 22, 2 + rnd(564, t, 2) * 26, rnd(564, t, 3) * 12
        s = 2 + rnd(564, t, 4) * 3
        seca = rnd(t, 566) < 0.3
        b.append(Box(l, a, zz, l + s, a + s, zz + s,
                     lambda k, L, A, z, seca=seca: ("marrom", 1) if seca else
                     ("verde", 1 + (k == "top") + (rnd(int(L), int(A), int(z), 565) > 0.6))))
    return b


def toco_serrado_boxes():
    def m(k, L, A, z):
        if k == "top":
            d = math.hypot(L - 8, A - 8)
            if d > 4.6:
                return ("marrom", 2)
            return ("creme", 3) if int(d * 1.4) % 2 else ("creme", 2)
        return ("marrom", 1 + (rnd(int(L + A), int(z) // 2, 567) > 0.5))
    return [Box(2.5, 6, 0, 13.5, 10, 3, m), Box(3.5, 4.5, 0, 12.5, 11.5, 8, m), Box(4.5, 3.5, 0, 11.5, 12.5, 8, m)]


def pilha_toras_boxes():
    """Toras empilhadas em pirâmide (6 x 3 células), cortes claros em +L, estacas nos lados."""
    r = 5.5
    b = []
    rows = [((7, 18.5, 30, 41.5), r), ((12.75, 24.25, 35.75), r + 9.5), ((18.5, 30), r + 19)]
    k = 0
    for centers, zc in rows:
        for ac in centers:
            k += 1
            l0, l1 = 6 + rnd(571, k, 1) * 5, 84 + rnd(571, k, 2) * 8
            b += tora(l0, l1, ac, zc, r, 572 + k)
    for l in (24, 66):
        for a0 in (0, 45.5):
            b.append(Box(l, a0, 0, l + 3, a0 + 2.5, 30, lambda k, L, A, z: wood(k, L, A, z, 2)))
    return b


def maquina_florestal_boxes():
    """Trator florestal arrastador (8 x 4 células, frente em +L): amarelo desbotado, ferrugem, lama."""
    seed = 581

    def paint(k, L, A, z, lvl=1):
        r = rnd(int(L), int(A), int(z), seed)
        if k != "top" and z < 20 and rnd(int(L), int(z), seed + 2) < (20 - z) / 26:
            return ("terra", 1 + (r > 0.6))  # lama
        if vnoise(L / 7 + A / 11, z / 5, seed + 1) < 0.26 and r < 0.8:
            return ("terra", 1 + (r > 0.35) + (r > 0.8))  # ferrugem
        if r < 0.025:
            return ("terra", 2)
        if k == "top" and vnoise(L / 5, A / 5, seed + 3) < 0.25:
            return ("verde", 2) if r < 0.3 else ("terra", 3)  # agulhas e poeira
        return ("ambar", lvl)  # amarelo desbotado: tampa sem tom a mais
    P = lambda lvl=1: (lambda k, L, A, z: paint(k, L, A, z, lvl))
    b = []
    for c in (26, 100):
        for a0, a1 in ((2, 14), (50, 62)):
            def tire(k, L, A, z, c=c):
                d = math.hypot(L - c, z - 15)
                if k == "side":
                    if d < 3:
                        return ("conc", 1)
                    if d < 7:
                        return ("ambar", 0) if rnd(int(L), int(z), seed + 5) > 0.3 else ("terra", 2)  # aro
                    if d > 12.5 and int((math.atan2(z - 15, L - c) + 4) * 6) % 2:
                        return ("escuro", 0)  # garras
                return ("escuro", 1) if rnd(int(L), int(A), int(z), seed + 6) > 0.1 else ("asf", 1)
            for hl, hz in ((15, 8), (13, 12), (8, 15)):
                b.append(Box(c - hl, a0, 15 - hz, c + hl, a1, 15 + hz, tire))
        b.append(Box(c - 17, 1, 30, c + 17, 15, 32, P()))  # para-lamas
        b.append(Box(c - 17, 49, 30, c + 17, 63, 32, P()))
    b.append(Box(6, 14, 12, 122, 50, 28, P()))  # chassi

    def hood(k, L, A, z):
        if k == "end" and 18 <= A < 46 and 31 <= z < 43:
            return ("escuro", 0) if int(z) % 2 else ("asf", 1)  # grade
        return paint(k, L, A, z)
    b.append(Box(86, 16, 28, 122, 48, 46, hood))
    b.append(Box(104, 20, 46, 107, 23, 62, ("escuro", 1)))  # escapamento

    def cab(k, L, A, z):
        if k == "top":
            return paint(k, L, A, z)
        u, u0, u1 = (L, 52, 82) if k == "side" else (A, 16, 48)
        if u0 <= u < u1 and 44 <= z < 72:
            if abs(u - (u0 + u1) / 2) < 0.8:
                return paint(k, L, A, z)  # coluna
            if k == "side" and math.hypot(u - 60, z - 58) + (rnd(int(u), int(z), seed + 7) - 0.5) * 5 < 7:
                return ("escuro", 0)  # vidro quebrado
            return ("vidro", 2) if (u + z) % 13 < 1.5 else (("vidro", 1) if z > 58 else ("vidro", 0))
        return paint(k, L, A, z)
    b.append(Box(50, 14, 28, 84, 50, 74, cab))
    b.append(Box(48, 12, 74, 86, 52, 77, P()))  # teto
    b += [Box(8, 16, 28, 12, 20, 60, P()), Box(8, 44, 28, 12, 48, 60, P()), Box(8, 16, 56, 12, 48, 60, P())]  # arco
    b.append(Box(12, 22, 28, 22, 42, 38, ("escuro", 1)))  # guincho
    b.append(Box(4, 31, 6, 6, 33, 58, ("conc", 1)))  # cabo
    b.append(Box(3, 30, 2, 7, 34, 6, ("escuro", 1)))  # gancho
    b.append(Box(123, 2, 2, 127, 62, 20, P(0)))  # lâmina
    return b


def motosserra_boxes():
    def corpo(k, L, A, z):
        if rnd(int(L), int(A), int(z), 591) < 0.1:
            return ("terra", 2)
        if k == "side" and 4 <= L < 9 and 2 <= z < 5:
            return ("escuro", 1)  # aletas
        return ("laranja", 2 if k == "top" else 1)

    def sabre(k, L, A, z):
        if k == "side" and (z < 2.7 or z >= 4.3):
            return ("escuro", 1)  # corrente
        return ("conc", 3 if k == "top" else 2)
    return [Box(2, 4, 0, 12, 11, 7, corpo), Box(2, 6.5, 7, 10, 8.5, 9, ("escuro", 1)),
            Box(11, 3.5, 0, 12.5, 11.5, 10, ("escuro", 1)), Box(12.5, 6.5, 2, 30, 8.5, 5, sabre)]


def galao_boxes():
    def m(k, L, A, z):
        if k == "side" and 4 < L < 12 and 2 < z < 12 and abs(abs(L - 8) * 1.6 - abs(z - 7)) < 0.8:
            return ("verde", 2)  # X estampado
        if rnd(int(L), int(A), int(z), 593) < 0.06:
            return ("terra", 2)
        return ("verde", 4 + (k == "top"))
    return [Box(3, 5, 0, 13, 11, 14, m), Box(4, 7.5, 14, 9, 8.5, 17, ("escuro", 1)), Box(10, 7, 14, 12, 9, 16, ("conc", 2))]


def galao_tombado_boxes():
    def m(k, L, A, z):
        if k == "top" and 3 < L < 11 and abs(abs(L - 7) * 1.0 - abs(A - 8) * 1.4) < 0.8:
            return ("verde", 2)
        if rnd(int(L), int(A), int(z), 594) < 0.06:
            return ("terra", 2)
        return ("verde", 4 + (k == "top"))

    def mancha(k, L, A, z):
        return ("escuro", 1) if (L - 15) ** 2 + ((A - 9) * 0.8) ** 2 < 4 + rnd(int(L), int(A), 595) * 3 else None
    return [Box(13, 3, 0.2, 16, 15, 0.2, mancha), Box(1, 5, 0, 13, 11, 10, m),
            Box(13, 7.5, 4, 15, 8.5, 8, ("escuro", 1)), Box(13, 9, 1, 14.5, 10.5, 3, ("conc", 2))]


def lona_boxes(seed):
    """Lona azul jogada sobre material (3 x 2 células): colunas de 2 px com dobras."""
    bumps = [(14, 14, 10, 9), (32, 18, 8, 7), (24, 10, 6, 5)]
    hs = {}
    for i in range(24):
        for j in range(16):
            l, a = i * 2 + 1, j * 2 + 1
            if min(l, 48 - l, a, 32 - a) < 1.5 + vnoise(l / 4, a / 4, seed) * 3:
                continue
            h = 1.0
            for bl, ba, br, bh in bumps:
                d = math.hypot((l - bl) / br, (a - ba) / (br * 0.8))
                h = max(h, bh * max(0, 1 - d * d) + 1)
            hs[(i, j)] = max(1, int(round(h + (vnoise(l / 3, a / 3, seed + 1) - 0.5) * 2)))
    b = []
    for (i, j), h in hs.items():
        g = lambda a, c: hs.get((a, c), 0)
        slope = (g(i, j - 1) - g(i, j + 1)) * 0.3 - (g(i - 1, j) - g(i + 1, j)) * 0.3

        def m(k, L, A, z, slope=slope, i=i, j=j):
            if k != "top":
                return ("azul", 0)
            fold = vnoise(i / 1.5, j / 3, seed + 2) < 0.22
            return ("azul", max(0, min(3, int(round(1.4 + slope - (0.8 if fold else 0))))))
        b.append(Box(i * 2, j * 2, 0, i * 2 + 2, j * 2 + 2, h, m))
    return b


def cervo_boxes():
    """Cervo morto deitado de lado (3 x 2 células, cabeça em +L, patas para +A). Corpo intacto;
    só um pouco de sangue escuro no chão junto do focinho."""
    seed = 601
    b = []

    def ellip(cl, ca, rl, ra, rz, part):
        for i in range(math.floor(cl - rl), math.ceil(cl + rl)):
            for j in range(math.floor(ca - ra), math.ceil(ca + ra)):
                u, v = (i + 0.5 - cl) / rl, (j + 0.5 - ca) / ra
                q = 1 - u * u - v * v
                if q <= 0.02:
                    continue
                h = rz * math.sqrt(q)
                gg = rz / math.sqrt(q)
                shade = max(-1.5, min(1.5, (gg * v / ra) * 0.3 - (gg * u / rl) * 0.3))

                def fur(k, L, A, z, s=shade, part=part):
                    r = rnd(int(L), int(A), int(z), seed)
                    if k != "top":
                        return ("creme", 1) if (part == "corpo" and A > 17) else ("terra", 1)
                    if part == "corpo" and A > 17.5:
                        return ("creme", int(max(0, min(3, round(1.5 + s)))))  # barriga clara
                    if part == "corpo" and A < 7.5 and r < 0.6:
                        return ("terra", 1)  # lombo escuro
                    return ("terra", int(max(0, min(3, round(2 + s + (r - 0.5) * 0.6)))))
                b.append(Box(i, j, 0, i + 1, j + 1, max(1.0, h), fur))
    ellip(19, 13, 14, 7.5, 11, "corpo")
    ellip(32, 11.5, 6, 3.5, 6, "pescoco")
    ellip(40, 12.5, 5, 3.5, 5.5, "cabeca")
    ellip(45, 13, 3, 2.2, 3.5, "focinho")
    b.append(Box(47, 12, 0, 48, 14, 3, ("escuro", 0)))  # nariz
    b.append(Box(41, 11, 5.9, 42, 12, 5.9, ("escuro", 0)))  # olho fechado
    b.append(Box(37, 8.5, 3, 39.5, 10.5, 8, lambda k, L, A, z: ("creme", 2) if k == "side" else ("terra", 2)))  # orelha
    chifre = lambda k, L, A, z: ("creme", 2) if k == "top" else ("creme", 1)
    b += [Box(36, 3, 0, 37.5, 10, 2, chifre), Box(33, 3, 0, 37, 4.5, 2, chifre), Box(34, 6, 0, 36, 7, 1.5, chifre)]

    def pata(k, L, A, z):
        if A >= 29:
            return ("escuro", 0)  # casco
        return ("creme", 1) if A > 24 else ("terra", 2 if k == "top" else 1)
    for l in (7, 11, 29, 33):
        b.append(Box(l, 18, 1, l + 2, 30 + (l % 3), 3.5, pata))
    b.append(Box(4, 10, 4, 6.5, 13, 7, ("branco", 1)))  # rabo

    def sangue(k, L, A, z):
        d = ((L - 46.5) / 1.6) ** 2 + ((A - 16) / 2.4) ** 2 + (rnd(int(L * 2), int(A * 2), seed) - 0.5) * 0.6
        return ("sangue", 0) if d < 1 else None
    b.append(Box(44, 13, 0.1, 48, 19, 0.1, sangue))
    return b


def wood_post(k, L, A, z):
    if k == "top":
        return ("marrom", 3)
    if vnoise(L, z / 6, 612) < 0.3:
        return ("creme", 0)  # madeira desbotada
    return ("marrom", 2) if rnd(int(L), int(A), int(z), 611) > 0.12 else ("marrom", 1)


def arame(k, L, A, z):
    return ("conc", 1) if k == "top" else ("conc", 0)


def fios(l0, l1, a, zs, sag, seed, barbs=True):
    """Fios de arame farpado de l0 a l1 (em segmentos de 2 px, com barriga)."""
    b = []
    for zw in zs:
        L = l0
        while L < l1:
            t = (L + 1 - l0) / (l1 - l0)
            zz = max(0.5, zw - sag * math.sin(math.pi * t) * (1 + rnd(seed, zw, 3) * 0.5))
            b.append(Box(L, a - 0.5, zz, min(l1, L + 2), a + 0.5, zz + 1, arame))
            if barbs and int(L) % 6 == 2:
                b.append(Box(L, a - 1, zz - 0.5, L + 1, a + 1, zz + 1.5, arame))
            L += 2
    return b


def cerca_boxes(n=2, sag=1.5, seed=0):
    """Módulo de cerca de arame farpado: mourão no início (L 0..3) e 4 fios até o próximo módulo."""
    return [Box(0, 6.5, 0, 3, 9.5, 42, wood_post)] + fios(3, n * CELL, 8, (11, 20, 29, 38), sag, seed)


def placa_halden_layout():
    linhas = TEXTO_PLACA_HALDEN.split("|")
    n = max(4, math.ceil((max(text_width(l) for l in linhas) + 8) / CELL))
    return linhas, n


def cerca_placa_boxes(orient):
    """Módulo de cerca com a placa da Halden (texto em TEXTO_PLACA_HALDEN; células crescem com ele)."""
    linhas, n = placa_halden_layout()
    N = n * CELL
    z0 = 12
    z1 = z0 + 5 + len(linhas) * 10
    us = [N / 2 - text_width(l) / 2 for l in linhas]

    def board(k, L, A, z):
        if k != "side":
            return ("branco", 1) if k == "top" else ("conc", 2)
        u = L if orient == "x" else N - L
        v = z1 - z
        if u < 1.5 or u >= N - 1.5 or v < 1 or v >= z1 - z0 - 1:
            return ("conc", 1)  # borda
        if v < 3:
            return ("azul", 1)  # faixa
        for kk, l in enumerate(linhas):
            if text_on_pt(l, u - us[kk], v - (5 + kk * 10)):
                return ("azul", 0)
        bolt = min(abs(u - 4), abs(u - (N - 4)))
        if bolt < 1 and 4 <= v < 5:
            return ("conc", 0)  # parafuso
        if bolt < 1 and v >= 5 and rnd(int(u), int(v), 614) < 0.55:
            return ("terra", 2)  # ferrugem escorrida
        return ("branco", 2) if rnd(int(L), int(z), 613) > 0.07 else ("creme", 2)
    return cerca_boxes(n) + [Box(0.5, 9.5, z0, N - 0.5, 10.5, z1, board)]


def poste_metal(k, L, A, z):
    if rnd(int(L), int(A), int(z), 621) < 0.07:
        return ("terra", 2)
    return ("conc", 3) if k == "top" else ("conc", 2)


def tela(u, z, u0, u1, z0, z1):
    """Tela de arame em losangos com moldura de tubo; None = vão."""
    if u < u0 + 1.5 or u >= u1 - 1.5 or z < z0 + 1.5 or z >= z1 - 1.5 or abs(z - (z0 + z1) / 2) < 1:
        return ("conc", 2)
    if (u + z) % 4 < 1 or (u - z) % 4 < 1:
        return ("conc", 1) if rnd(int(u), int(z), 622) > 0.1 else ("terra", 2)
    return None


def corrente(k, L, A, z):
    return ("conc", 1) if (int(L) + int(z)) % 2 else ("asf", 2)


def portao_tela_boxes(aberto=False):
    """Portão de tela de 3 células entre dois postes; fechado com corrente e cadeado, ou aberto
    (folha girada para +A, cadeado aberto pendurado no poste)."""
    b = [Box(0, 6.5, 0, 3, 9.5, 62, poste_metal), Box(45, 6.5, 0, 48, 9.5, 62, poste_metal)]
    if not aberto:
        b.append(Box(4, 7.5, 2, 44, 8.5, 58, lambda k, L, A, z: tela(L, z, 4, 44, 2, 58) if k == "side" else ("conc", 2)))
        b.append(Box(42, 6.5, 27, 46, 9.8, 31, corrente))
        b.append(Box(43, 9.8, 21, 46, 11, 27, ("ambar", 1)))  # cadeado
        b.append(Box(43.5, 10, 27, 45.5, 10.8, 29, ("conc", 3)))
        b += fios(0, 48, 8, (63.5,), 0.5, 7)
    else:
        b.append(Box(3, 9.5, 2, 4, 46, 58, lambda k, L, A, z: tela(A, z, 9.5, 46, 2, 58) if k == "end" else ("conc", 2)))
        b.append(Box(44, 9.5, 14, 45, 10.5, 31, corrente))
        b.append(Box(43.5, 10, 9, 46, 11.5, 14, ("ambar", 1)))  # cadeado aberto
        b.append(Box(45, 10.2, 14, 46, 10.8, 17, ("conc", 3)))
    return b


def portao_halden_boxes(orient):
    """Portão da Halden aberto (6 x 3 células): pilares de concreto e duas folhas de tubo
    giradas para +A, com a placa HALDEN."""
    def concreto(k, L, A, z):
        r = rnd(int(L), int(A), int(z), 631)
        if r < 0.1:
            return ("conc", 1)
        return ("conc", 3) if k == "top" else ("conc", 2)
    b = [Box(0, 6, 0, 5, 11, 58, concreto), Box(91, 6, 0, 96, 11, 58, concreto)]
    b.append(Box(-0.5, 5.5, 58, 5.5, 11.5, 60, ("conc", 3)))
    b.append(Box(90.5, 5.5, 58, 96.5, 11.5, 60, ("conc", 3)))
    a0, a1 = 11, 47
    for l0, l1 in ((5, 7), (89, 91)):
        b += [Box(l0, a0, 6, l1, a1, 9, poste_metal), Box(l0, a0, 44, l1, a1, 47, poste_metal),
              Box(l0, a1 - 2, 6, l1, a1, 47, poste_metal)]
        for a in range(a0 + 4, a1 - 2, 5):
            b.append(Box(l0 + 0.5, a, 9, l1 - 0.5, a + 1, 44, poste_metal))

        def placa(k, L, A, z):
            if k != "end":
                return ("azul", 1)
            u = (44 - A) if orient == "x" else (A - 16)
            if text_on("HALDEN", u - 2.5, 31 - z):
                return ("branco", 2)
            return ("azul", 1)
        b.append(Box(l0 - 0.5, 16, 22, l1 + 0.5, 44, 34, placa))
    return b


def wall_manut_ext(tipo):
    """Casa de manutenção, face de fora: tábuas verticais com mata-juntas, madeira desbotada."""
    H = ANDAR

    def m(k, L, A, z):
        i, zi = int(L), int(z)
        if k != "side":
            return ("marrom", 1)
        if z >= H - 3:
            return ("marrom", 0) if z < H - 2 else ("marrom", 1)  # testeira
        if z < 5:
            return ("conc", 1) if rnd(i, zi, 401) > 0.25 else ("conc", 0)  # sapata
        if tipo in ("porta", "porta_cadeado") and 2 <= L < 14 and z < DOOR_H + 2:
            if L < 3 or L >= 13 or z >= DOOR_H:
                return ("marrom", 0)  # batente
            if tipo == "porta_cadeado":
                if 10 <= L < 13 and 30 <= z < 32:
                    return ("conc", 2)  # ferrolho
                if 10.5 <= L < 12.5 and 24 <= z < 29:
                    return ("ambar", 1) if L < 11.5 else ("ambar", 0)  # cadeado
                if 11 <= L < 12 and 29 <= z < 30:
                    return ("conc", 3)
            elif 11 <= L < 12 and 28 <= z < 31:
                return ("conc", 2)  # puxador
            zz = z - 5
            if int(zz) in (8, 9, 44, 45):
                return ("marrom", 3)  # travessas
            if 10 < zz < 44 and abs((L - 3) - (zz - 10) * 10 / 34) < 0.9:
                return ("marrom", 3)  # diagonal
            return ("marrom", 1) if i % 3 == 0 else ("marrom", 2)
        if tipo in ("janela", "janela_quebrada") and 3 <= L < 13 and 30 <= z < 54:
            if L < 4 or L >= 12 or z < 31 or z >= 53 or abs(L - 8) < 0.5 or abs(z - 42) < 0.5:
                return ("marrom", 3)  # moldura e cruz
            return window_glass(L, z, 4, 12, 31, 53, curtain=False, broken=tipo == "janela_quebrada", seed=i)
        u = i % 4
        r = rnd(i, zi // 2, 402)
        if u == 0:
            return ("marrom", 1)  # mata-junta (sombra)
        if u == 1:
            return ("marrom", 3) if r > 0.2 else ("marrom", 2)
        if z < 16 and rnd(i, zi, 404) < (16 - z) / 30:
            return ("terra", 1)  # respingo de lama
        if vnoise(L / 3, z / 9, 405) < 0.22:
            return ("creme", 0)  # desbotado
        if rnd(i, 403) < 0.25 and r < 0.5:
            return ("marrom", 1)
        return ("marrom", 2)
    return m


def wall_manut_int(tipo):
    """Casa de manutenção, face de dentro: tábuas horizontais e caibros; 'ferramentas': painel com ferramentas."""
    H = ANDAR

    def m(k, L, A, z):
        i, zi = int(L), int(z)
        if k != "side":
            return ("marrom", 2)
        if tipo == "porta" and 2 <= L < 14 and z < DOOR_H + 2:
            if L < 3 or L >= 13 or z >= DOOR_H:
                return ("marrom", 1)
            if 4 <= L < 5 and 28 <= z < 31:
                return ("conc", 2)  # trinco
            return ("marrom", 3) if int(z) % 9 == 0 else ("marrom", 2)
        if tipo == "janela" and 3 <= L < 13 and 30 <= z < 54:
            if L < 4 or L >= 12 or z < 31 or z >= 53 or abs(L - 8) < 0.5 or abs(z - 42) < 0.5:
                return ("marrom", 3)
            return window_glass(L, z, 4, 12, 31, 53, curtain=False, seed=i)
        if tipo == "ferramentas" and 1 <= L < 15 and 22 <= z < 60:
            if 2 <= L < 9 and 47 <= z < 53 and z - 47 < (L - 2) * 0.9 + 1:
                return ("conc", 3) if z > 51 else ("conc", 2)  # serrote
            if 9 <= L < 11 and 47 <= z < 53:
                return ("marrom", 3)
            if 11.5 <= L < 12.5 and 28 <= z < 43:
                return ("marrom", 3)  # martelo
            if 10 <= L < 14 and 43 <= z < 46:
                return ("escuro", 1)
            if 3 <= L < 4 and 26 <= z < 39:
                return ("conc", 3)  # chave
            if 2 <= L < 5 and 39 <= z < 42 and not (3 <= L < 4 and z >= 40.5):
                return ("conc", 3)
            if 3.5 <= abs(math.hypot(L - 7.5, z - 33)) < 4.8:
                return ("creme", 2)  # rolo de corda
            if 1 <= L < 15 and 22 <= z < 60:
                return ("creme", 0) if (i % 3 == 1 and zi % 3 == 1) else ("creme", 1)  # painel furado
        if i % 8 == 0 or z < 3 or z >= H - 3:
            return ("marrom", 1)  # caibros
        if zi % 6 == 0:
            return ("marrom", 0)
        if z < 14 and rnd(i, zi, 406) < 0.08:
            return ("verde", 1)  # umidade
        return ("marrom", 2) if rnd(i, zi // 6, 407) > 0.3 else ("marrom", 3)
    return m


def telhado_manut_boxes(seed, dirty=False):
    """Telha de zinco ondulada enferrujada (módulo de 1 célula); dirty: furo e mais ferrugem."""
    def m(k, L, A, z):
        r = rnd(int(L), int(A * 2), seed)
        if k != "top":
            return ("conc", 0) if int(L) % 3 else ("asf", 3)
        if dirty and (L - 10) ** 2 + ((A - 6) * 1.3) ** 2 < 10:
            return None  # furo
        if vnoise(L / 5, A / 5, seed) < (0.35 if dirty else 0.22):
            return ("terra", 1 + (r > 0.5))  # ferrugem
        if r < 0.05:
            return ("verde", 2) if r < 0.025 else ("ambar", 0)  # agulhas
        return ("conc", 0) if int(L) % 3 == 0 else ("conc", 1 + (int(L) % 3 == 1))
    return [Box(0, 0, ANDAR, CELL, CELL, ANDAR + 3, m)]


def bancada_boxes():
    """Bancada de 3 células encostada na parede (A 2..15), com morsa, martelo, chave, almotolia e pano."""
    zt = Z_BANCADA

    def tampo(k, L, A, z):
        r = rnd(int(L), int(A), 641)
        if k != "top":
            return ("marrom", 1)
        if vnoise(L / 4, A / 4, 642) < 0.2:
            return ("terra", 1)  # mancha de óleo
        return ("marrom", 3) if r > 0.15 else ("creme", 0)
    leg = lambda k, L, A, z: wood(k, L, A, z, 2)
    b = [Box(0, 2, zt - 3, 48, 15, zt, tampo), Box(1, 3, 6, 47, 14, 8, leg)]
    for l in (1, 44):
        for a in (3, 12):
            b.append(Box(l, a, 0, l + 3, a + 2, zt - 3, leg))
    b.append(Box(6, 5, 8, 10, 9, 14, metal_rust("azul", 1, 643, 0.1)))  # lata
    b.append(Box(28, 5, 8, 40, 12, 14, metal_rust("azul", 0, 644, 0.12)))  # caixa de ferramentas
    b.append(Box(2, 5, zt, 9, 11, zt + 5, ("conc", 1)))  # morsa
    b.append(Box(9, 6, zt + 2, 10, 10, zt + 5, ("escuro", 1)))
    b.append(Box(10, 7.5, zt + 3, 14, 8.5, zt + 4, ("conc", 2)))
    b.append(Box(18, 5, zt, 20, 9, zt + 2, ("escuro", 1)))  # martelo
    b.append(Box(20, 6.5, zt, 28, 7.5, zt + 1, ("marrom", 3)))
    b.append(Box(30, 10, zt, 38, 11.2, zt + 1, ("conc", 3)))  # chave
    b.append(Box(40, 4, zt, 44, 8, zt + 6, metal_rust("ambar", 0, 645, 0.15)))  # almotolia
    b.append(Box(44, 5.5, zt + 4, 47, 6.5, zt + 5, ("conc", 2)))
    b.append(Box(12, 9.5, zt + 0.5, 17, 14, zt + 0.5, lambda k, L, A, z: ("creme", 1) if rnd(int(L), int(A), 646) > 0.3 else ("terra", 2)))  # pano
    return b


def pe_de_cabra_boxes(zb=0):
    """Pé de cabra (2 x 1 células, ~0,75 m) pintado de azul, pontas de aço."""
    aco = lambda k, L, A, z: ("azul", 2) if k == "top" else ("azul", 1)
    ponta = lambda k, L, A, z: ("conc", 3) if k == "top" else ("conc", 2)
    a0, a1 = 7.2, 8.8
    return [Box(8, a0, zb, 24, a1, zb + 1.6, aco), Box(6, a0 - 0.2, zb, 8, a1 + 0.2, zb + 1, ponta),
            Box(24, a0, zb, 26, a1, zb + 2.5, aco), Box(25.5, a0, zb + 2.5, 27.5, a1, zb + 4.5, ponta)]


def catalog_floresta(P, floor, obj, nat):
    def floor_xy(nome, prio, mat, desc):
        for o in ("x", "y"):
            P.append(dict(nome=f"{nome}_{o}", grupo="chao", camada="chao", prioridade=prio, nl=1, na=1, altura=0,
                          orients=(o,), suffix=False, boxes=lambda oo, mat=mat: [Box(0, 0, 0, CELL, CELL, 0, mat)],
                          contorno=False, solido=False, descricao=desc))

    # chão
    floor("chao_mata", 1, forest_floor(501), "Chão da mata: terra escura com agulhas de pinheiro")
    floor("chao_mata_b", 1, forest_floor(502, needles=0.12, moss=0.3), "Chão da mata com musgo")
    floor("chao_mata_c", 1, forest_floor(503, needles=0.15, leaves=0.12), "Chão da mata com folhas secas")
    floor("chao_trilha", 1, trail(504), "Trilha de terra batida")
    floor("chao_trilha_lama", 2, trail(505, wet=0.4), "Trilha com lama")
    floor_xy("chao_trilha_raizes", 1, trail(506, roots=2), "Trilha com raízes atravessando (ao longo do eixo)")
    floor_xy("chao_trilha_borda_n", 1, edge(trail(507), forest_floor(508, moss=0.25), 509, "n"),
             "Borda da trilha: mata no lado de trás da célula (n)")
    floor_xy("chao_trilha_borda_s", 1, edge(trail(510), forest_floor(511, moss=0.25), 512, "s"),
             "Borda da trilha: mata no lado da frente da célula (s)")
    floor_xy("chao_lama_pneu", 1, mud_track(513),
             "Lama com marca de pneu de máquina pesada ao longo do eixo (1 roda; a outra a 3-4 células)")
    floor_xy("chao_cascalho_sulco", 1, gravel_rut(514), "Cascalho da estrada de serviço com sulco de roda")
    floor_xy("chao_cascalho_borda_n", 1, edge(gravel(515), forest_floor(516, moss=0.3), 517, "n", 4),
             "Borda da estrada de serviço: mata no lado de trás (n)")
    floor_xy("chao_cascalho_borda_s", 1, edge(gravel(518), forest_floor(519, moss=0.3), 520, "s", 4),
             "Borda da estrada de serviço: mata no lado da frente (s)")
    floor("chao_madeira", 1, floor_madeira(521), "Piso de tábuas da casa de manutenção")
    floor("chao_madeira_b", 2, floor_madeira(522, dirty=True), "Piso de tábuas sujo de barro")
    floor("chao_soterrado", 1, buried_floor(523), "Terra revirada e molhada do deslizamento (trilha soterrada)")

    # decalques
    def decal(nome, nl, na, mat, desc, prio=1, orients=("-",)):
        obj(nome, prio, nl, na, 0, lambda o, nl=nl, na=na, mat=mat: [Box(0, 0, 0, nl * CELL, na * CELL, 0, mat)], desc,
            orients, contorno=False, camada="decoracao", solido=False, grupo="decoracao")
    decal("decal_agulhas", 3, 3, decal_mata(530, 48, 48, "agulhas"), "Agulhas de pinheiro e pinhas")
    decal("decal_folhas_mata", 3, 3, decal_mata(531, 48, 48, "folhas"), "Folhas secas e gravetos (mata)")
    decal("decal_raizes", 3, 2, decal_mata(532, 48, 32, "raizes"), "Raízes expostas (a árvore fica do lado L = 0)",
          orients=("x", "y"))
    decal("decal_terra_revirada", 5, 4, decal_mata(533, 80, 64, "revirada"), "Terra revirada (em volta do cervo)")
    decal("decal_serragem", 3, 2, decal_mata(534, 48, 32, "serragem"), "Serragem e lascas (madeireira)")
    decal("decal_marcas_pneu", 6, 4, decal_mata(535, 96, 64, "pneu"),
          "Marcas de pneu de veículo pesado na lama (par de rodas)", orients=("x", "y"))

    # mata densa
    nat("pinheiro_d", 1, 1, lambda: pinheiro(221, 170, 34), "Pinheiro muito alto", h=170)
    nat("pinheiro_e", 1, 1, lambda: pinheiro(222, 130, 22, base=1.1), "Pinheiro estreito e escuro", h=130)
    nat("pinheiro_seco", 2, 1, lambda: pinheiro(223, 120, 22, ramp="marrom", sparse=0.5, base=1.3, trunk_h=0.9),
        "Pinheiro seco", h=120)
    nat("arbusto_c", 1, 1, lambda: arbusto(224, 20, 12), "Arbusto grande e denso", h=42)
    nat("arbusto_d", 1, 1, lambda: arbusto(225, 12, 7, base=1.6), "Arbusto escuro", h=26)
    nat("arbusto_seco", 2, 1, lambda: arbusto_seco(226), "Arbusto seco", h=28)
    nat("sub_bosque_a", 1, 2, lambda: sub_bosque(227), "Sub-bosque: moita baixa com capim e samambaias (2 x 2)", h=22)
    nat("sub_bosque_b", 2, 2, lambda: sub_bosque(228, dry=True), "Sub-bosque mais seco (2 x 2)", h=20)
    nat("samambaia_a", 1, 1, lambda: samambaia(229, 9, 16), "Samambaia", solido=False, h=16)
    nat("samambaia_b", 1, 1, lambda: samambaia(230, 6, 11, dry=True), "Samambaia pequena amarelando",
        solido=False, h=11)
    obj("arvore_caida", 1, 7, 2, 34, arvore_caida_boxes(), "Pinheiro caído com raiz e terra (raiz em L = 0)",
        ("x", "y"), grupo="natureza")
    obj("toco_serrado", 1, 1, 1, 8, toco_serrado_boxes(), "Toco cortado a motosserra", grupo="natureza")

    # madeireira abandonada
    obj("pilha_toras", 1, 6, 3, 30, pilha_toras_boxes(), "Pilha de toras da madeireira", ("x", "y"))
    obj("maquina_florestal", 1, 8, 4, 77, maquina_florestal_boxes(),
        "Trator florestal (arrastador) abandonado e enferrujado, frente em +L", ("x", "y"))
    obj("motosserra", 1, 2, 1, 10, motosserra_boxes(), "Motosserra largada no chão", ("x", "y"), solido=False)
    obj("galao", 1, 1, 1, 17, galao_boxes(), "Galão de combustível", solido=False)
    obj("galao_tombado", 2, 1, 1, 10, galao_tombado_boxes(), "Galão tombado vazando", ("x", "y"), solido=False)
    obj("lona", 1, 3, 2, 10, lona_boxes(541), "Lona azul jogada sobre material", ("x", "y"), contorno=False)

    # cervo, cerca, portões
    obj("cervo_morto", 1, 3, 2, 11, cervo_boxes(), "Cervo morto, corpo intacto (pouco sangue no focinho)",
        ("x", "y"), solido=False)
    obj("cerca_arame", 1, 2, 1, 42, cerca_boxes(), "Cerca de arame farpado (módulo de 2 células, mourão no início)",
        ("x", "y"))
    obj("cerca_arame_caida", 2, 2, 1, 42, cerca_boxes(sag=9, seed=1), "Cerca com os fios caídos", ("x", "y"))
    obj("cerca_arame_fim", 1, 1, 1, 42, [Box(0, 6.5, 0, 3, 9.5, 42, wood_post)], "Mourão que fecha a cerca")
    linhas, n = placa_halden_layout()
    obj("cerca_placa", 1, n, 1, 42, cerca_placa_boxes,
        f"Cerca com placa {' / '.join(linhas)} ({n} células; texto em TEXTO_PLACA_HALDEN)", ("x", "y"))
    obj("portao_tela", 1, 3, 1, 64, portao_tela_boxes(), "Portão de tela fechado com corrente e cadeado", ("x", "y"))
    obj("portao_tela_aberto", 1, 3, 3, 62, portao_tela_boxes(True),
        "Portão de tela aberto (folha girada para +A, cadeado aberto)", ("x", "y"), solido=False)
    obj("portao_halden_aberto", 1, 6, 3, 60, portao_halden_boxes,
        "Portão da Halden aberto na estrada de serviço (pilares em L 0 e L 96; folhas para +A)", ("x", "y"),
        solido=False)

    # casa de manutenção (paredes em WALLS: parede_manutencao_*, canto_manutencao_ext)
    obj("telhado_manutencao", 1, 1, 1, ANDAR + 3, telhado_manut_boxes(651), "Telhado de zinco da casa de manutenção",
        contorno=False, camada="telhado", solido=False, grupo="telhado", elevacao=ANDAR)
    obj("telhado_manutencao_b", 2, 1, 1, ANDAR + 3, telhado_manut_boxes(652, dirty=True),
        "Telhado de zinco furado e enferrujado", contorno=False, camada="telhado", solido=False, grupo="telhado",
        elevacao=ANDAR)
    obj("bancada", 1, 3, 1, Z_BANCADA + 6, bancada_boxes(), "Bancada com morsa e ferramentas (encostar na parede)",
        ("x", "y"))
    obj("pe_de_cabra", 1, 2, 1, 5, pe_de_cabra_boxes(), "Pé de cabra no chão", ("x", "y"), solido=False)
    obj("pe_de_cabra_bancada", 1, 2, 1, Z_BANCADA + 5, pe_de_cabra_boxes(Z_BANCADA), "Pé de cabra sobre a bancada",
        ("x", "y"), solido=False, elevacao=Z_BANCADA, sobre="bancada")

    # trilha soterrada
    obj("soterramento", 1, 6, 6, 64,
        slide_mound(661, 6, 60, rocks=[(30, 24, 7), (64, 40, 9), (46, 70, 6), (22, 58, 5), (76, 66, 7), (56, 18, 5)],
                    logs=[(14, 74, 60, 74, 5), (70, 20, 70, 58, 4)],
                    trees=[(8, 38, 92, 38, 5), (40, 90, 40, 12, 4)], roots=14),
        "Trilha soterrada: monte de terra molhada, pedras, toras e pinheiros tombados (6 x 6)")
    obj("soterramento_b", 1, 4, 4, 40,
        slide_mound(662, 4, 38, rocks=[(20, 18, 6), (44, 38, 7), (26, 48, 4)], logs=[(10, 30, 50, 30, 4)],
                    trees=[(52, 8, 52, 60, 4)], roots=8),
        "Terra do deslizamento na borda da trilha: monte menor com pedras, tora e pinheiro tombado (4 x 4)")


# --------------------------------------------------------------------------------------
# Catálogo
# --------------------------------------------------------------------------------------

# --------------------------------------------------------------------------------------
# Kit de interiores (T-078, decisão 44): mapas internos da lanchonete, do motel e da casa de
# manutenção. Paredes cheias (fundo) e cortadas (frente/divisórias), portas internas, janelas com a
# luz de fora, mobília, cozinha, banheiros, depósito, quartos, bagunça de fuga e decalques.
# --------------------------------------------------------------------------------------

Z_COZINHA = 24  # tampo da bancada, pia, fogão e chapa da cozinha (~0,9 m)
Z_COMODA = 30  # tampo da cômoda do quarto (TV de tubo em cima)
Z_MESA_MAPA = 20  # tampo da mesa da casa de manutenção
CORTE_H = {"rodape": 8, "meia": 24}  # paredes cortadas (frente e divisórias)
QUARTOS_MOTEL = 8  # portas numeradas 1..N
INT_H = {"lanchonete": LANCH_INT_H, "motel": ANDAR, "manutencao": ANDAR}


def S(top, side):
    """Material: tampa e lados (cada um (rampa, nível)); a face +L sai um tom abaixo."""
    return lambda k, L, A, z: top if k == "top" else side


def cyl(cl, ca, r, z0, z1, mat):
    """Cilindro vertical aproximado por fatias de 1 px ao longo de L."""
    out = []
    n = int(math.ceil(r))
    for d in range(-n, n):
        x = d + 0.5
        h = math.sqrt(max(0.0, r * r - x * x))
        if h >= 0.3:
            out.append(Box(cl + d, ca - h, z0, cl + d + 1, ca + h, z1, mat))
    return out


def cyl_h(l0, l1, ca, zc, r, mat):
    """Cilindro deitado ao longo de L (fatias de 1 px em z)."""
    out = []
    n = int(math.ceil(r))
    for d in range(-n, n):
        x = d + 0.5
        h = math.sqrt(max(0.0, r * r - x * x))
        if h >= 0.3 and zc + d >= 0:
            out.append(Box(l0, ca - h, zc + d, l1, ca + h, zc + d + 1, mat))
    return out


def cyl_mat(ramp, lvl, cl, r, top=None, bands=(), band=None, seed=0, rust=0.0):
    """Material de cilindro: claro à esquerda, escuro à direita; faixas em z; ferrugem."""
    def m(k, L, A, z):
        if k == "top":
            if callable(top):
                return top(L, A)
            return top if top else (ramp, lvl + 1)
        for b in bands:
            if b <= z < b + 1:
                return band or (ramp, lvl - 1)
        if rust and rnd(int(L), int(z), int(A), seed) < rust:
            return ("terra", 1) if rnd(int(L), int(z), seed + 1) < 0.5 else ("terra", 2)
        d = (L - cl) / max(r, 0.5)
        return (ramp, lvl + 1) if d < -0.4 else ((ramp, lvl - 1) if d > 0.55 else (ramp, lvl))
    return m


def label_on(s, L, z, cl, ztop, orient, pt=False):
    """Texto centrado em L = cl, linha de cima em z = ztop; espelhado na _y (lê da esquerda)."""
    w = text_width(s)
    u = (L - (cl - w / 2)) if orient == "x" else ((cl + w / 2) - L)
    if pt:
        return text_on_pt(s, u, ztop - z)
    return text_on(s, u, ztop - z)


# --- janelas com a luz de fora ---

def win_light(L, z, l0, l1, z0, z1, luz, seed=0):
    """Vidro visto de dentro: 'noite' (azul escuro, chuva, pinheiros) ou 'dia' (céu nublado claro)."""
    u, v = L - l0, z1 - z
    h = z1 - z0
    tri = abs(((u + seed) / 3.5) % 2 - 1)  # copas de pinheiro ao longe
    mata = v > h - 3 - 6 * (1 - tri) - 2 * rnd(int(u) // 3, seed, 713)
    if luz == "noite":
        if mata:
            return ("escuro", 1) if v < h - 1 else ("escuro", 0)
        if (u * 0.5 + v) % 7 < 0.7 and rnd(int(u), int(v) // 4, seed, 714) < 0.55:
            return ("azul", 1)  # chuva escorrendo
        if (u * 2 + v) % 16 < 1.0:
            return ("vidro", 1)  # reflexo
        return ("vidro", 0) if v < h * 0.3 else ("azul", 0)
    if mata:
        return ("verde", 2) if v < h - 2 else ("verde", 1)
    if (u * 2 + v) % 15 < 1.5:
        return ("branco", 2)  # reflexo
    if (u * 0.5 + v) % 9 < 0.6 and rnd(int(u), int(v) // 4, seed, 715) < 0.4:
        return ("vidro", 2)  # gotas
    return ("branco", 1) if v < h * 0.45 else ("vidro", 2)


def int_window(predio, L, z, luz, seed=0):
    if predio == "lanchonete":
        if not (1 <= L < 15 and 22 <= z < 62):
            return None
        if z < 24 or z >= 60 or L < 2 or L >= 14:
            return ("conc", 3)  # caixilho
        if z >= 52:
            return ("creme", 2) if int(z) % 3 == 0 else ("creme", 3)  # persiana meio erguida
        return win_light(L, z, 2, 14, 24, 52, luz, seed)
    if predio == "motel":
        if not (2 <= L < 14 and 24 <= z < 56):
            return None
        if L < 3 or L >= 13 or z < 26 or z >= 55:
            return ("creme", 3)
        if abs(z - 40.5) < 0.6:
            return ("creme", 3)  # travessa
        return win_light(L, z, 3, 13, 26, 55, luz, seed)
    if predio == "loja":  # T-084
        if not (1 <= L < 15 and 26 <= z < 60):
            return None
        if z < 28 or z >= 58 or L < 2 or L >= 14:
            return ("conc", 3)
        return win_light(L, z, 2, 14, 28, 58, luz, seed)
    if not (3 <= L < 13 and 30 <= z < 54):
        return None
    if L < 4 or L >= 12 or z < 31 or z >= 53 or abs(L - 8) < 0.5 or abs(z - 42) < 0.5:
        return ("marrom", 3)
    return win_light(L, z, 4, 12, 31, 53, luz, seed)


# --- acabamentos das paredes internas ---

def azulejo_int(predio):
    """Azulejo até o teto (cozinha e banheiros): lanchonete branco e azul; motel creme e verde."""
    H = INT_H[predio]
    if predio == "lanchonete":
        tile, alt, faixa = ("branco", 2), ("branco", 1), ("azul", 1)
    elif predio == "loja":  # T-084
        tile, alt, faixa = ("branco", 2), ("conc", 3), ("ambar", 1)
    else:
        tile, alt, faixa = ("creme", 3), ("creme", 2), ("verde", 3)

    def m(k, L, A, z):
        i, zi = int(L), int(z)
        if k != "side":
            return ("creme", 2)
        if z >= H - 3:
            return ("conc", 3)
        if 40 <= z < 42:
            return faixa
        if i % 8 == 0 or zi % 6 == 0:
            return ("conc", 2)  # rejunte (azulejo 8 x 6)
        if z < 14 and rnd(i, zi, 711) < (14 - z) / 34:
            return ("creme", 1) if rnd(i, zi, 712) < 0.6 else ("terra", 2)  # encardido
        if vnoise(L / 6, z / 6, 716) < 0.14:
            return ("creme", 1)  # gordura/umidade
        return alt if rnd(i // 8, zi // 6, 717) < 0.12 else tile
    return m


def int_finish(predio, acab=""):
    if acab == "azulejo":
        return azulejo_int(predio)
    return {"lanchonete": wall_lanch_int, "motel": wall_motel_int, "manutencao": wall_manut_int,
            "loja": lambda t: wall_loja_int(t)}[predio]("lisa")


def door_closed(predio, L, z, orient, numero=None, placa=None):
    """Porta fechada (L 3..13, vão DOOR_H). numero: placa do quarto; placa: texto (WC)."""
    if not (2 <= L < 14 and z < DOOR_H + 1):
        return None
    if L < 3 or L >= 13 or z >= DOOR_H:
        return {"lanchonete": ("conc", 2), "motel": ("marrom", 3), "manutencao": ("marrom", 1), "loja": ("conc", 2)}[predio]
    if numero is not None and 6 <= L < 10 and 42 <= z < 50:
        if label_on(str(numero), L, z, 8, 48, orient):
            return ("escuro", 0)
        return ("ambar", 1) if z >= 43 else ("ambar", 0)
    if placa and 5 <= L < 11 and 43 <= z < 51:
        if label_on(placa, L, z, 8, 49, orient):
            return ("asf", 1)
        return ("branco", 2) if z >= 44 else ("conc", 3)
    if 10.5 <= L < 11.5 and 26 <= z < 29:
        return ("ambar", 1) if predio != "lanchonete" else ("conc", 4)  # maçaneta
    if predio == "loja":  # T-084: porta lisa pintada com chapa de chute
        if z < 6:
            return ("conc", 3)
        return ("creme", 1) if rnd(int(L), int(z), 941) < 0.06 else ("creme", 2)
    if predio == "lanchonete":
        if placa is None and (L - 8) ** 2 + (z - 40) ** 2 < 7:
            return ("vidro", 2) if L < 8 else ("vidro", 1)  # visor (vai e vem)
        if z < 5:
            return ("conc", 3)  # chapa de chute
        return ("marrom", 3) if int(z) % 14 == 0 else ("marrom", 2)
    if predio == "motel":
        if (5 <= L < 11 and int(z) in (8, 26, 30, 52)) or (int(L) in (5, 10) and 8 <= z < 52):
            return ("marrom", 1)  # almofadas
        return ("marrom", 2) if rnd(int(L), int(z), 721) > 0.08 else ("marrom", 1)
    return ("marrom", 3) if int(z) % 9 == 0 else ("marrom", 2)


def leaf_mat(predio):
    """Folha da porta aberta (girada para dentro, +A); a face que aparece é a +L."""
    def m(k, L, A, z):
        if k == "top":
            return ("marrom", 3)
        if k == "end":
            if WALL_T + 8 <= A < WALL_T + 9 and 26 <= z < 29:
                return ("ambar", 2) if predio != "lanchonete" else ("conc", 4)
            if predio == "lanchonete" and (A - WALL_T - 5) ** 2 + (z - 40) ** 2 < 6:
                return ("vidro", 2)
            if predio == "motel" and (int(A) in (WALL_T + 2, WALL_T + 8) or int(z) in (8, 30, 52)):
                return ("marrom", 2)
            if predio == "manutencao" and int(z) % 9 == 0:
                return ("marrom", 3)
            return ("marrom", 3) if rnd(int(A), int(z), 722) > 0.1 else ("marrom", 2)
        return ("marrom", 2)
    return m


def int_wall_boxes(predio, acab, tipo, o):
    """Parede cheia de fundo do interior (bloco na borda de trás da célula, como as _int)."""
    H = INT_H[predio]
    base = int_finish(predio, acab)
    T = WALL_T
    frame = {"lanchonete": ("conc", 2), "motel": ("marrom", 3), "manutencao": ("marrom", 1), "loja": ("conc", 2)}[predio]
    if tipo == "porta_aberta":
        def m(k, L, A, z):
            if k == "end" and L <= 3.5 and z < DOOR_H:
                return frame  # requadro do vão
            if k == "side" and z < DOOR_H + 1 and (2 <= L < 14):
                return frame
            return base(k, L, A, z)
        soleira = S(("marrom", 1) if predio != "lanchonete" else ("conc", 2), ("marrom", 0))
        return [Box(0, 0, 0, 3, T, H, m), Box(13, 0, 0, 16, T, H, m), Box(3, 0, DOOR_H, 13, T, H, m),
                Box(3, 0, 0, 13, T, 0.6, soleira), Box(3, T, 0, 4.5, T + 10, DOOR_H - 1, leaf_mat(predio))]

    def m(k, L, A, z):
        if k == "side":
            c = None
            if tipo == "porta":
                c = door_closed(predio, L, z, o)
            elif tipo.startswith("porta_quarto_"):
                c = door_closed(predio, L, z, o, numero=int(tipo.rsplit("_", 1)[1]))
            elif tipo == "porta_banheiro":
                c = door_closed(predio, L, z, o, placa="WC")
            elif tipo in ("janela_noite", "janela_dia"):
                c = int_window(predio, L, z, tipo[7:], seed=3)
            if c:
                return c
        return base(k, L, A, z)
    return [Box(0, 0, 0, CELL, T, H, m)]


def corte_boxes(predio, corte, porta=False, canto=False):
    """Parede cortada (frente do mapa e divisórias): meia altura ou só o rodapé; tampa = corte escuro."""
    h = CORTE_H[corte]
    base = int_finish(predio, "")
    T = WALL_T

    def m(k, L, A, z):
        if k == "top":
            if A < 0.8 or A >= T - 0.8 or (canto and (L < 0.8 or L >= T - 0.8)):
                return ("creme", 3) if predio != "manutencao" else ("marrom", 3)
            return ("escuro", 1)
        return base(k, L + (6 if canto else 0), A, z)
    if canto:
        return [Box(0, 0, 0, T, T, h, m)]
    if porta:
        soleira = S(("marrom", 1) if predio != "lanchonete" else ("conc", 2), ("marrom", 0))
        return [Box(0, 0, 0, 3, T, h, m), Box(13, 0, 0, 16, T, h, m), Box(3, 0, 0, 13, T, 0.6, soleira)]
    return [Box(0, 0, 0, CELL, T, h, m)]


# --- chão dos interiores (1 célula, sem emenda) ---

def floor_xadrez(seed, dirt=0.2, worn=0.1):
    def m(k, L, A, z):
        sx, sy = tile_screen(L, A)
        r = rnd(int(sx), int(sy * 2), seed)
        dark = (int(L // 4) + int(A // 4)) % 2 == 0
        n = vnoise(L / 5, A / 5, seed, period=None)
        if (int(L) % 4 == 0 or int(A) % 4 == 0) and r < worn:
            return ("asf", 3)  # junta gasta
        if n < dirt and r < 0.55:
            return ("creme", 1) if r < 0.25 else ("creme", 2)  # barro
        if dark:
            return ("asf", 1) if r > 0.1 else ("asf", 2)
        return ("conc", 4) if r > 0.14 else ("conc", 3)
    return m


def floor_cozinha(seed, ralo=False):
    """Lajota cerâmica 8 x 8 creme com rejunte escuro e gordura; ralo no meio."""
    def m(k, L, A, z):
        i, j = int(L), int(A)
        if ralo and 6 <= L < 10 and 6 <= A < 10:
            if L < 6.6 or L >= 9.4 or A < 6.6 or A >= 9.4:
                return ("conc", 1)
            return ("escuro", 1) if (i + j) % 2 else ("asf", 2)
        if i % 8 == 0 or j % 8 == 0:
            return ("asf", 4) if rnd(i, j, seed) > 0.2 else ("asf", 3)
        n = vnoise(L / 4, A / 4, seed, period=4)
        r = rnd(i, j, seed + 1)
        if n < 0.22:
            return ("creme", 0) if r < 0.5 else ("creme", 1)  # gordura
        if r < 0.05:
            return ("creme", 3)
        return ("creme", 1) if ((i // 8 + j // 8) % 2) else ("creme", 2)
    return m


def floor_pastilha(seed, ramp_a=("branco", 2), ramp_b=("azul", 2), grout=("conc", 2), q=4, prob=0.15):
    """Pastilhas/ladrilhos q x q (banheiros), algumas de outra cor, rejunte com mofo."""
    def m(k, L, A, z):
        i, j = int(L), int(A)
        if i % q == 0 or j % q == 0:
            return ("verde", 2) if rnd(i, j, seed) < 0.05 else grout
        r = rnd(i // q, j // q, seed + 1)
        if r < prob:
            return ramp_b
        if rnd(i, j, seed + 2) < 0.05:
            return ("creme", 1)
        return ramp_a
    return m


def floor_concreto(seed, oleo=False):
    def m(k, L, A, z):
        i, j = int(L), int(A)
        n = vnoise(L / 4, A / 4, seed, period=4)
        r = rnd(i, j, seed)
        if oleo and (L - 9) ** 2 + ((A - 7) * 1.3) ** 2 < 10 + (vnoise(L / 2, A / 2, seed + 1) - 0.5) * 14:
            return ("escuro", 1) if r > 0.25 else ("asf", 1)
        if r < 0.04:
            return ("conc", 0)  # poro
        return ("conc", 2) if n > 0.55 else ("conc", 1)
    return m


def floor_carpete_v(seed, base=("verde", 2), linha=("verde", 1), mancha=0.0):
    def m(k, L, A, z):
        i, j = int(L), int(A)
        if mancha and vnoise(L / 4, A / 4, seed, period=4) < mancha:
            return ("marrom", 0) if rnd(i, j, seed) < 0.6 else ("marrom", 1)
        if (i + j) % 6 == 0 or (i - j) % 6 == 0:
            return linha
        return base if rnd(i, j, seed + 1) > 0.08 else linha
    return m


def floor_corredor(k, L, A, z):
    """Carpete do corredor do motel: marrom em quadros de 8 com miolo âmbar apagado."""
    i, j = int(L), int(A)
    if i % 8 == 0 or j % 8 == 0:
        return ("marrom", 1)
    if abs(L % 8 - 4) + abs(A % 8 - 4) < 1.6:
        return ("ambar", 0)
    if vnoise(L / 4, A / 4, 731, period=4) < 0.18:
        return ("marrom", 1)  # gasto
    return ("marrom", 2) if rnd(i, j, 732) > 0.07 else ("marrom", 1)


def floor_tacos(k, L, A, z):
    """Tacos de madeira em espinha (recepção do motel)."""
    i, j = int(L), int(A)
    bx, by = i // 4, j // 8
    horiz = (bx + j // 4) % 2 == 0
    if (horiz and j % 4 == 0) or (not horiz and i % 4 == 0):
        return ("marrom", 0)
    r = rnd(bx, j // 4, 733)
    lvl = 2 + (r > 0.55)
    if rnd(i, j, 734) < 0.06:
        lvl -= 1
    return ("marrom", lvl)


# --- decalques de interior ---

def decal_int(seed, lx, ly, kind):
    """sujeira, manchas, papeis, cacos, roupas, lencol (grade carimbada por pixel)."""
    g = {}
    R = 2

    def put(x, y, col):
        if 0 <= x < lx and 0 <= y < ly:
            g[(int(x * R), int(y * R))] = col

    def rect(cx, cy, w, h, ang, colf):
        ca, sa = math.cos(ang), math.sin(ang)
        rr = int(max(w, h) * R) + 2
        for a in range(-rr, rr + 1):
            for b in range(-rr, rr + 1):
                x, y = cx + a / R, cy + b / R
                u = (x - cx) * ca + (y - cy) * sa
                v = -(x - cx) * sa + (y - cy) * ca
                if abs(u) <= w / 2 and abs(v) <= h / 2:
                    c = colf(u, v)
                    if c:
                        put(x, y, c)

    def borda(x, y):
        return ((x / lx - 0.5) ** 2 + (y / ly - 0.5) ** 2) * 4

    if kind == "sujeira":  # barro e pegadas
        for t in range(int(lx * ly / 6)):
            x, y = rnd(seed, t, 1) * lx, rnd(seed, t, 2) * ly
            if borda(x, y) > 0.5 + rnd(seed, t, 3) * 0.5:
                continue
            put(x, y, ("terra", 2) if rnd(seed, t, 4) < 0.6 else ("creme", 1))
        for t in range(5):  # pegadas em fila
            x, y = lx * 0.2 + t * lx * 0.14, ly * 0.3 + (t % 2) * 3 + t * ly * 0.08
            rect(x, y, 3.2, 1.6, 0.5, lambda u, v: ("terra", 1) if abs(u) < 1.3 or abs(u) > 1.5 else None)
    elif kind == "manchas":  # café, água, anéis de copo
        for t in range(3):
            cx, cy = lx * (0.25 + 0.25 * t), ly * (0.3 + 0.35 * rnd(seed, t, 5))
            r0 = 2.5 + rnd(seed, t, 6) * 3
            for a in range(int(-r0 * R * 2), int(r0 * R * 2) + 1):
                for b in range(int(-r0 * R * 2), int(r0 * R * 2) + 1):
                    x, y = cx + a / R, cy + b / R
                    d = math.hypot((x - cx), (y - cy) * 1.2) / r0 + (vnoise(x / 2, y / 2, seed + t) - 0.5) * 0.6
                    if d < 1:
                        put(x, y, ("terra", 0) if t == 1 else (("terra", 1) if d > 0.75 else ("creme", 0)))
        for t in range(2):  # anéis
            cx, cy = lx * (0.6 + 0.2 * t), ly * 0.7
            for s in range(40):
                ang = s / 40 * 6.28
                put(cx + math.cos(ang) * 1.6, cy + math.sin(ang) * 1.6, ("terra", 1))
    elif kind == "papeis":
        for t in range(6):
            cx, cy = 2.5 + rnd(seed, t, 1) * (lx - 5), 2.5 + rnd(seed, t, 2) * (ly - 5)
            ang = rnd(seed, t, 3) * 3.14
            amarelo = rnd(seed, t, 4) < 0.3

            def fol(u, v, t=t, amarelo=amarelo):
                if abs(v) < 1.6 and int((u + 3) * 2) % 2 == 0 and abs(u) < 2.2 and rnd(int(u * 4), t, 735) < 0.7:
                    return ("asf", 3)
                if amarelo:
                    return ("ambar", 2) if u + v < 1 else ("creme", 3)
                return ("branco", 2) if u + v < 1 else ("creme", 3)
            rect(cx, cy, 5.5, 4, ang, fol)
    elif kind == "cacos":
        for t in range(int(lx * ly / 10)):
            x, y = rnd(seed, t, 1) * lx, rnd(seed, t, 2) * ly
            if borda(x, y) > 0.35 + rnd(seed, t, 3) * 0.6:
                continue
            s = 0.6 + rnd(seed, t, 4) * 1.6
            ang = rnd(seed, t, 5) * 6.28
            for q in range(int(s * R * 3)):
                f = q / (s * R * 3)
                put(x + math.cos(ang) * f * s * 1.5, y + math.sin(ang) * f * s, ("vidro", 2) if f < 0.4 else ("vidro", 1))
            if rnd(seed, t, 6) < 0.3:
                put(x, y, ("branco", 2))  # brilho
    elif kind == "roupas":
        cores = [("azul", 1), ("creme", 2), ("verde", 3), ("azul", 0), ("marrom", 2), ("branco", 1)]
        for t in range(5):
            cx, cy = 3 + rnd(seed, t, 1) * (lx - 6), 3 + rnd(seed, t, 2) * (ly - 6)
            ang = rnd(seed, t, 3) * 3.14
            c = cores[t % len(cores)]
            dark = (c[0], max(0, c[1] - 1))
            if t % 3 == 0:  # camisa: corpo + mangas
                rect(cx, cy, 6, 5, ang, lambda u, v, c=c, d=dark: d if abs(v) < 0.5 else c)
                rect(cx + math.cos(ang + 1.57) * 3.5, cy + math.sin(ang + 1.57) * 3.5, 2.5, 6, ang, lambda u, v, c=c: c)
            elif t % 3 == 1:  # calça
                rect(cx, cy, 8, 2.2, ang, lambda u, v, c=c, d=dark: d if abs(v) < 0.3 and u > 0 else c)
                rect(cx + math.cos(ang + 0.4) * 3, cy + math.sin(ang + 0.4) * 3, 6, 2, ang + 0.4, lambda u, v, c=c: c)
            else:  # meia / pano
                rect(cx, cy, 3, 1.4, ang, lambda u, v, c=c: c)
    elif kind == "lencol":
        for a in range(int(lx * R)):
            for b in range(int(ly * R)):
                x, y = a / R, b / R
                d = borda(x, y) + (vnoise(x / 3, y / 3, seed) - 0.5) * 0.7
                if d < 0.75:
                    dobra = math.sin(x * 0.9 + y * 0.5 + vnoise(x / 4, y / 4, seed + 1) * 4)
                    put(x, y, ("conc", 3) if dobra > 0.75 else (("branco", 1) if dobra > 0.2 else ("branco", 2)))

    def m(k, L, A, z):
        return g.get((int(L * R), int(A * R)))
    return m


# --- lanchonete ---

def estofado(k, L, A, z, seam_l=None):
    """Estofado âmbar/marrom (cabine, cadeira, poltrona)."""
    r = rnd(int(L), int(A), int(z), 741)
    if k == "top":
        if r < 0.05:
            return ("marrom", 3)
        return ("ambar", 1) if r > 0.12 else ("ambar", 0)
    if z < 3:
        return ("marrom", 1)
    return ("ambar", 0) if r > 0.1 else ("marrom", 3)


def cabine_boxes(rasgada=False):
    """Cabine (booth) de 3 x 2: dois bancos estofados com encosto e mesa no meio; fundo na parede (A 4)."""
    a0, a1 = WALL_T + 0.5, 30

    def assento(k, L, A, z):
        if rasgada and k == "top" and (L - 6) ** 2 + ((A - 17) * 0.7) ** 2 < 8:
            return ("creme", 3) if rnd(int(L), int(A), 742) > 0.3 else ("creme", 2)  # espuma
        if k == "top" and int(A) % 6 == 0:
            return ("marrom", 3)  # costura
        return estofado(k, L, A, z)

    def base(k, L, A, z):
        return ("marrom", 1) if k != "top" else ("marrom", 2)

    def tampo(k, L, A, z):
        if k != "top":
            return ("conc", 4)  # friso cromado
        if (L - 24) ** 2 + (A - 12) ** 2 < 3:
            return ("branco", 2)  # xícara
        if 19 <= L < 21 and 22 <= A < 25:
            return ("ambar", 1)  # mostarda
        if 27 <= L < 29 and 22 <= A < 25:
            return ("conc", 3)  # porta-guardanapo
        if L < 18 or L >= 30 or A < a0 + 2 or A >= a1 - 1:
            return ("conc", 4)
        return ("creme", 3) if rnd(int(L), int(A), 743) > 0.08 else ("creme", 2)
    b = []
    for l0, l1, bl0, bl1 in ((1, 13, 1, 5), (35, 47, 43, 47)):
        b.append(Box(l0, a0, 0, l1, a1, 5, base))
        b.append(Box(l0, a0, 5, l1, a1, 12, assento))
        b.append(Box(bl0, a0, 12, bl1, a1, 32, estofado))
    b.append(Box(22, 14, 0, 26, 18, 19, ("conc", 2)))  # pé
    b.append(Box(17, a0, 19, 31, a1 - 1, 21, tampo))
    b.append(Box(23, 11, 21, 25, 13, 24, ("branco", 1)))  # xícara
    b.append(Box(19, 22, 21, 21, 24, 26, ("ambar", 1)))  # mostarda
    b.append(Box(27, 22, 21, 29, 25, 25, ("conc", 3)))
    return b


def cadeira_lanch_boxes(l0=4, a0=4, costas="a", z_ass=12):
    """Cadeira da lanchonete: pés cromados, assento e encosto de vinil âmbar. costas: 'a' (lado A 0) ou 'l'."""
    pe = ("conc", 3)
    b = [Box(l0, a0, 0, l0 + 1, a0 + 1, z_ass, pe), Box(l0 + 7, a0, 0, l0 + 8, a0 + 1, z_ass, pe),
         Box(l0, a0 + 7, 0, l0 + 1, a0 + 8, z_ass, pe), Box(l0 + 7, a0 + 7, 0, l0 + 8, a0 + 8, z_ass, pe),
         Box(l0, a0, z_ass, l0 + 8, a0 + 8, z_ass + 2, estofado)]
    if costas == "a":
        b.append(Box(l0, a0, z_ass + 2, l0 + 8, a0 + 1.5, z_ass + 14, estofado))
    elif costas == "l2":
        b.append(Box(l0 + 6.5, a0, z_ass + 2, l0 + 8, a0 + 8, z_ass + 14, estofado))
    else:
        b.append(Box(l0, a0, z_ass + 2, l0 + 1.5, a0 + 8, z_ass + 14, estofado))
    return b


def cadeira_tombada_boxes():
    """Cadeira da lanchonete caída de costas (encosto no chão)."""
    pe = ("conc", 3)
    return [Box(3, 4, 0, 17, 12, 1.5, estofado),  # encosto no chão
            Box(15, 4, 0, 17, 12, 9, estofado),  # assento em pé
            Box(17, 4, 1, 25, 5, 2, pe), Box(17, 11, 1, 25, 12, 2, pe),
            Box(17, 4, 7, 25, 5, 8, pe), Box(17, 11, 7, 25, 12, 8, pe)]


def mesa_cadeiras_boxes():
    """Mesa da lanchonete (2 x 2) com duas cadeiras, prato e xícara."""
    def tampo(k, L, A, z):
        if k != "top":
            return ("conc", 4)
        if (L - 13) ** 2 + (A - 16) ** 2 < 9:
            return ("branco", 2) if (L - 13) ** 2 + (A - 16) ** 2 > 3 else ("terra", 2)
        if (L - 19) ** 2 + (A - 13) ** 2 < 2.5:
            return ("terra", 0)  # café na xícara
        if L < 10 or A < 10 or L >= 22 or A >= 22:
            return ("conc", 4)
        return ("creme", 3) if rnd(int(L), int(A), 744) > 0.1 else ("creme", 2)
    b = [Box(13, 13, 0, 19, 19, 1, ("conc", 2)), Box(15, 15, 1, 17, 17, 19, ("conc", 2)),
         Box(9, 9, 19, 23, 23, 21, tampo), Box(18, 12, 21, 20, 14, 23, ("branco", 1))]
    b += cadeira_lanch_boxes(0, 12, "l")
    b += cadeira_lanch_boxes(24, 12, "l2")
    return b


def balcao_ponta_boxes():
    """Ponta do balcão (fecha o módulo em +L com tampo arredondado)."""
    def body(k, L, A, z):
        if z < 3:
            return ("asf", 1)
        if z >= Z_BALCAO - 5:
            return ("conc", 4)
        if k == "end":
            return ("azul", 1) if int(A) % 8 else ("azul", 0)
        if k == "side" and int(L) % 8 == 0:
            return ("azul", 0)
        return ("azul", 1)

    def tampo(k, L, A, z):
        if k == "top":
            return ("branco", 1) if rnd(int(L), int(A), 745) < 0.12 else ("branco", 2)
        return ("conc", 3)
    return [Box(0, 3, 0, 13, 13, Z_BALCAO - 3, body), Box(0, 2, Z_BALCAO - 3, 13, 14, Z_BALCAO, tampo),
            Box(13, 3, Z_BALCAO - 3, 14, 13, Z_BALCAO, tampo)]


def vitrine_tortas_boxes():
    """Vitrine (cúpula de vidro) com torta faltando fatias, sobre o balcão."""
    zb = Z_BALCAO
    vid = S(("vidro", 2), ("vidro", 2))

    def torta_top(L, A):
        ang = math.atan2(A - 8, L - 8)
        if -0.2 < ang < 1.0:
            return None
        d = math.hypot(L - 8, A - 8)
        if d > 3.2:
            return ("ambar", 1)  # borda
        return ("creme", 2) if int(L + A) % 3 else ("ambar", 2)

    def torta_side(k, L, A, z):
        if k == "top":
            return torta_top(L, A)
        return ("creme", 2) if z < zb + 3 else ("ambar", 1)
    b = [Box(2, 3, zb, 14, 13, zb + 1, ("conc", 3))]
    b += [x for x in cyl(8, 8, 4, zb + 1, zb + 5, torta_side)]
    for l, a in ((2.5, 3.5), (12.5, 3.5), (2.5, 11.5), (12.5, 11.5)):
        b.append(Box(l, a, zb + 1, l + 1, a + 1, zb + 11, vid))
    b.append(Box(2.5, 3.5, zb + 11, 13.5, 12.5, zb + 12,
                 lambda k, L, A, z: ("vidro", 2) if (L + A) % 5 < 1.2 or L < 3.5 or A < 4.5 else None))
    b.append(Box(7, 7, zb + 12, 9, 9, zb + 13, ("conc", 4)))
    return b


def maquina_cafe_boxes():
    """Máquina de café de balcão com jarra pela metade e jarra vazia."""
    zb = Z_BALCAO

    def corpo(k, L, A, z):
        if k == "top":
            return ("asf", 3)
        if k == "side" and zb + 12 <= z < zb + 14 and 5 <= L < 7:
            return ("ambar", 0)  # luz apagada
        return ("asf", 2) if int(L) % 5 else ("asf", 1)

    def jarra(cheia):
        def m(k, L, A, z):
            if k == "top":
                return ("escuro", 1)
            if z >= zb + 5:
                return ("asf", 1)  # tampa
            if cheia and z < zb + 3:
                return ("terra", 0)
            return ("vidro", 2) if L < 6.5 or (L > 11 and L < 12.5) else ("vidro", 1)
        return m
    return [Box(4, 3, zb, 13, 7, zb + 16, corpo), Box(4, 7, zb + 12, 13, 12, zb + 16, corpo),
            Box(4, 7, zb, 13, 12, zb + 1, ("asf", 2)),
            Box(5, 8, zb + 1, 8, 11, zb + 6, jarra(True)), Box(9.5, 8, zb + 1, 12.5, 11, zb + 6, jarra(False))]


def jukebox_boxes():
    """Jukebox apagada: arco de luzes âmbar, vitrine dos discos, alto-falante."""
    def m(k, L, A, z):
        i, zi = int(L), int(z)
        if k == "top":
            return ("ambar", 0) if i % 3 == 0 else ("marrom", 2)
        if k == "end":
            return ("marrom", 1) if zi % 6 else ("ambar", 0)
        if L < 4 or L >= 12:
            return ("ambar", 1) if zi % 4 < 2 else ("laranja", 1)  # pilares de luz (apagados)
        if z < 4:
            return ("marrom", 1)
        if z < 16:
            return ("escuro", 1) if zi % 2 == 0 else ("marrom", 1)  # grade do alto-falante
        if z < 18:
            return ("conc", 4)
        if z < 30:
            if (L - 8) ** 2 + (z - 24) ** 2 < 12:
                return ("escuro", 0) if (L - 8) ** 2 + (z - 24) ** 2 > 1 else ("ambar", 1)  # disco
            return ("vidro", 1) if (L + z) % 6 > 1 else ("vidro", 2)
        return ("ambar", 0) if zi % 3 else ("creme", 2)
    b = [Box(2, 5, 0, 14, 13, 34, m), Box(3, 5, 34, 13, 13, 39, m), Box(5, 5, 39, 11, 13, 42, m)]
    return b


def menu_parede_boxes(orient):
    """Quadro do cardápio na parede (3 células, preso na parede, elevação 34)."""
    n = 48
    itens = [("CAFÉ", "2"), ("TORTA", "3"), ("OVOS", "4")]

    def board(k, L, A, z):
        u = L if orient == "x" else n - L
        if k != "side":
            return ("marrom", 2)
        if u < 3 or u >= n - 3 or z < 36 or z >= 69:
            return ("marrom", 2) if int(u + z) % 5 else ("marrom", 1)  # moldura
        if text_on_pt("CARDÁPIO", u - (n / 2 - text_width("CARDÁPIO") / 2), 65 - z):
            return ("creme", 3)
        if 58 <= z < 59 and 8 <= u < n - 8:
            return ("creme", 1)
        for t, (nome, preco) in enumerate(itens):
            top = 55 - t * 7
            if text_on_pt(nome, u - 5, top - z):
                return ("branco", 1)
            if text_on(preco, u - (n - 9), top - z):
                return ("ambar", 2)
            if int(z) == top - 4 and 5 + text_width(nome) + 2 <= u < n - 11 and int(u) % 2 == 0:
                return ("creme", 0)  # pontilhado
        return ("escuro", 1) if rnd(int(u), int(z), 746) > 0.05 else ("asf", 2)  # lousa
    return [Box(2, WALL_T, 34, n - 2, WALL_T + 1.5, 71, board)]


# cozinha
def inox(k, L, A, z, lvl=3):
    if k == "top":
        return ("branco", 1) if rnd(int(L), int(A), 751) > 0.1 else ("conc", 3)
    return ("conc", lvl) if int(L) % 6 else ("conc", lvl - 1)


def bancada_inox_boxes():
    """Bancada de inox (módulo de 1 célula) com prateleira de baixo e panela."""
    zt = Z_COZINHA
    b = [Box(0, WALL_T + 1, zt - 2, 16, 15, zt, inox),
         Box(0.5, WALL_T + 1.5, 0, 1.5, WALL_T + 2.5, zt - 2, ("conc", 2)),
         Box(0.5, 13.5, 0, 1.5, 14.5, zt - 2, ("conc", 2)),
         Box(14.5, WALL_T + 1.5, 0, 15.5, WALL_T + 2.5, zt - 2, ("conc", 2)),
         Box(14.5, 13.5, 0, 15.5, 14.5, zt - 2, ("conc", 2)),
         Box(0.5, WALL_T + 1.5, 4, 15.5, 14.5, 5, ("conc", 2))]
    b += cyl(8, 10, 3.5, 5, 10, cyl_mat("conc", 2, 8, 3.5, top=("escuro", 1)))  # panela
    return b


def pia_cozinha_boxes():
    """Pia de inox de 2 cubas (2 x 1) com pratos sujos empilhados e torneira."""
    zt = Z_COZINHA

    def tampo(k, L, A, z):
        if k != "top":
            return inox(k, L, A, z)
        for c0 in (3, 17):
            if c0 <= L < c0 + 12 and 6 <= A < 13:
                if c0 + 1 <= L < c0 + 11 and 7 <= A < 12:
                    if c0 == 3 and rnd(int(L * 2), int(A * 2), 752) < 0.7:
                        return ("branco", 2) if int(L + A) % 3 else ("terra", 2)  # pratos sujos
                    return ("asf", 3) if (L - c0 - 6) ** 2 + (A - 9.5) ** 2 > 1 else ("escuro", 1)
                return ("conc", 3)
        return inox(k, L, A, z)
    b = [Box(0, WALL_T + 1, 0, 32, 15, zt - 2, lambda k, L, A, z: ("conc", 2) if k == "side" and (int(L) % 16 in (0, 15) or z < 3) else inox(k, L, A, z, 3)),
         Box(0, WALL_T + 1, zt - 2, 32, 15, zt, tampo),
         Box(15, WALL_T + 1, zt, 17, WALL_T + 3, zt + 9, ("conc", 3)),  # torneira
         Box(15, WALL_T + 3, zt + 7, 17, WALL_T + 7, zt + 9, ("conc", 3))]
    for t in range(4):  # pilha de pratos
        b.append(Box(5 + t * 0.3, 7, zt + t, 12 + t * 0.3, 12, zt + t + 1,
                     lambda k, L, A, z: ("branco", 2) if k == "top" and rnd(int(L), int(A), 753) > 0.2 else ("terra", 2) if k == "top" else ("branco", 1)))
    return b


def fogao_boxes():
    """Fogão industrial de 4 bocas com forno, painel de trás e panela."""
    zt = Z_COZINHA

    def corpo(k, L, A, z):
        if k == "top":
            for cl, ca in ((5, 8), (11, 8), (5, 13), (11, 13)):
                d = (L - cl) ** 2 + (A - ca) ** 2
                if d < 5:
                    return ("escuro", 1) if d > 1.5 else ("asf", 2)
            return ("escuro", 0) if int(L) % 3 == 0 else ("asf", 1)  # grelha
        if k == "side":
            if 3 <= L < 13 and 5 <= z < 16:
                if L < 4 or L >= 12 or z < 6 or z >= 15:
                    return ("conc", 3)
                return ("vidro", 0) if z < 12 else ("asf", 1)  # porta do forno
            if 17 <= z < 18 and 3 <= L < 13:
                return ("conc", 4)  # puxador
            if 19 <= z < 21 and int(L) % 3 == 1:
                return ("escuro", 1)  # botões
        return inox(k, L, A, z, 2)
    b = [Box(1, WALL_T + 1, 0, 15, 15.5, zt, corpo), Box(1, WALL_T, zt, 15, WALL_T + 1.5, zt + 8, inox)]
    b += cyl(11, 13, 3, zt, zt + 5, cyl_mat("conc", 2, 11, 3, top=("asf", 2)))
    return b


def chapa_boxes():
    """Chapa de lanches (2 x 1) com gordura, espátula e bandeja de gordura."""
    zt = Z_COZINHA

    def placa(k, L, A, z):
        if k != "top":
            return ("conc", 2)
        n = vnoise(L / 3, A / 3, 754)
        if 20 <= L < 28 and 9 <= A < 10:
            return ("conc", 4)  # espátula
        if 28 <= L < 31 and 8.5 <= A < 10.5:
            return ("marrom", 1)
        if n < 0.3:
            return ("terra", 0)  # gordura queimada
        return ("escuro", 1) if rnd(int(L), int(A), 755) > 0.3 else ("asf", 1)
    return [Box(1, WALL_T + 1, 0, 31, 15, zt - 2, lambda k, L, A, z: ("asf", 2) if k == "side" and 4 <= z < 7 else inox(k, L, A, z, 2)),
            Box(1, WALL_T + 1, zt - 2, 31, 15, zt, placa),
            Box(1, WALL_T, zt, 31, WALL_T + 1.5, zt + 6, inox),
            Box(1, 15, zt - 6, 31, 16, zt - 4, ("terra", 0))]


def fritadeira_boxes():
    """Fritadeira de 2 cubas com óleo velho e cestos levantados."""
    zt = Z_COZINHA

    def corpo(k, L, A, z):
        if k == "top":
            for c0 in (2, 9):
                if c0 <= L < c0 + 5 and 6 <= A < 14:
                    return ("ambar", 0) if rnd(int(L), int(A), 756) > 0.2 else ("terra", 1)  # óleo
            return inox(k, L, A, z)
        if k == "side" and 12 <= z < 14 and 6 <= L < 10:
            return ("escuro", 1)
        return inox(k, L, A, z, 2)
    b = [Box(1, WALL_T + 1, 0, 15, 15, zt, corpo), Box(1, WALL_T, zt, 15, WALL_T + 1.5, zt + 10, inox)]
    for c0 in (2.5, 9.5):  # cestos pendurados
        b.append(Box(c0, WALL_T + 1.5, zt + 2, c0 + 4, WALL_T + 6, zt + 6,
                     lambda k, L, A, z: ("conc", 3) if (int(L * 2) + int(z * 2)) % 2 else None))
        b.append(Box(c0 + 1.5, WALL_T + 6, zt + 4, c0 + 2.5, WALL_T + 10, zt + 5, ("escuro", 1)))
    return b


def geladeira_boxes():
    """Geladeira comercial de inox de 2 portas (2 x 1), bilhete preso numa porta."""
    def m(k, L, A, z):
        if k == "top":
            return ("conc", 3) if rnd(int(L), int(A), 757) > 0.2 else ("creme", 1)  # poeira
        if k == "side":
            if 15.5 <= L < 16.5:
                return ("conc", 1)  # junta das portas
            if (12 <= L < 13 or 19 <= L < 20) and 26 <= z < 40:
                return ("conc", 4)  # puxadores
            if z < 5:
                return ("asf", 2) if int(L) % 2 else ("conc", 1)  # grade
            if 5 <= L < 10 and 40 <= z < 46:
                return ("branco", 2) if not (int(z) % 2 == 0 and 6 <= L < 9) else ("asf", 3)  # bilhete
            if 6.5 <= L < 7.5 and 46 <= z < 47:
                return ("ambar", 1)  # ímã
        return inox(k, L, A, z, 3 if k == "side" else 2)
    return [Box(1, WALL_T + 0.5, 0, 31, 15, 56, m)]


def prateleira_cozinha_boxes():
    """Estante de aço (2 x 1) com panelas, latas, caixas e pilha de pratos."""
    b = []
    for l in (1, 30):
        for a in (WALL_T + 0.5, 13):
            b.append(Box(l, a, 0, l + 1, a + 1, 54, ("conc", 2)))
    for zs in (3, 18, 33, 48):
        b.append(Box(1, WALL_T + 0.5, zs, 31, 14, zs + 1, S(("conc", 3), ("conc", 2))))
    lata = lambda cl, cor: cyl_mat(cor, 1, cl, 2, top=("conc", 3), bands=(), rust=0.05, seed=758)
    for t, cl in enumerate((4, 8.5, 13)):
        b += cyl(cl, 9, 2, 19, 25, lata(cl, ("azul", "ambar", "verde")[t]))
    b += cyl(22, 9, 4, 4, 10, cyl_mat("conc", 2, 22, 4, top=("escuro", 1)))  # panelão
    b.append(Box(3, 6, 34, 14, 13, 42, S(("creme", 2), ("creme", 1))))  # caixa
    for t in range(5):
        b.append(Box(19, 6, 34 + t, 28, 13, 35 + t, S(("branco", 2), ("branco", 1))))  # pratos
    b.append(Box(18, 6, 19, 28, 13, 27, S(("creme", 3), ("creme", 2))))  # saco de farinha
    b.append(Box(4, 6, 49, 12, 12, 53, S(("asf", 3), ("asf", 2))))  # assadeiras
    return b


def pratos_sujos_boxes(zb=Z_COZINHA):
    """Pilha de pratos sujos, xícara caída e talheres (sobre a bancada de inox)."""
    sujo = lambda k, L, A, z: (("terra", 2) if rnd(int(L), int(A), 759) < 0.35 else ("branco", 2)) if k == "top" else ("branco", 1)
    b = []
    for t in range(5):
        o = (t % 2) * 0.6
        b.append(Box(4 + o, 6, zb + t, 11 + o, 13, zb + t + 1, sujo))
    b += cyl_h(11, 14, 6, zb + 1.5, 1.5, S(("branco", 2), ("branco", 1)))  # xícara deitada
    b.append(Box(2, 13.5, zb, 9, 14.5, zb + 0.5, ("conc", 3)))  # garfo
    return b


# banheiros
def vaso_boxes():
    """Vaso sanitário com caixa acoplada (encostado na parede de trás)."""
    lou = lambda lvl: (lambda k, L, A, z: ("branco", lvl + 1 if k == "top" else lvl))

    def bacia_top(L, A):
        d = ((L - 8) / 3.5) ** 2 + ((A - 11) / 4) ** 2
        if d < 0.45:
            return ("vidro", 1) if d > 0.15 else ("vidro", 0)  # água
        if d < 1:
            return ("branco", 2) if d < 0.75 else ("conc", 3)  # assento
        return ("branco", 2)
    b = [Box(4, WALL_T + 0.5, 0, 12, WALL_T + 5, 22, lou(1)),  # caixa
         Box(3.5, WALL_T + 0.3, 22, 12.5, WALL_T + 5.2, 23, lou(1)),
         Box(10, WALL_T + 5, 19, 11, WALL_T + 6, 20, ("conc", 4))]  # alavanca
    b += cyl(8, 11, 2.5, 0, 6, cyl_mat("branco", 1, 8, 2.5))
    b += cyl(8, 11.5, 4, 6, 11, cyl_mat("branco", 1, 8, 4, top=bacia_top))
    return b


def pia_banheiro_boxes():
    """Pia de coluna com torneira e sabonete."""
    def cuba(k, L, A, z):
        if k != "top":
            return ("branco", 1)
        d = ((L - 8) / 4.5) ** 2 + ((A - 9) / 2.6) ** 2
        if d < 1:
            return ("conc", 3) if d > 0.2 else ("asf", 2)
        if 2.5 <= L < 4.5 and 6 <= A < 8:
            return ("verde", 4)  # sabonete
        return ("branco", 2)
    return [Box(6, WALL_T + 2, 0, 10, WALL_T + 6, 17, lambda k, L, A, z: ("branco", 2 if k == "top" else 1)),
            Box(2, WALL_T + 0.5, 17, 14, 13, 22, cuba),
            Box(7, WALL_T + 0.5, 22, 9, WALL_T + 2, 26, ("conc", 3)),
            Box(7.5, WALL_T + 2, 24.5, 8.5, WALL_T + 4, 25.5, ("conc", 3))]


def espelho_boxes(quebrado=False):
    """Espelho de parede (elevação 30); quebrado: trincas radiais."""
    def m(k, L, A, z):
        if k != "side":
            return ("conc", 3)
        if L < 4 or L >= 12 or z < 31 or z >= 49:
            return ("conc", 3)  # moldura
        if quebrado:
            d = math.hypot(L - 9, (z - 42) * 0.8)
            ang = math.atan2(z - 42, L - 9)
            if d < 1.2:
                return ("escuro", 1)
            if abs((ang * 7 / 6.28) % 1.0 - 0.5) < 0.07 or abs(d - 4) < 0.35:
                return ("branco", 2)
        if (L * 2 + (49 - z)) % 13 < 1.6:
            return ("branco", 2)  # reflexo
        return ("vidro", 2) if z > 40 else ("vidro", 1)
    return [Box(3, WALL_T, 30, 13, WALL_T + 1, 50, m)]


# depósito
def papelao(seed, fita=True):
    def m(k, L, A, z):
        r = rnd(int(L), int(A), int(z), seed)
        if fita and k == "top" and (abs(A - 8) < 0.6):
            return ("creme", 3)
        if r < 0.06:
            return ("terra", 2)
        return ("creme", 2) if k == "top" else ("creme", 1)
    return m


def caixas_pilha_boxes():
    """Pilha de caixas de papelão (3 caixas)."""
    def rotulo(k, L, A, z):
        if k == "side" and 5 <= L < 10 and 5 <= z < 8:
            return ("branco", 2) if int(L + z) % 3 else ("asf", 3)
        return papelao(761)(k, L, A, z)
    return [Box(1, 2, 0, 15, 14, 11, rotulo), Box(2, 3, 11, 14, 13, 21, papelao(762)),
            Box(4, 4, 21, 12, 12, 28, papelao(763))]


def sacos_boxes():
    """Sacos de farinha/batata empilhados, um furado com farinha no chão."""
    def saco(seed, cor):
        def m(k, L, A, z):
            r = rnd(int(L), int(A), int(z), seed)
            if k == "side" and 3 <= z < 5 and 4 <= L < 12:
                return ("azul", 1)  # faixa impressa
            if r < 0.07:
                return (cor[0], max(0, cor[1] - 1))
            return (cor[0], cor[1] + (1 if k == "top" else 0))
        return m
    b = [Box(1, 3, 0, 15, 10, 6, saco(771, ("creme", 2))), Box(2, 3.5, 6, 14, 9.5, 8, saco(771, ("creme", 2))),
         Box(2, 9, 0, 14, 15, 5, saco(772, ("terra", 2))), Box(3, 9.5, 5, 13, 14.5, 7, saco(772, ("terra", 2))),
         Box(3, 4, 8, 13, 10, 12, saco(773, ("creme", 2)))]
    b.append(Box(12, 11, 0, 16, 16, 0.4, lambda k, L, A, z: ("branco", 2) if rnd(int(L * 2), int(A * 2), 774) < 0.6 else None))
    return b


def vassoura_boxes():
    """Vassoura encostada na parede (cerdas no chão, cabo inclinado até a parede)."""
    b = [Box(2, WALL_T + 5, 0, 10, WALL_T + 8, 5, lambda k, L, A, z: ("ambar", 1) if int(L * 2) % 2 else ("ambar", 0)),
         Box(2, WALL_T + 5, 5, 10, WALL_T + 8, 7, ("marrom", 2))]
    n = 16
    for t in range(n):
        a = WALL_T + 6 - t * 5.0 / n
        b.append(Box(5.5, a, 7 + t * 2.2, 6.5, a + 1, 9.4 + t * 2.2, ("verde", 3)))
    return b


def esfregao_balde_boxes():
    """Balde amarelo com água suja e esfregão (rodo de pano)."""
    def agua(L, A):
        return ("terra", 1) if rnd(int(L), int(A), 775) < 0.3 else ("vidro", 0)
    b = cyl(7, 9, 4.5, 0, 10, cyl_mat("ambar", 1, 7, 4.5, top=agua, bands=(8,), band=("ambar", 2)))
    b.append(Box(6.5, 8.5, 6, 7.5, 9.5, 40, ("marrom", 2)))  # cabo
    b.append(Box(4, 7, 9, 10, 11, 12, lambda k, L, A, z: ("creme", 1) if int(L) % 2 else ("creme", 0)))  # pano
    b.append(Box(11.5, 5, 10, 12.5, 13, 11, ("escuro", 1)))  # alça
    return b


def freezer_deposito_boxes(orient):
    """Freezer horizontal branco (2 x 1), tampa fechada, ferrugem e adesivo."""
    def m(k, L, A, z):
        u = L if orient == "x" else 32 - L
        if k == "top":
            if 14.5 <= A < 15:
                return ("conc", 2)
            return ("branco", 2) if rnd(int(L), int(A), 776) > 0.06 else ("branco", 1)
        if k == "side":
            if 20 <= z < 21:
                return ("conc", 2)  # junta da tampa
            if 13 <= u < 19 and 17 <= z < 19:
                return ("asf", 2)  # puxador
            if z < 3:
                return ("asf", 2)
            if 4 <= u < 9 and 8 <= z < 13:
                return ("azul", 1) if int(z) != 10 else ("branco", 2)  # adesivo
            if z < 8 and rnd(int(L), int(z), 777) < 0.12:
                return ("terra", 2)  # ferrugem
        return ("branco", 1) if k == "side" else ("conc", 3)
    return [Box(1, WALL_T + 0.5, 0, 31, 15, 24, m)]


# --- motel ---

def quadro_chaves_boxes():
    """Quadro de chaves da recepção (2 x 4 ganchos; faltam as chaves 2 e 6). Elevação 30."""
    def board(k, L, A, z):
        if k != "side":
            return ("marrom", 2)
        if L < 3 or L >= 13 or z < 31 or z >= 49:
            return ("marrom", 1)
        return ("marrom", 3) if rnd(int(L), int(z), 781) > 0.1 else ("marrom", 2)
    b = [Box(2, WALL_T, 30, 14, WALL_T + 1, 50, board)]
    n = 0
    for zr in (44, 36):
        for l in (4, 6.5, 9, 11.5):
            n += 1
            b.append(Box(l, WALL_T + 1, zr, l + 1, WALL_T + 2, zr + 1, ("conc", 3)))
            if n in (2, 6):
                continue
            b.append(Box(l, WALL_T + 1.5, zr - 3, l + 1, WALL_T + 2, zr, ("ambar", 2)))  # chave
            cor = ("verde", 4) if n % 2 else ("azul", 2)
            b.append(Box(l - 0.3, WALL_T + 1.5, zr - 6, l + 1.3, WALL_T + 2.3, zr - 3, S(cor, cor)))  # chaveiro
    return b


def campainha_boxes():
    zr = Z_RECEPCAO
    b = [Box(5, 5, zr, 11, 11, zr + 1, S(("marrom", 2), ("marrom", 1)))]
    b += cyl(8, 8, 2.5, zr + 1, zr + 3, cyl_mat("conc", 3, 8, 2.5, top=("branco", 2)))
    b.append(Box(7.5, 7.5, zr + 3, 8.5, 8.5, zr + 4, ("conc", 4)))
    return b


def poltrona_boxes():
    """Poltrona de espera da recepção, estofado gasto com rasgo."""
    def ass(k, L, A, z):
        if k == "top" and (L - 9) ** 2 + (A - 10) ** 2 < 3:
            return ("creme", 3)
        return estofado(k, L, A, z)
    pe = ("marrom", 0)
    return [Box(3, WALL_T + 1, 0, 4, WALL_T + 2, 3, pe), Box(12, WALL_T + 1, 0, 13, WALL_T + 2, 3, pe),
            Box(3, 14, 0, 4, 15, 3, pe), Box(12, 14, 0, 13, 15, 3, pe),
            Box(2, WALL_T + 1, 3, 14, 15, 11, ass),
            Box(2, WALL_T + 1, 11, 14, WALL_T + 4, 27, estofado),
            Box(1, WALL_T + 1, 3, 3, 15, 17, estofado), Box(13, WALL_T + 1, 3, 15, 15, 17, estofado)]


def vaso_planta_boxes():
    """Vaso com planta murcha (folhas caídas e secas)."""
    b = cyl(8, 9, 4, 0, 10, cyl_mat("terra", 2, 8, 4, top=("terra", 0), bands=(8,), band=("terra", 3)))
    folhas = [(8, 9, 10, 22, 0), (5, 8, 14, 26, 1), (11, 10, 13, 24, 2), (7, 12, 12, 19, 3), (10, 6, 15, 28, 4)]
    for l, a, z0, z1, t in folhas:
        b.append(Box(l, a, z0 - 4, l + 0.8, a + 0.8, z1, ("verde", 2)))
        seca = t % 2 == 1
        cor = (("ambar", 0), ("terra", 2)) if seca else (("verde", 4), ("verde", 3))
        dl = (-3 if t % 2 else 3)
        b.append(Box(min(l, l + dl), a - 1, z1 - 2, max(l + 0.8, l + dl), a + 1.5, z1 - 1, S(cor[0], cor[1])))
    b.append(Box(10, 12, 0, 13, 14, 0.4, ("ambar", 0)))  # folha caída
    return b


def folhetos_boxes():
    """Expositor de folhetos turísticos sobre o balcão da recepção."""
    zr = Z_RECEPCAO
    b = [Box(4, 5, zr, 12, 11, zr + 1, ("conc", 2))]
    cores = [("azul", 2), ("verde", 4), ("ambar", 1)]
    for t in range(3):
        a = 5 + t * 2
        cor = cores[t]
        b.append(Box(4.5, a, zr + 1, 11.5, a + 1, zr + 9 - t * 2,
                     lambda k, L, A, z, cor=cor: ("branco", 2) if (k == "side" and int(z) % 2 == 0 and 5.5 <= L < 10.5) else cor))
    return b


def luminaria_parede_boxes():
    """Arandela do corredor (apagada). Elevação 44."""
    return [Box(6, WALL_T, 44, 10, WALL_T + 1, 52, ("ambar", 0)),
            Box(7.5, WALL_T + 1, 46, 8.5, WALL_T + 3, 47, ("ambar", 0)),
            Box(5.5, WALL_T + 1.5, 46, 10.5, WALL_T + 5, 53, lambda k, L, A, z: ("creme", 3) if k == "top" else (("creme", 2) if z > 48 else ("creme", 1)))]


def extintor_boxes():
    """Extintor no suporte da parede (laranja apagado, sem vermelho) com placa. Elevação 10."""
    corpo = cyl_mat("laranja", 1, 8, 2.5, top=("laranja", 2), bands=(24,), band=("branco", 1))
    b = cyl(8, WALL_T + 3, 2.5, 10, 28, corpo)
    b += [Box(7, WALL_T + 2, 28, 9, WALL_T + 4, 31, ("escuro", 1)),
          Box(9, WALL_T + 3, 29, 12, WALL_T + 4, 30, ("escuro", 1)),  # gatilho
          Box(10.5, WALL_T + 4, 14, 11.5, WALL_T + 5, 29, ("escuro", 1)),  # mangueira
          Box(6, WALL_T, 18, 10, WALL_T + 0.5, 20, ("conc", 2)),  # suporte
          Box(5, WALL_T, 36, 11, WALL_T + 0.5, 44, lambda k, L, A, z: ("laranja", 1) if abs(L - 8) < (z - 36) * 0.4 else ("branco", 2))]
    return b


def maquina_gelo_boxes(orient):
    """Máquina de gelo do corredor (2 x 1) com GELO no painel."""
    def m(k, L, A, z):
        u = L if orient == "x" else 32 - L
        if k == "top":
            return ("conc", 3) if rnd(int(L), int(A), 782) > 0.15 else ("creme", 2)
        if k == "side":
            if 40 <= z < 47 and 6 <= u < 26:
                if label_on("GELO", L, z, 16, 45, orient):
                    return ("azul", 1)
                return ("branco", 2)
            if 4 <= u < 28 and 10 <= z < 34:
                if u < 5 or u >= 27 or z < 11 or z >= 33:
                    return ("conc", 2)
                if 12 <= u < 20 and 29 <= z < 31:
                    return ("conc", 4)  # puxador
                return ("conc", 3)  # porta do depósito
            if z < 4:
                return ("asf", 2) if int(L) % 2 else ("conc", 1)
            if z < 10 and rnd(int(L), int(z), 783) < 0.15:
                return ("terra", 2)
        return ("branco", 1) if k == "side" else ("conc", 3)
    return [Box(1, WALL_T + 0.5, 0, 31, 15, 52, m)]


def colcha(base, linha, seed, desfeita=False):
    def m(k, L, A, z):
        i, j = int(L), int(A)
        if k == "top":
            if desfeita and vnoise(L / 4, A / 3, seed) < 0.35:
                return (linha[0], max(0, linha[1] - 1))
            if (i + j) % 8 == 0 or (i - j) % 8 == 0:
                return linha
            return base if rnd(i, j, seed) > 0.06 else linha
        return (base[0], max(0, base[1] - 1)) if int(z) % 3 else linha
    return m


def lencol(k, L, A, z):
    if k == "top":
        return ("branco", 1) if rnd(int(L), int(A), 784) < 0.15 else ("branco", 2)
    return ("branco", 1)


def cabeceira(k, L, A, z):
    if k == "top":
        return ("marrom", 3)
    return ("marrom", 1) if int(A) % 8 == 0 or int(z) % 8 == 0 else ("marrom", 2)


def cama_v_boxes(na=2, cor=("verde", 3), linha=("verde", 2), desfeita=False, seed=785):
    """Cama (3 x na células): estrado, colchão, colcha, travesseiros e cabeceira em L 0."""
    A1 = na * 16
    b = [Box(0, 1, 0, 48, A1 - 1, 7, lambda k, L, A, z: ("marrom", 3 if k == "top" else 2)),
         Box(0, 0, 0, 3, A1, 28 if na > 2 else 26, cabeceira)]
    if not desfeita:
        b.append(Box(3, 2, 7, 47, A1 - 2, 12, lencol))
        b.append(Box(16, 1.5, 7, 47.5, A1 - 1.5, 13, colcha(cor, linha, seed)))
        ntr = 2 if na > 2 else 1
        for t in range(ntr):
            a0 = 4 + t * (A1 - 8) / ntr
            b.append(Box(4, a0 + 1, 12, 14, a0 + (A1 - 8) / ntr - 1, 16, lencol))
        return b
    # desfeita: lençol amassado, colcha embolada no pé, um travesseiro torto, outro no chão
    b.append(Box(3, 2, 7, 47, A1 - 2, 12, lencol))
    for t in range(9):
        l0 = 6 + rnd(seed, t, 1) * 34
        a0 = 3 + rnd(seed, t, 2) * (A1 - 12)
        b.append(Box(l0, a0, 12, l0 + 4 + rnd(seed, t, 3) * 6, a0 + 2 + rnd(seed, t, 4) * 4, 12.5 + rnd(seed, t, 5) * 1.5, lencol))
    b.append(Box(36, 1, 7, 47.5, A1 - 1, 16, colcha(cor, linha, seed, True)))
    b.append(Box(39, 3, 16, 46, A1 - 5, 18, colcha(cor, linha, seed + 1, True)))
    b.append(Box(4, 4, 12, 13, 13, 16, lencol))
    return b


def criado_mudo_abajur_boxes():
    """Criado-mudo com abajur (apagado) e gaveta entreaberta."""
    def m(k, L, A, z):
        if k == "top":
            return ("marrom", 3)
        if int(z) in (6, 12):
            return ("marrom", 1)
        if k == "side" and 9 <= z < 10 and 7 <= L < 9:
            return ("ambar", 1)
        return ("marrom", 2)
    b = [Box(2, WALL_T + 0.5, 0, 14, 14, 18, m), Box(3, 14, 7, 13, 15.5, 12, S(("marrom", 0), ("marrom", 2)))]
    b += cyl(8, 9, 1.8, 18, 21, cyl_mat("ambar", 0, 8, 1.8))
    b.append(Box(7.5, 8.5, 21, 8.5, 9.5, 27, ("ambar", 0)))
    for t in range(6):
        r = 4.5 - t * 0.35
        b += cyl(8, 9, r, 26 + t, 27 + t, cyl_mat("creme", 2, 8, r, top=("creme", 3)))
    return b


def comoda_boxes(aberta=False):
    """Cômoda de 2 x 1 com 3 fileiras de gavetas; aberta: gaveta puxada com roupas penduradas."""
    def m(k, L, A, z):
        if k == "top":
            return ("marrom", 3) if rnd(int(L), int(A), 786) > 0.08 else ("creme", 0)
        if k == "side":
            if int(z) in (3, 12, 21) or 15.5 <= L < 16.5:
                return ("marrom", 0)
            if int(z) in (7, 16, 25) and (int(L) in (7, 8, 23, 24)):
                return ("ambar", 1)  # puxadores
        return ("marrom", 2) if rnd(int(L), int(z), 787) > 0.1 else ("marrom", 1)
    b = [Box(1, WALL_T + 0.5, 0, 31, 14, Z_COMODA, m)]
    if aberta:
        b.append(Box(17, 14, 13, 30, 20 - 4, 20, S(("marrom", 0), ("marrom", 2))))
        b.append(Box(17.5, 14, 20, 21, 15.5, 21, ("azul", 1)))
        b.append(Box(19, 15.5, 6, 21.5, 16, 20, S(("azul", 1), ("azul", 0))))  # manga pendurada
        b.append(Box(24, 15.5, 10, 26, 16, 20, S(("creme", 2), ("creme", 1))))
        b.append(Box(2, 14, 22, 14, 16, 29, S(("marrom", 0), ("marrom", 2))))  # gaveta de cima entreaberta
    return b


def tv_tubo_boxes():
    """TV de tubo de madeira com antena, sobre a cômoda (elevação 30). Tela para +A."""
    zc = Z_COMODA

    def gab(k, L, A, z):
        if k == "side":
            if 3 <= L < 11 and zc + 2 <= z < zc + 11:
                d = ((L - 7) / 4) ** 2 + ((z - zc - 6.5) / 4.5) ** 2
                if d > 0.95:
                    return ("asf", 1)
                if 0.45 < d < 0.6 and L < 7 and z > zc + 6:
                    return ("vidro", 2)  # reflexo curvo
                return ("vidro", 0) if d > 0.2 else ("vidro", 1)
            if 12 <= L < 13 and int(z) in (zc + 8, zc + 5):
                return ("conc", 3)  # botões
        if k == "top":
            return ("marrom", 3)
        return ("marrom", 2) if rnd(int(L), int(z), 788) > 0.1 else ("marrom", 1)
    b = [Box(2, 6, zc, 14, 15, zc + 13, gab), Box(4, 4, zc + 2, 12, 6, zc + 11, ("asf", 2))]
    for t in range(6):
        b.append(Box(7 - t * 0.9, 9, zc + 13 + t * 2, 8 - t * 0.9, 10, zc + 15 + t * 2, ("conc", 3)))
        b.append(Box(8 + t * 0.9, 9, zc + 13 + t * 2, 9 + t * 0.9, 10, zc + 15 + t * 2, ("conc", 3)))
    return b


def cadeira_madeira_boxes():
    """Cadeira de madeira simples (quarto e casa de manutenção)."""
    w = lambda k, L, A, z: wood(k, L, A, z, 2)
    b = []
    for l, a in ((4, 4), (11, 4), (4, 11), (11, 11)):
        b.append(Box(l, a, 0, l + 1, a + 1, 11, w))
    b.append(Box(4, 4, 11, 12, 12, 13, lambda k, L, A, z: wood(k, L, A, z, 2)))
    b.append(Box(4, 4, 13, 5, 5, 28, w))
    b.append(Box(11, 4, 13, 12, 5, 28, w))
    b.append(Box(4, 4, 22, 12, 5, 27, w))
    b.append(Box(4, 4, 16, 12, 5, 18, w))
    return b


def cortina_boxes():
    """Cortinas mostarda abertas nos lados da janela do motel, com varão. Elevação 18."""
    def pano(k, L, A, z):
        if k == "top":
            return ("ambar", 1)
        f = int(L * 1.5) % 3
        return ("ambar", 0) if f == 0 else (("creme", 1) if f == 1 else ("ambar", 0) if z < 24 else ("creme", 0))
    return [Box(0.5, WALL_T, 18, 4, WALL_T + 2.5, 63, pano), Box(12, WALL_T, 18, 15.5, WALL_T + 2.5, 63, pano),
            Box(0, WALL_T + 0.5, 63, 16, WALL_T + 1.5, 64.5, ("ambar", 1))]


def quadro_boxes():
    """Quadro de paisagem (lago e pinheiros) na parede, meio torto. Elevação 34."""
    def m(k, L, A, z):
        if k != "side":
            return ("marrom", 1)
        zz = z - (L - 8) * 0.15
        if L < 3.8 or L >= 12.2 or zz < 35 or zz >= 45:
            return ("marrom", 1) if (L < 3 or L >= 13 or zz < 34.2 or zz >= 45.8) else ("ambar", 0)
        if zz > 41.5:
            return ("azul", 2) if zz < 43.5 else ("branco", 1)
        if zz > 39.5 - abs((L % 3) - 1.5):
            return ("verde", 2)
        if zz > 37.5:
            return ("verde", 3)
        return ("vidro", 2) if int(L + zz) % 3 else ("azul", 2)
    return [Box(2.5, WALL_T, 33, 13.5, WALL_T + 1, 47.5, m)]


def mala_boxes():
    """Mala fechada em pé com alça e fivelas."""
    def m(k, L, A, z):
        if k == "top":
            return ("marrom", 3)
        if int(L) in (5, 11) and k == "side":
            return ("marrom", 1)  # correias
        if k == "side" and int(L) in (5, 11) and 14 <= z < 16:
            return ("ambar", 1)
        return ("marrom", 2)
    return [Box(2, 6, 0, 14, 11, 18, m), Box(6, 8, 18, 10, 9, 20, ("escuro", 1))]


def mala_aberta_boxes():
    """Mala aberta no chão (2 x 1), tampa deitada, roupas para fora (fuga às pressas)."""
    def casco(k, L, A, z):
        if k == "top":
            return ("creme", 0) if L >= 16 else ("marrom", 3)
        return ("marrom", 2)
    b = [Box(1, 2, 0, 15, 14, 5, casco), Box(16, 2, 0, 30, 14, 1.5, casco)]
    cores = [("azul", 1), ("creme", 2), ("verde", 3), ("branco", 2), ("azul", 0), ("marrom", 3)]
    for t in range(8):
        l0 = 2 + rnd(793, t, 1) * 24
        a0 = 1 + rnd(793, t, 2) * 11
        c = cores[t % 6]
        z0 = 5 if l0 < 14 else 1.5
        b.append(Box(l0, a0, z0 - 1, l0 + 3 + rnd(793, t, 3) * 5, min(15.5, a0 + 2 + rnd(793, t, 4) * 3), z0 + 1 + t % 2, S(c, (c[0], max(0, c[1] - 1)))))
    return b


def box_chuveiro_boxes():
    """Box do chuveiro (2 x 2): piso, cortina meio aberta no varão, chuveiro e ralo."""
    def piso(k, L, A, z):
        if k != "top":
            return ("branco", 1)
        if (L - 16) ** 2 + (A - 16) ** 2 < 2:
            return ("asf", 2)  # ralo
        if int(L) % 4 == 0 or int(A) % 4 == 0:
            return ("conc", 2)
        return ("branco", 2) if rnd(int(L), int(A), 794) > 0.08 else ("verde", 4)

    def pano(k, L, A, z):
        f = int(L * 1.3) % 3
        if k == "top":
            return ("verde", 4)
        if z < 6 and rnd(int(L), int(z), 795) < 0.4:
            return ("verde", 2)  # mofo
        return ("verde", 4) if f == 0 else (("branco", 2) if f == 1 else ("verde", 3))
    return [Box(1, WALL_T + 0.5, 0, 31, 31, 2, piso), Box(1, 30, 2, 31, 31, 3, ("branco", 1)),
            Box(1, 30.5, 60, 31, 31, 61, ("conc", 3)),  # varão
            Box(31, WALL_T + 0.5, 60, 31.8, 31, 61, ("conc", 3)),
            Box(1, 30, 6, 13, 31, 60, pano),  # cortina franzida
            Box(15, WALL_T, 48, 17, WALL_T + 5, 50, ("conc", 3)),  # chuveiro
            Box(15, WALL_T + 4, 46, 17, WALL_T + 6, 48, ("conc", 4)),
            Box(15.5, WALL_T, 34, 16.5, WALL_T + 1, 48, ("conc", 3)),
            Box(14, WALL_T, 30, 18, WALL_T + 1.5, 33, ("conc", 4))]  # registro


def toalha_boxes():
    """Toalheiro com toalha listrada. Elevação 26."""
    def t(k, L, A, z):
        if k == "top":
            return ("branco", 2)
        if 30 <= z < 32 or 40 <= z < 41:
            return ("azul", 2)
        return ("branco", 2) if int(L) % 4 else ("branco", 1)
    return [Box(3, WALL_T, 44, 13, WALL_T + 2.5, 45, ("conc", 3)), Box(3, WALL_T, 43, 4, WALL_T + 2.5, 45, ("conc", 3)),
            Box(12, WALL_T, 43, 13, WALL_T + 2.5, 45, ("conc", 3)), Box(4, WALL_T + 1.5, 26, 12, WALL_T + 3, 45, t)]


# --- casa de manutenção ---

def prateleira_latas_boxes():
    """Prateleira de madeira (2 x 1) com latas de tinta, galões, ferramentas e caixa."""
    w = lambda k, L, A, z: wood(k, L, A, z, 2)
    b = []
    for l in (1, 30):
        b.append(Box(l, WALL_T + 0.5, 0, l + 1.5, 14, 52, w))
    for zs in (2, 18, 34, 50):
        b.append(Box(1, WALL_T + 0.5, zs, 31.5, 14, zs + 2, lambda k, L, A, z: ("marrom", 3) if k == "top" else ("marrom", 1)))
    cores = [("azul", 1), ("ambar", 1), ("verde", 3), ("conc", 2), ("azul", 0), ("ambar", 0)]
    for t, (cl, zs) in enumerate(((5, 20), (10, 20), (15, 20), (6, 36), (11, 36), (25, 4))):
        r = 2.5 if t < 5 else 4
        b += cyl(cl, 9, r, zs, zs + (6 if t < 5 else 10),
                 cyl_mat(cores[t][0], cores[t][1], cl, r, top=("conc", 3), rust=0.08, seed=801 + t))
    b.append(Box(19, 6, 20, 28, 12, 26, metal_rust("verde", 2, 802, 0.1)))  # caixa de ferramentas
    b.append(Box(19, 7, 36, 29, 8, 37, ("conc", 3)))  # chave
    b.append(Box(16, 6, 36, 28, 12, 42, papelao(803)))
    b.append(Box(3, 5, 4, 13, 13, 12, papelao(804)))
    b.append(Box(4, 7, 52, 14, 12, 55, ("terra", 1)))  # trapos
    return b


def quadro_ferramentas_boxes():
    """Painel de ferramentas (2 x 1) com contornos pintados; falta uma (só o contorno). Elevação 20."""
    def painel(k, L, A, z):
        if k != "side":
            return ("creme", 1)
        if L < 2 or L >= 30 or z < 21 or z >= 51:
            return ("marrom", 1)
        if 22 <= L < 28 and 30 <= z < 44 and (abs(L - 22) < 0.6 or abs(L - 27.4) < 0.6 or abs(z - 30) < 0.6 or abs(z - 43.4) < 0.6):
            return ("branco", 2)  # contorno da ferramenta que sumiu
        if int(L) % 3 == 1 and int(z) % 3 == 1:
            return ("creme", 0)  # furos
        return ("creme", 1)
    b = [Box(1, WALL_T, 20, 31, WALL_T + 1, 52, painel)]
    t = ("conc", 3)
    b += [Box(4, WALL_T + 1, 44, 12, WALL_T + 2, 46, t), Box(4, WALL_T + 1, 40, 5, WALL_T + 2, 44, ("marrom", 3)),  # serrote
          Box(5, WALL_T + 1, 40, 12, WALL_T + 1.8, 44, ("conc", 2)),
          Box(14, WALL_T + 1, 26, 15, WALL_T + 2, 42, ("marrom", 3)), Box(12.5, WALL_T + 1, 42, 16.5, WALL_T + 2.5, 45, ("escuro", 1)),  # martelo
          Box(18, WALL_T + 1, 30, 19, WALL_T + 2, 44, t), Box(17.5, WALL_T + 1, 44, 19.5, WALL_T + 2, 46, t),  # chave
          Box(5, WALL_T + 1, 26, 7, WALL_T + 2, 34, ("ambar", 1)), Box(8, WALL_T + 1, 26, 10, WALL_T + 2, 34, ("ambar", 1)),  # alicate
          Box(6, WALL_T + 1, 34, 9, WALL_T + 2, 37, t)]
    return b


def gerador_boxes():
    """Gerador a gasolina (2 x 1): quadro de tubos, motor, tanque âmbar desbotado, escapamento, rodas."""
    tubo = metal_rust("conc", 1, 811, 0.15)
    b = []
    for l in (2, 28):
        for a in (WALL_T + 1, 13):
            b.append(Box(l, a, 2, l + 2, a + 2, 24, tubo))
    for zs in (2, 22):
        b.append(Box(2, WALL_T + 1, zs, 30, WALL_T + 3, zs + 2, tubo))
        b.append(Box(2, 13, zs, 30, 15, zs + 2, tubo))

    def motor(k, L, A, z):
        if k == "side" and 8 <= L < 12 and 8 <= z < 12:
            return ("escuro", 1)  # partida
        if k == "side" and int(z) % 2 == 0 and L > 13:
            return ("asf", 1)  # aletas
        return ("asf", 2) if k != "top" else ("asf", 3)
    b.append(Box(5, WALL_T + 3, 4, 18, 13, 16, motor))
    b.append(Box(19, WALL_T + 4, 4, 27, 12, 14, metal_rust("asf", 1, 812, 0.2)))  # escapamento
    b.append(Box(4, WALL_T + 2, 18, 28, 14, 24, lambda k, L, A, z: ("terra", 2) if rnd(int(L), int(A), int(z), 813) < 0.12 else ("ambar", 1 if k == "top" else 0)))
    b.append(Box(20, 8, 24, 23, 11, 26, ("escuro", 1)))  # tampa do tanque
    for l in (3, 26):
        b += cyl_h(l, l + 3, 15, 2.5, 2.5, S(("escuro", 1), ("escuro", 1)))
    return b


def tambor_boxes(cor=("azul", 1), seed=821):
    """Tambor de 200 L com aros, ferrugem e tampa com bujão."""
    def topo(L, A):
        if (L - 10) ** 2 + (A - 6) ** 2 < 1.5:
            return ("escuro", 1)
        if (L - 8) ** 2 + (A - 8) ** 2 > 36:
            return (cor[0], cor[1])
        return ("terra", 2) if rnd(int(L), int(A), seed) < 0.15 else (cor[0], cor[1] + 1)
    return cyl(8, 8, 6.5, 0, 26, cyl_mat(cor[0], cor[1], 8, 6.5, top=topo, bands=(8, 17, 25), band=(cor[0], max(0, cor[1] - 1)),
                                       rust=0.1, seed=seed))


def tambor_tombado_boxes():
    """Tambor deitado ao longo de L, vazando óleo."""
    b = cyl_h(2, 27, 8, 6.5, 6.5, lambda k, L, A, z: ("terra", 2) if rnd(int(L), int(A), int(z), 822) < 0.1 else
              (("azul", 0) if int(L) in (8, 17) else (("azul", 2) if (k == "top" or z > 9) else ("azul", 1))))
    b.append(Box(27, 3, 0, 31, 14, 0.3, lambda k, L, A, z: ("escuro", 1) if ((L - 28.5) ** 2 + (A - 8) ** 2) < 12 else None))
    return b


def armario_metal_boxes():
    """Armário de metal verde (2 x 1) com 2 portas, venezianas e cadeado aberto."""
    def m(k, L, A, z):
        if k == "top":
            return ("verde", 4) if rnd(int(L), int(A), 831) > 0.15 else ("terra", 2)
        if k == "side":
            if 15.5 <= L < 16.5 or z < 2:
                return ("verde", 1)
            if (3 <= L < 13 or 19 <= L < 29) and (44 <= z < 52 or 6 <= z < 12) and int(z) % 2 == 0:
                return ("verde", 1)  # venezianas
            if 13.5 <= L < 14.5 and 26 <= z < 34:
                return ("conc", 3)  # puxador
            if 17.5 <= L < 18.5 and 27 <= z < 31:
                return ("ambar", 1)  # cadeado aberto
            if z < 10 and rnd(int(L), int(z), 832) < 0.12:
                return ("terra", 2)
        return ("verde", 3)
    return [Box(1, WALL_T + 0.5, 0, 31, 14, 56, m)]


def mesa_mapa_boxes():
    """Mesa de madeira (2 x 2) com mapa da região aberto, caneca esmaltada e lápis."""
    zt = Z_MESA_MAPA

    def tampo(k, L, A, z):
        if k != "top":
            return wood(k, L, A, z, 2)
        if 5 <= L < 21 and 6 <= A < 22:
            u, v = L - 5, A - 6
            if abs(v - 4 - u * 0.4) < 0.5:
                return ("ambar", 0)  # estrada
            if abs(u - 9 - math.sin(v * 0.6) * 2) < 0.5:
                return ("azul", 1)  # rio
            if (u - 12) ** 2 + (v - 11) ** 2 < 3.5 and (u - 12) ** 2 + (v - 11) ** 2 > 1.5:
                return ("escuro", 1)  # círculo marcado
            if abs(u - 5) < 0.3 or abs(v - 8) < 0.3:
                return ("creme", 1)  # dobras
            return ("creme", 3) if (int(u) + int(v)) % 7 else ("verde", 5)
        return wood(k, L, A, z, 2)
    w = lambda k, L, A, z: wood(k, L, A, z, 2)
    b = [Box(2, 2, zt - 2, 30, 30, zt, tampo)]
    for l, a in ((3, 3), (27, 3), (3, 27), (27, 27)):
        b.append(Box(l, a, 0, l + 2, a + 2, zt - 2, w))
    b += cyl(25, 8, 2, zt, zt + 5, cyl_mat("azul", 1, 25, 2, top=("terra", 0), bands=(zt + 4,), band=("branco", 2)))
    b.append(Box(27, 7.5, zt + 1, 28.5, 8.5, zt + 4, ("azul", 1)))  # asa
    b.append(Box(8, 24, zt, 14, 25, zt + 1, ("ambar", 2)))  # lápis
    return b


def lampiao_boxes(zb=0):
    """Lampião a querosene (apagado): base, manga de vidro, tampa e alça."""
    b = cyl(8, 8, 3, zb, zb + 3, cyl_mat("conc", 1, 8, 3, top=("conc", 2), rust=0.12, seed=841))
    b += cyl(8, 8, 2, zb + 3, zb + 10, cyl_mat("vidro", 2, 8, 2, top=("vidro", 2)))
    b.append(Box(7.5, 7.5, zb + 3, 8.5, 8.5, zb + 6, ("escuro", 1)))  # pavio
    b += cyl(8, 8, 2.6, zb + 10, zb + 11.5, cyl_mat("conc", 1, 8, 2.6))
    b.append(Box(5, 7.5, zb + 11.5, 6, 8.5, zb + 15, ("conc", 2)))
    b.append(Box(10, 7.5, zb + 11.5, 11, 8.5, zb + 15, ("conc", 2)))
    b.append(Box(5, 7.5, zb + 15, 11, 8.5, zb + 16, ("conc", 2)))
    return b


def beliche_boxes():
    """Beliche simples de madeira (3 x 2): dois colchões, cobertores de lã e escada."""
    w = lambda k, L, A, z: wood(k, L, A, z, 2)
    b = []
    for l in (0, 46):
        for a in (WALL_T + 0.5, 28):
            b.append(Box(l, a, 0, l + 2, a + 2, 56, w))
    for zf in (8, 34):
        b.append(Box(0, WALL_T + 0.5, zf, 48, 30, zf + 3, w))
        b.append(Box(2, WALL_T + 1, zf + 3, 46, 29.5, zf + 7, lencol))
        b.append(Box(18, WALL_T + 0.5, zf + 3, 46.5, 30, zf + 8, colcha(("verde", 2), ("marrom", 2), 851 + zf)))
        b.append(Box(3, WALL_T + 3, zf + 7, 11, 26, zf + 10, lencol))
    b.append(Box(0, 28, 41, 48, 30, 47, w))  # grade de cima
    for zs in (14, 22, 30):
        b.append(Box(38, 29.5, zs, 46, 30.5, zs + 1.5, w))  # degraus
    return b


def catalog_interiores(P, floor, obj):
    """Peças da T-078 (adicionadas ao fim do catálogo; nenhuma peça existente muda)."""
    def decal(nome, nl, na, mat, desc, prio=1):
        obj(nome, prio, nl, na, 0, [Box(0, 0, 0, nl * CELL, na * CELL, 0, mat)], desc, contorno=False,
            camada="decoracao", solido=False, grupo="decoracao")

    def parede(nome, h, boxes, solido, desc, orients=("x", "y"), prio=1):
        P.append(dict(nome=nome, grupo="parede", camada="parede", prioridade=prio, nl=1, na=1, altura=h,
                      orients=orients, boxes=boxes, contorno=False, solido=solido, descricao=desc))

    # paredes cheias de fundo (mesma família das _int: mesma altura e borda)
    nomes = {"lanchonete": "lanchonete", "motel": "motel", "manutencao": "manutenção"}
    tipos = {
        "lanchonete": [("", t) for t in ("porta_aberta", "porta_banheiro", "janela_noite", "janela_dia")] +
                      [("azulejo", t) for t in ("lisa", "porta", "porta_aberta", "porta_banheiro", "janela_noite", "janela_dia")],
        "motel": [("", t) for t in ["porta_aberta", "janela_noite", "janela_dia"] +
                  [f"porta_quarto_{n}" for n in range(1, QUARTOS_MOTEL + 1)]] +
                 [("azulejo", t) for t in ("lisa", "porta", "porta_aberta")],
        "manutencao": [("", t) for t in ("porta_aberta", "janela_noite", "janela_dia")],
    }
    desc_t = {"lisa": "lisa", "porta": "porta fechada", "porta_aberta": "porta aberta (folha girada para dentro, +A)",
              "porta_banheiro": "porta do banheiro (placa WC)", "janela_noite": "janela com luz de fora à noite (chuva)",
              "janela_dia": "janela com luz de fora de dia (nublado)"}
    for predio, lst in tipos.items():
        for acab, tipo in lst:
            nome_t = tipo if not acab else (acab if tipo == "lisa" else f"{acab}_{tipo}")
            d = desc_t.get(tipo) or f"porta do quarto {tipo.rsplit('_', 1)[1]} (número na placa)"
            parede(f"parede_{predio}_int_{nome_t}", INT_H[predio],
                   lambda o, p=predio, a=acab, t=tipo: int_wall_boxes(p, a, t, o), not tipo.startswith("porta"),
                   f"Parede {nomes[predio]} cheia (fundo do interior){', azulejo' if acab else ''}: {d}")
    # paredes cortadas (frente do mapa e divisórias)
    for predio in ("lanchonete", "motel", "manutencao"):  # T-084: "loja" tem o próprio catálogo
        for corte, h in CORTE_H.items():
            alt = "meia altura" if corte == "meia" else "só o rodapé"
            parede(f"parede_{predio}_corte_{corte}", h, lambda o, p=predio, c=corte: corte_boxes(p, c), True,
                   f"Parede {nomes[predio]} cortada ({alt}, {h} px): frente do mapa interno ou divisória")
            parede(f"parede_{predio}_corte_{corte}_porta", h, lambda o, p=predio, c=corte: corte_boxes(p, c, True), False,
                   f"Parede {nomes[predio]} cortada ({alt}) com vão de porta e soleira")
            parede(f"canto_{predio}_corte_{corte}", h, corte_boxes(predio, corte, canto=True), True,
                   f"Pilar que fecha o encontro de duas paredes cortadas ({alt})", orients=("-",))

    # chão
    floor("chao_lanchonete_b", 1, floor_xadrez(861, dirt=0.3, worn=0.25), "Piso xadrez gasto e sujo de barro")
    floor("chao_cozinha", 1, floor_cozinha(862), "Piso de lajota cerâmica da cozinha, com gordura")
    floor("chao_cozinha_ralo", 2, floor_cozinha(863, ralo=True), "Piso da cozinha com ralo")
    floor("chao_banheiro", 1, floor_pastilha(864), "Piso de pastilhas do banheiro da lanchonete")
    floor("chao_concreto", 1, floor_concreto(865), "Concreto liso (depósito, casa de manutenção)")
    floor("chao_concreto_b", 1, floor_concreto(866, oleo=True), "Concreto com mancha de óleo")
    floor("chao_motel_carpete_b", 1, floor_carpete_v(867, mancha=0.2), "Carpete do quarto manchado")
    floor("chao_motel_corredor", 1, floor_corredor, "Carpete do corredor do motel (losangos âmbar)")
    floor("chao_motel_recepcao", 1, floor_tacos, "Tacos de madeira da recepção do motel")
    floor("chao_motel_banheiro", 1, floor_pastilha(868, ("creme", 3), ("verde", 4), ("conc", 2), 8, 0.08),
          "Ladrilho do banheiro do motel")

    # decalques
    decal("decal_sujeira", 3, 3, decal_int(871, 48, 48, "sujeira"), "Barro e pegadas no piso")
    decal("decal_manchas", 2, 2, decal_int(872, 32, 32, "manchas"), "Manchas de café e água, anéis de copo")
    decal("decal_papeis", 2, 2, decal_int(873, 32, 32, "papeis"), "Papéis espalhados no chão")
    decal("decal_cacos", 2, 2, decal_int(874, 32, 32, "cacos"), "Cacos de vidro")
    decal("decal_roupas", 2, 2, decal_int(875, 32, 32, "roupas"), "Roupas jogadas no chão (fuga às pressas)")
    decal("decal_lencol", 2, 2, decal_int(876, 32, 32, "lencol"), "Lençol caído e amassado no chão")

    # lanchonete
    obj("cabine", 1, 3, 2, 32, cabine_boxes(), "Cabine estofada (âmbar) com mesa; fundo encostado na parede (A 0)",
        ("x", "y"))
    obj("cabine_rasgada", 2, 3, 2, 32, cabine_boxes(True), "Cabine com o estofado rasgado", ("x", "y"))
    obj("mesa_cadeiras", 1, 2, 2, 26, mesa_cadeiras_boxes(), "Mesa da lanchonete com duas cadeiras, prato e xícara",
        ("x", "y"))
    obj("cadeira_lanchonete", 1, 1, 1, 28, cadeira_lanch_boxes(), "Cadeira cromada com assento de vinil âmbar")
    obj("cadeira_tombada", 2, 2, 1, 12, cadeira_tombada_boxes(), "Cadeira da lanchonete caída", ("x", "y"), solido=False)
    obj("balcao_ponta", 1, 1, 1, Z_BALCAO, balcao_ponta_boxes(), "Ponta do balcão (fecha o módulo em +L)", ("x", "y"))
    obj("vitrine_tortas", 1, 1, 1, Z_BALCAO + 13, vitrine_tortas_boxes(), "Vitrine de tortas (cúpula) sobre o balcão",
        elevacao=Z_BALCAO, sobre="balcao", solido=False)
    obj("maquina_cafe", 1, 1, 1, Z_BALCAO + 16, maquina_cafe_boxes(), "Máquina de café com jarras, sobre o balcão",
        elevacao=Z_BALCAO, sobre="balcao", solido=False)
    obj("jukebox", 1, 1, 1, 42, jukebox_boxes(), "Jukebox apagada (encostar na parede)")
    obj("menu_parede", 1, 3, 1, 71, menu_parede_boxes, "Quadro CARDÁPIO na parede (vai nas células da parede)",
        ("x", "y"), solido=False, elevacao=34)
    obj("bancada_inox", 1, 1, 1, Z_COZINHA, bancada_inox_boxes(), "Bancada de inox da cozinha (módulo, encostar na parede)",
        ("x", "y"))
    obj("pia_cozinha", 1, 2, 1, Z_COZINHA + 9, pia_cozinha_boxes(), "Pia de 2 cubas com pratos sujos", ("x", "y"))
    obj("fogao", 1, 1, 1, Z_COZINHA + 8, fogao_boxes(), "Fogão industrial de 4 bocas com panela", ("x", "y"))
    obj("chapa", 1, 2, 1, Z_COZINHA + 6, chapa_boxes(), "Chapa de lanches com espátula", ("x", "y"))
    obj("fritadeira", 1, 1, 1, Z_COZINHA + 10, fritadeira_boxes(), "Fritadeira de 2 cubas", ("x", "y"))
    obj("geladeira", 1, 2, 1, 56, geladeira_boxes(), "Geladeira comercial de inox (2 portas)", ("x", "y"))
    obj("prateleira_cozinha", 1, 2, 1, 55, prateleira_cozinha_boxes(), "Estante de aço com panelas, latas e pratos",
        ("x", "y"))
    obj("pratos_sujos", 1, 1, 1, Z_COZINHA + 5, pratos_sujos_boxes(), "Pratos sujos e xícara caída (sobre a bancada de inox)",
        elevacao=Z_COZINHA, sobre="bancada_inox", solido=False)
    obj("vaso", 1, 1, 1, 23, vaso_boxes(), "Vaso sanitário (caixa encostada na parede)", ("x", "y"))
    obj("pia_banheiro", 1, 1, 1, 26, pia_banheiro_boxes(), "Pia de coluna do banheiro", ("x", "y"))
    obj("espelho", 1, 1, 1, 50, espelho_boxes(), "Espelho de parede (sobre a pia)", ("x", "y"), solido=False, elevacao=30)
    obj("espelho_quebrado", 2, 1, 1, 50, espelho_boxes(True), "Espelho trincado", ("x", "y"), solido=False, elevacao=30)
    obj("caixas_pilha", 1, 1, 1, 28, caixas_pilha_boxes(), "Pilha de caixas de papelão")
    obj("sacos", 1, 1, 1, 12, sacos_boxes(), "Sacos de farinha e batata (um furado)")
    obj("vassoura", 1, 1, 1, 44, vassoura_boxes(), "Vassoura encostada na parede", ("x", "y"), solido=False)
    obj("esfregao_balde", 1, 1, 1, 40, esfregao_balde_boxes(), "Balde com esfregão", solido=False)
    obj("freezer_deposito", 1, 2, 1, 24, freezer_deposito_boxes, "Freezer horizontal do depósito", ("x", "y"))

    # motel
    obj("quadro_chaves", 1, 1, 1, 50, quadro_chaves_boxes(), "Quadro de chaves da recepção (faltam 2 chaves)", ("x", "y"),
        solido=False, elevacao=30)
    obj("campainha", 1, 1, 1, Z_RECEPCAO + 4, campainha_boxes(), "Campainha de balcão",
        elevacao=Z_RECEPCAO, sobre="balcao_recepcao", solido=False)
    obj("poltrona", 1, 1, 1, 27, poltrona_boxes(), "Poltrona de espera, estofado gasto", ("x", "y"))
    obj("vaso_planta", 1, 1, 1, 28, vaso_planta_boxes(), "Vaso com planta murcha")
    obj("folhetos", 2, 1, 1, Z_RECEPCAO + 9, folhetos_boxes(), "Expositor de folhetos sobre o balcão da recepção",
        elevacao=Z_RECEPCAO, sobre="balcao_recepcao", solido=False)
    obj("luminaria_parede", 1, 1, 1, 53, luminaria_parede_boxes(), "Arandela do corredor (apagada)", ("x", "y"),
        solido=False, elevacao=44)
    obj("extintor", 1, 1, 1, 44, extintor_boxes(), "Extintor no suporte, com placa (laranja apagado)", ("x", "y"),
        solido=False, elevacao=10)
    obj("maquina_gelo", 1, 2, 1, 52, maquina_gelo_boxes, "Máquina de gelo do corredor (GELO)", ("x", "y"))
    obj("cama_casal", 1, 3, 3, 28, cama_v_boxes(3, ("verde", 3), ("verde", 2), seed=881), "Cama de casal arrumada",
        ("x", "y"))
    obj("cama_casal_desfeita", 1, 3, 3, 28, cama_v_boxes(3, ("verde", 3), ("verde", 2), True, 882),
        "Cama de casal desfeita (lençol amassado, colcha embolada)", ("x", "y"))
    obj("cama_solteiro", 1, 3, 2, 26, cama_v_boxes(2, ("ambar", 0), ("marrom", 2), seed=883), "Cama de solteiro", ("x", "y"))
    obj("cama_solteiro_desfeita", 2, 3, 2, 26, cama_v_boxes(2, ("ambar", 0), ("marrom", 2), True, 884),
        "Cama de solteiro desfeita", ("x", "y"))
    obj("criado_mudo_abajur", 1, 1, 1, 32, criado_mudo_abajur_boxes(), "Criado-mudo com abajur apagado", ("x", "y"))
    obj("comoda", 1, 2, 1, Z_COMODA, comoda_boxes(), "Cômoda de gavetas", ("x", "y"))
    obj("comoda_aberta", 1, 2, 1, Z_COMODA, comoda_boxes(True), "Cômoda com gavetas abertas e roupas penduradas", ("x", "y"))
    obj("tv_tubo", 1, 1, 1, Z_COMODA + 25, tv_tubo_boxes(), "TV de tubo com antena (sobre a cômoda)", ("x", "y"),
        elevacao=Z_COMODA, sobre="comoda", solido=False)
    obj("cadeira", 1, 1, 1, 28, cadeira_madeira_boxes(), "Cadeira de madeira (quarto, casa de manutenção)")
    obj("cortina", 1, 1, 1, 65, cortina_boxes(), "Cortinas abertas na janela (mesma célula da janela do motel)",
        ("x", "y"), solido=False, elevacao=18)
    obj("quadro", 2, 1, 1, 48, quadro_boxes(), "Quadro de paisagem torto na parede", ("x", "y"), solido=False, elevacao=33)
    obj("mala", 1, 1, 1, 20, mala_boxes(), "Mala fechada em pé")
    obj("mala_aberta", 1, 2, 1, 7, mala_aberta_boxes(), "Mala aberta com roupas para fora (fuga)", ("x", "y"), solido=False)
    obj("box_chuveiro", 1, 2, 2, 61, box_chuveiro_boxes(), "Box do chuveiro com cortina meio aberta", ("x", "y"))
    obj("toalha", 1, 1, 1, 45, toalha_boxes(), "Toalheiro com toalha", ("x", "y"), solido=False, elevacao=26)

    # casa de manutenção
    obj("prateleira_latas", 1, 2, 1, 55, prateleira_latas_boxes(), "Prateleira de madeira com latas, galões e ferramentas",
        ("x", "y"))
    obj("quadro_ferramentas", 1, 2, 1, 52, quadro_ferramentas_boxes(),
        "Painel de ferramentas com contornos (falta uma)", ("x", "y"), solido=False, elevacao=20)
    obj("gerador", 1, 2, 1, 26, gerador_boxes(), "Gerador a gasolina", ("x", "y"))
    obj("tambor", 1, 1, 1, 26, tambor_boxes(), "Tambor de 200 L azul")
    obj("tambor_b", 2, 1, 1, 26, tambor_boxes(("verde", 3), 823), "Tambor de 200 L verde")
    obj("tambor_tombado", 1, 2, 1, 13, tambor_tombado_boxes(), "Tambor deitado vazando", ("x", "y"))
    obj("armario_metal", 1, 2, 1, 56, armario_metal_boxes(), "Armário de metal verde de 2 portas", ("x", "y"))
    obj("mesa_mapa", 1, 2, 2, Z_MESA_MAPA + 5, mesa_mapa_boxes(), "Mesa com mapa da região, caneca e lápis", ("x", "y"))
    obj("lampiao", 1, 1, 1, 16, lampiao_boxes(), "Lampião a querosene (apagado)", solido=False)
    obj("lampiao_mesa", 1, 1, 1, Z_MESA_MAPA + 16, lampiao_boxes(Z_MESA_MAPA), "Lampião sobre a mesa do mapa",
        elevacao=Z_MESA_MAPA, sobre="mesa_mapa", solido=False)
    obj("beliche", 1, 3, 2, 56, beliche_boxes(), "Beliche simples com escada", ("x", "y"))


# --------------------------------------------------------------------------------------
# Kit do posto e da entrada de Ashford (T-084, decisões 44, 45 e 50; roteiro 7.4): rua urbana com
# carros abandonados, malas, barreiras e cavaletes; posto com cobertura, ilhas de bombas, placa de
# preços e loja de conveniência; interiores da loja e da sala do gerente; bagunça de saque.
# --------------------------------------------------------------------------------------

LOJA_H = 92  # fachada da loja de conveniência (platibanda)
LOJA_ROOF = 84  # topo da laje
LOJA_INT_H = 80  # paredes cheias por dentro
COB_Z0, COB_Z1 = 100, 120  # cobertura das bombas: forro (~3,7 m) e topo da testeira
Z_ILHA = 5  # topo da ilha das bombas
Z_MESA_ESC = 26  # tampo da mesa do gerente
TEXTO_POSTO = "SERRA NORTE"  # nome inventado (sem marca real); 2 palavras = 2 linhas na placa
TEXTO_BEM_VINDO = "BEM-VINDO A|ASHFORD|DIRIJA COM CUIDADO"  # linhas separadas por "|"
PRECOS = (("GASOLINA", "6,29"), ("ETANOL", "4,19"), ("DIESEL", "6,05"))
INT_H["loja"] = LOJA_INT_H
CORES_PRODUTO = [("ambar", 2), ("azul", 2), ("verde", 4), ("laranja", 1), ("branco", 2), ("creme", 3),
                 ("marrom", 3), ("vidro", 2), ("azul", 1), ("ambar", 1)]


def label_pt(s, u, ztop, z, scale=1):
    return text_on_pt(s, u, ztop - z, scale)


# --- chão ---

def floor_posto(seed, oleo=False, marcas=False):
    """Pátio de concreto do posto: placas de 1 célula, juntas escuras, encardido, óleo, pneus."""
    def m(k, L, A, z):
        i, j = int(L), int(A)
        r = rnd(i, j, seed)
        if i == 0 or j == 0:
            return ("conc", 0) if r > 0.12 else ("asf", 3)
        if oleo and (L - 8) ** 2 + ((A - 9) * 1.4) ** 2 < 12 + (vnoise(L / 2, A / 2, seed + 1) - 0.5) * 18:
            return ("escuro", 1) if r > 0.3 else ("asf", 1)
        if marcas and (4 <= A < 6 or 11 <= A < 13) and vnoise(L / 3, A, seed + 2) > 0.35:
            return ("conc", 0) if r > 0.4 else ("asf", 4)  # marca de pneu
        n = vnoise(L / 4, A / 4, seed, period=4)
        if r < 0.03:
            return ("conc", 1)
        if n < 0.14 and r < 0.6:
            return ("conc", 1)
        return ("conc", 3) if n > 0.78 and r < 0.7 else ("conc", 2)
    return m


def floor_gramado(seed, alto=False):
    """Gramado de casa: aparado em faixas (8 px) ou alto, com capim seco e trevos."""
    def m(k, L, A, z):
        i, j = int(L), int(A)
        r = rnd(i, j, seed)
        n = vnoise(L / 4, A / 4, seed, period=4)
        if alto:
            if r < 0.1:
                return ("creme", 1) if r < 0.05 else ("ambar", 0)  # capim seco
            if r < 0.14:
                return ("verde", 5)
            return ("verde", 2) if n < 0.35 else (("verde", 3) if n < 0.7 else ("verde", 4))
        faixa = (i // 8) % 2
        if r < 0.05:
            return ("verde", 5) if r < 0.02 else ("verde", 2)
        return ("verde", 4 if faixa else 3) if n > 0.25 else ("verde", 3 if faixa else 2)
    return m


def floor_bueiro(seed):
    base = asphalt(seed)

    def m(k, L, A, z):
        d = math.hypot(L - 8, A - 8)
        if d < 6.2:
            if d >= 5.4:
                return ("conc", 1)  # aro
            r = rnd(int(L), int(A), seed)
            if (int(L) + int(A)) % 3 == 0:
                return ("asf", 0)  # ranhuras
            return ("asf", 2) if r > 0.15 else ("terra", 1)
        return base(k, L, A, z)
    return m


def floor_loja(seed, sujo=False):
    """Piso vinílico 8 x 8 (creme e branco), pintinhas; sujo: barro e marcas de saque."""
    def m(k, L, A, z):
        i, j = int(L), int(A)
        r = rnd(i, j, seed)
        if i % 8 == 0 or j % 8 == 0:
            return ("conc", 2)
        if sujo and vnoise(L / 4, A / 4, seed, period=4) < 0.3 and r < 0.6:
            return ("creme", 1) if r < 0.3 else ("terra", 3)
        if r < 0.06:
            return ("conc", 3)
        return ("branco", 1) if (i // 8 + j // 8) % 2 else ("creme", 3)
    return m


def floor_escritorio(seed):
    """Carpete em placas cinza (sala do gerente)."""
    def m(k, L, A, z):
        i, j = int(L), int(A)
        if i % 8 == 0 or j % 8 == 0:
            return ("asf", 2)
        horiz = (i // 8 + j // 8) % 2
        if (j if horiz else i) % 2 == 0:
            return ("asf", 3)
        return ("asf", 4) if rnd(i, j, seed) > 0.06 else ("conc", 0)
    return m


def decal_posto(seed, lx, ly, kind):
    """mercadoria (latas, pacotes, garrafas), sangue (gotas e mão arrastada), combustivel (poça)."""
    g = {}
    R = 2

    def put(x, y, col):
        if 0 <= x < lx and 0 <= y < ly:
            g[(int(x * R), int(y * R))] = col

    def rect(cx, cy, w, h, ang, colf):
        ca, sa = math.cos(ang), math.sin(ang)
        rr = int(max(w, h) * R) + 2
        for a in range(-rr, rr + 1):
            for b in range(-rr, rr + 1):
                x, y = cx + a / R, cy + b / R
                u = (x - cx) * ca + (y - cy) * sa
                v = -(x - cx) * sa + (y - cy) * ca
                if abs(u) <= w / 2 and abs(v) <= h / 2:
                    c = colf(u, v)
                    if c:
                        put(x, y, c)

    if kind == "mercadoria":
        for t in range(int(lx * ly / 40)):
            cx, cy = 2 + rnd(seed, t, 1) * (lx - 4), 2 + rnd(seed, t, 2) * (ly - 4)
            ang = rnd(seed, t, 3) * 3.14
            c = CORES_PRODUTO[int(rnd(seed, t, 4) * len(CORES_PRODUTO))]
            esc = (c[0], max(0, c[1] - 1))
            tipo = t % 4
            if tipo == 0:  # lata deitada
                rect(cx, cy, 3, 1.6, ang, lambda u, v, c=c, e=esc: ("conc", 3) if abs(u) > 1.2 else (c if v < 0.3 else e))
            elif tipo == 1:  # pacote de salgadinho
                rect(cx, cy, 3.6, 2.6, ang, lambda u, v, c=c, e=esc: e if abs(u) > 1.4 else c)
            elif tipo == 2:  # caixa amassada
                rect(cx, cy, 2.6, 2.6, ang, lambda u, v, c=c, e=esc: e if u + v > 0.8 else c)
            else:  # garrafa
                rect(cx, cy, 3.6, 1.2, ang, lambda u, v, c=c: ("vidro", 2) if u > 1.1 else c)
    elif kind == "sangue":
        for t in range(14):  # gotas em fila (alguém ferido passou)
            f = t / 13
            x = lx * (0.12 + 0.76 * f) + (rnd(seed, t, 1) - 0.5) * 2.5
            y = ly * (0.8 - 0.55 * f) + (rnd(seed, t, 2) - 0.5) * 2.5
            r0 = 0.5 + rnd(seed, t, 3) * 0.9
            for a in range(-3, 4):
                for b in range(-3, 4):
                    if (a / R) ** 2 + (b / R) ** 2 < r0 * r0:
                        put(x + a / R, y + b / R, ("sangue", 0))
        cx, cy = lx * 0.72, ly * 0.35  # mão arrastada e mancha
        for a in range(int(-6 * R), int(6 * R)):
            for b in range(int(-3 * R), int(3 * R)):
                x, y = cx + a / R, cy + b / R
                d = math.hypot((x - cx) / 4.5, (y - cy) / 2.2) + (vnoise(x, y, seed) - 0.5) * 0.5
                if d < 1 and (int(a) % 3 != 0 or d < 0.5):
                    put(x, y, ("sangue", 0) if d < 0.75 or rnd(a, b, seed) < 0.5 else ("terra", 0))
    elif kind == "combustivel":
        cx, cy = lx / 2, ly / 2
        for a in range(int(lx * R)):
            for b in range(int(ly * R)):
                x, y = a / R, b / R
                d = math.hypot((x - cx) / (lx * 0.42), (y - cy) / (ly * 0.4)) + (vnoise(x / 3, y / 3, seed) - 0.5) * 0.5
                if d < 1:
                    s = (x * 0.7 + y * 0.4 + vnoise(x / 4, y / 4, seed + 1) * 6) % 6
                    col = ("escuro", 1) if d > 0.85 else (("vidro", 2) if s < 0.8 else (("ambar", 0) if s < 1.3 else
                                                         (("azul", 0) if s < 2 else ("vidro", 1))))
                    put(x, y, col)

    def m(k, L, A, z):
        return g.get((int(L * R), int(A * R)))
    return m


# --- rua: barreiras, cavaletes, placas, postes, hidrante, correio, cercas, malas ---

def barreira_concreto_boxes(tombada=False):
    """Barreira New Jersey de concreto (4 células); tombada: caída de lado para +A."""
    def m(k, L, A, z):
        i, zi = int(L), int(z)
        r = rnd(i, int(A), zi, 901)
        if r < 0.05:
            return ("conc", 0)  # lascado
        if not tombada and k == "side" and 15 <= z < 18 and 4 <= L % 32 < 14:
            return ("ambar", 1) if int(L + z) % 4 < 2 else ("asf", 1)  # faixa refletiva
        if tombada and k == "top" and 2 <= A < 5 and 4 <= L % 32 < 14:
            return ("ambar", 1) if int(L + A) % 4 < 2 else ("asf", 1)
        if r < 0.2 and (z < 5 if not tombada else True):
            return ("terra", 2) if r < 0.12 else ("conc", 1)  # sujeira
        return ("conc", 2) if k == "top" else ("conc", 1)
    if tombada:
        b = [Box(0, 0, 0, 64, 6, 13, m), Box(0, 6, 1, 64, 14, 11, m), Box(0, 14, 2, 64, 24, 9, m)]
        b.append(Box(52, 16, 0, 58, 22, 2, ("conc", 0)))  # pedaço solto
        b.append(Box(30, 24, 0, 32, 26, 1, ("conc", 1)))
        return b
    return [Box(0, 2, 0, 64, 14, 6, m), Box(0, 4, 6, 64, 12, 14, m), Box(0, 5.5, 14, 64, 10.5, 24, m)]


def barreira_plastico_boxes(tombada=False):
    """Barreira plástica de água (2 células), laranja com faixa branca; tombada: deitada."""
    def m(k, L, A, z):
        u = z if not tombada else A
        hi = 30 if not tombada else 28
        if rnd(int(L), int(A), int(z), 902) < 0.06:
            return ("terra", 2)
        if 18 <= u < 23 or (k == "top" and not tombada):
            return ("branco", 2) if k == "top" else ("branco", 1)
        if not tombada and k == "side" and 9 <= z < 14 and int(L) % 16 in range(4, 12):
            return ("escuro", 1)  # alça vazada
        return ("laranja", 2) if k == "top" or u > hi * 0.4 else ("laranja", 1)
    if tombada:
        return [Box(0, 0, 0, 32, 28, 9, m), Box(1, 2, 9, 31, 26, 11, m)]
    return [Box(0, 3, 0, 32, 13, 6, m), Box(1, 5, 6, 31, 11, 28, m), Box(2, 6, 28, 30, 10, 30, m)]


def cavalete_policia_boxes(orient, tombado=False):
    """Cavalete da polícia (4 células): tábuas listradas azul e branco, POLÍCIA no meio."""
    n = 64

    def board(k, L, A, z, texto=False):
        if tombado:
            u = L if orient == "x" else n - L
            if k != "top":
                return ("branco", 1)
            v = A
            if texto:
                if text_on_pt("POLÍCIA", u - (n / 2 - text_width("POLÍCIA") / 2), v - 13):
                    return ("azul", 0)
                return ("branco", 2)
            return ("azul", 1) if int((u + v) // 4) % 2 == 0 else ("branco", 2)
        u = L if orient == "x" else n - L
        if k != "side":
            return ("branco", 1)
        if texto:
            if label_on("POLÍCIA", L, z, n / 2, 27, orient, pt=True):
                return ("azul", 0)
            return ("branco", 2) if rnd(int(L), int(z), 903) > 0.08 else ("creme", 2)
        return ("azul", 1) if int((u + z) // 4) % 2 == 0 else ("branco", 2)
    b = []
    if tombado:
        b.append(Box(0, 2, 0, n, 9, 2, board))
        b.append(Box(8, 11, 0, n - 8, 20, 2, lambda k, L, A, z: board(k, L, A, z, True)))
        b.append(Box(0, 22, 0, n, 28, 2, board))
        for l in (4, 57):
            b.append(Box(l, 0, 2, l + 3, 30, 4, ("branco", 1)))
        b.append(Box(5, 30, 0, 9, 36, 3, ("conc", 0)))
        return b
    for l in (4, 57):
        for a0 in (2, 12):
            b.append(Box(l, a0, 0, l + 3, a0 + 2, 38, ("branco", 1)))
        b.append(Box(l, 2, 10, l + 3, 14, 12, ("branco", 1)))
    b.append(Box(0, 7, 32, n, 8, 38, board))
    b.append(Box(8, 7, 20, n - 8, 8, 30, lambda k, L, A, z: board(k, L, A, z, True)))
    b.append(Box(0, 7, 12, n, 8, 18, board))
    b.append(Box(4, 4, 38, 8, 8, 42, ("azul", 2)))  # pisca apagado
    return b


def placa_bem_vindo_boxes(orient):
    """Placa BEM-VINDO A / ASHFORD em 2 postes de madeira, com telhadinho e canteiro."""
    n = 96
    linhas = TEXTO_BEM_VINDO.split("|")

    def board(k, L, A, z):
        u = L if orient == "x" else n - L
        if k != "side":
            return ("marrom", 2)
        if u < 3 or u >= n - 3 or z < 35 or z >= 75:
            return ("marrom", 3) if rnd(int(L), int(z), 904) > 0.15 else ("marrom", 1)  # moldura
        if label_on(linhas[0], L, z, n / 2, 71, orient, pt=True):
            return ("creme", 3)
        if len(linhas) > 1:
            w = text_width(linhas[1], 2)
            uu = (L - (n / 2 - w / 2)) if orient == "x" else ((n / 2 + w / 2) - L)
            if text_on_pt(linhas[1], uu, 63 - z, 2):
                return ("branco", 2) if z > 57 else ("creme", 3)
        if len(linhas) > 2 and label_on(linhas[2], L, z, n / 2, 45, orient, pt=True):
            return ("creme", 2)
        if 47 <= z < 48 and 12 <= u < n - 12:
            return ("creme", 1)  # filete
        if 36 <= z < 39 and abs(((u * 0.5) % 6) - 3) < (z - 35):
            return ("verde", 1)  # pinheirinhos no rodapé
        r = rnd(int(L), int(z) // 3, 905)
        return ("verde", 1) if r < 0.07 else ("verde", 2)

    def post(k, L, A, z):
        return wood(k, L, A, z, 2)
    b = [Box(14, 7, 0, 18, 11, 80, post), Box(78, 7, 0, 82, 11, 80, post),
         Box(0, 9, 33, n, 11, 77, board),
         Box(-2, 6, 77, n + 2, 13, 80, lambda k, L, A, z: ("marrom", 1) if k != "top" else ("marrom", 2))]
    b.append(Box(6, 2, 0, 90, 16, 4, lambda k, L, A, z: ("conc", 1 + (rnd(int(L) // 4, int(A) // 3, 906) > 0.5))))

    def canteiro(k, L, A, z):
        r = rnd(int(L), int(A), int(z), 907)
        return ("verde", 3 + (r > 0.6)) if r > 0.12 else ("ambar", 1)  # flores secas
    for l in range(10, 88, 7):
        h = 4 + rnd(l, 908) * 5
        b.append(Box(l, 4 + rnd(l, 909) * 4, 4, l + 5, 13, 4 + h, canteiro))
    return b


def poste_rua_boxes():
    """Poste urbano de concreto com braço para a rua (+A) e luminária apagada."""
    def head(k, L, A, z):
        if k != "top" and z < 120:
            return ("branco", 1) if A < 38 else ("conc", 3)
        return ("asf", 2)
    return [Box(4, 4, 0, 12, 12, 5, ("conc", 1)), Box(6, 6, 5, 10, 10, 128, ("conc", 2)),
            Box(7, 10, 124, 9, 32, 127, ("conc", 1)), Box(5, 28, 118, 11, 40, 124, head),
            Box(5, 9, 40, 11, 10, 52, ("conc", 3))]


def hidrante_boxes():
    mat = cyl_mat("ambar", 1, 8, 3.6, rust=0.08, seed=910)
    b = cyl(8, 8, 4.6, 0, 2, cyl_mat("asf", 2, 8, 4.6)) + cyl(8, 8, 3.6, 2, 15, mat)
    b += cyl(8, 8, 4.0, 15, 17, mat) + cyl(8, 8, 2.8, 17, 20, mat)
    b.append(Box(7, 7, 20, 9, 9, 22, ("ambar", 0)))
    b.append(Box(2, 6.5, 8, 4.5, 9.5, 12, ("ambar", 0)))  # bocais
    b.append(Box(11.5, 6.5, 8, 14, 9.5, 12, ("ambar", 0)))
    b.append(Box(6, 11.5, 7, 10, 14, 13, ("ambar", 0)))
    b.append(Box(7, 14, 9, 9, 14.6, 11, ("conc", 3)))
    return b


def caixa_correio_boxes(aberta=False):
    """Caixa de correio de metal num poste de madeira (bandeira âmbar)."""
    metal = cyl_mat("conc", 2, 8, 4, seed=911, rust=0.06)

    def body(k, L, A, z):
        if k == "end" and aberta and L > 13.5:
            return ("escuro", 0)
        return metal(k, L, A, z) if k != "end" else ("conc", 1)
    b = [Box(7, 7, 0, 9, 9, 26, lambda k, L, A, z: wood(k, L, A, z, 2)),
         Box(5, 5, 24, 11, 11, 26, lambda k, L, A, z: wood(k, L, A, z, 2)),
         Box(2, 4, 26, 14, 12, 31, body)]
    b += cyl_h(2, 14, 8, 31, 4, body)
    b.append(Box(12, 12, 29, 13, 13, 37, ("ambar", 1)))  # bandeira
    b.append(Box(12, 12, 34, 13, 16, 37, ("ambar", 2)))
    if aberta:
        b.append(Box(14, 4.5, 20, 15, 11.5, 27, ("conc", 2)))  # tampa caída
        for q in range(3):
            l, a = 13 + q * 3, 12 + rnd(q, 912) * 4
            b.append(Box(l, a, 0, l + 4, a + 3, 0.6, ("branco", 2) if q != 1 else ("creme", 3)))
    return b


def cerca_madeira_boxes(quebrada=False):
    """Cerca de estacas de madeira pintada de branco (módulo de 2 células, mourão no início)."""
    def tinta(k, L, A, z):
        r = rnd(int(L), int(A), int(z), 913)
        if r < 0.12:
            return ("marrom", 2) if r < 0.07 else ("creme", 1)  # descascado
        return ("branco", 2) if k != "end" else ("branco", 1)
    b = [Box(0, 5, 0, 3, 9, 28, tinta), Box(0, 5, 28, 3, 9, 29, ("branco", 1))]
    b.append(Box(3, 7, 7, 32, 8, 9, tinta))
    if quebrada:
        b.append(Box(3, 7, 19, 14, 8, 21, tinta))
        b.append(Box(14, 8, 0, 30, 9, 2, tinta))  # trave caída
    else:
        b.append(Box(3, 7, 19, 32, 8, 21, tinta))
    for q, l in enumerate(range(4, 32, 4)):
        if quebrada and q in (3, 4):
            if q == 3:
                b.append(Box(l - 1, 9, 0, l + 1.5, 21, 1.5, tinta))  # estaca no chão
            continue
        h = 24 if not (quebrada and q == 5) else 15
        b.append(Box(l, 6, 0, l + 2.5, 8, h, tinta))
        b.append(Box(l + 0.6, 6, h, l + 1.9, 8, h + 2, tinta))
    return b


def mala_tombada_boxes(cor=("marrom", 2), seed=914):
    def m(k, L, A, z):
        if abs(A - 8) < 0.6 and k == "top":
            return ("conc", 3)
        if k != "top" and abs(z - 3.5) < 0.5:
            return ("conc", 3)
        return (cor[0], cor[1] + (k == "top") - (rnd(int(L), int(A), int(z), seed) < 0.08))
    return [Box(1, 3, 0, 15, 13, 7, m), Box(5, 13, 2, 11, 14.5, 4, ("escuro", 1))]


def bolsa_viagem_boxes():
    mat = cyl_mat("verde", 2, 8, 3.5, seed=915)
    b = [Box(2, 4.5, 0, 14, 11.5, 3, mat)] + cyl_h(2, 14, 8, 4, 4, lambda k, L, A, z: ("verde", 3 if k == "top" else 2))
    b.append(Box(4, 7.5, 8, 12, 8.5, 9, ("escuro", 1)))  # alça
    b.append(Box(13, 9, 0, 17, 12, 1, ("creme", 2)))  # camiseta para fora
    return b


# --- posto ---

def hazard(L, z, a=("ambar", 1), b=("asf", 1)):
    return a if int((L + z) // 3) % 2 == 0 else b


def pilar_cobertura_boxes():
    def m(k, L, A, z):
        u = L if k != "end" else A
        if z < 14:
            return hazard(u, z)
        if z >= COB_Z0 - 6:
            return ("azul", 1)
        r = rnd(int(u), int(z), 916)
        if r < 0.05 or (z < 30 and r < (30 - z) / 60):
            return ("creme", 1)  # sujeira
        return ("branco", 2) if k == "top" or k == "side" else ("branco", 1)
    return [Box(4, 4, 0, 12, 12, COB_Z0, m), Box(3, 3, 0, 13, 13, 3, ("conc", 1))]


def cobertura_posto_boxes(luz=False, suja=False):
    """Módulo da cobertura (1 célula): forro em COB_Z0, testeira branca com faixa azul e filete
    âmbar nas faces visíveis (as internas ficam sob as vizinhas). luz: luminárias na borda +A."""
    def m(k, L, A, z):
        i = int(L if k != "end" else A)
        if k == "top":
            r = rnd(int(L), int(A), 917)
            if suja and (L - 8) ** 2 + ((A - 9) * 1.3) ** 2 < 18:
                return ("vidro", 1) if r > 0.25 else ("vidro", 2)  # poça
            if suja and r < 0.05:
                return ("terra", 2)
            if int(L) % 8 == 0:
                return ("conc", 1)  # junta da telha metálica
            return ("conc", 2) if r > 0.1 else ("conc", 1)
        if z >= COB_Z1 - 2:
            return ("conc", 3)
        if z < COB_Z0 + 2:
            return ("conc", 2)
        if 104 <= z < 112:
            return ("azul", 1) if rnd(i, int(z), 918) > 0.05 else ("azul", 0)
        if 113 <= z < 114:
            return ("ambar", 1)
        if rnd(i, 919) < 0.18 and z < 104 and rnd(i, int(z), 920) < 0.6:
            return ("creme", 1)  # escorrido
        return ("branco", 2) if k == "side" else ("branco", 1)
    b = [Box(0, 0, COB_Z0, CELL, CELL, COB_Z1, m)]
    if luz:
        def lamp(k, L, A, z):
            if k == "top":
                return ("conc", 3)
            return ("branco", 2) if z < COB_Z0 - 1 else ("conc", 3)
        b.append(Box(3, 10, COB_Z0 - 4, 13, 15, COB_Z0, lamp))
    return b


def ilha_bombas_boxes():
    """Ilha das bombas (5 x 2 células): concreto com borda zebrada e protetores nas pontas."""
    def m(k, L, A, z):
        if k == "top":
            r = rnd(int(L), int(A), 921)
            if (L - 40) ** 2 + ((A - 16) * 2) ** 2 < 30 and r < 0.7:
                return ("asf", 2)  # mancha de combustível
            return ("conc", 3) if r > 0.08 else ("conc", 2)
        return hazard(L if k == "side" else A, z)
    b = [Box(4, 6, 0, 76, 26, Z_ILHA, m), Box(0, 9, 0, 80, 23, Z_ILHA, m)]
    for l in (4, 76):
        b += cyl(l, 16, 2.4, Z_ILHA, Z_ILHA + 20, cyl_mat("ambar", 1, l, 2.4, bands=(Z_ILHA + 14,), band=("asf", 1)))
    return b


def bomba_boxes(orient="x", mangueira=False):
    """Bomba de combustível sobre a ilha (elevação Z_ILHA), visor e bicos na face +A."""
    zb = Z_ILHA

    def body(k, L, A, z):
        if k == "top":
            return ("conc", 3)
        if z < zb + 4:
            return ("asf", 2)
        if k == "side":
            if zb + 30 <= z < zb + 40 and 4 <= L < 12:  # visor
                if L < 4.6 or L >= 11.4 or z < zb + 30.6 or z >= zb + 39.4:
                    return ("conc", 3)
                txt = "0,00" if z >= zb + 35 else "12,4"
                u = L if orient == "x" else 16 - L
                if text_on(txt, u - 4.5, (zb + 39 if z >= zb + 35 else zb + 34) - z):
                    return ("ambar", 1)
                return ("escuro", 0)
            if zb + 22 <= z < zb + 27 and 5 <= L < 11:
                return ("asf", 1) if int(L) % 2 else ("conc", 2)  # teclado
            if zb + 8 <= z < zb + 18 and (3 <= L < 5 or 11 <= L < 13):
                if mangueira and L >= 11:
                    return ("escuro", 0)  # suporte vazio
                return ("asf", 0) if z >= zb + 15 else ("asf", 1)  # bicos no suporte
            if zb + 42 <= z < zb + 44:
                return ("ambar", 1)
        r = rnd(int(L), int(A), int(z), 922)
        if r < 0.05:
            return ("creme", 1)
        return ("branco", 2) if k == "side" else ("branco", 1)

    def topo(k, L, A, z):
        if k == "top":
            return ("conc", 3)
        return ("azul", 1) if z < zb + 50 else ("conc", 3)
    b = [Box(3, 10, zb, 13, 22, zb + 44, body), Box(2, 9, zb + 44, 14, 23, zb + 51, topo)]
    hose = ("escuro", 1)
    b.append(Box(3, 22, zb + 12, 4, 23, zb + 30, hose))  # mangueira da esquerda (laço)
    b.append(Box(3, 22, zb + 6, 4, 25, zb + 7, hose))
    b.append(Box(3, 24, zb + 6, 4, 25, zb + 12, hose))
    if mangueira:  # a da direita saiu do suporte e desce para o chão (+A)
        b.append(Box(12, 22, zb + 2, 13, 23, zb + 30, hose))
        b.append(Box(12, 23, zb + 1, 13, 26, zb + 2, hose))
        b.append(Box(12, 26, 0, 13, 32, 2, hose))
    else:
        b.append(Box(12, 22, zb + 12, 13, 23, zb + 30, hose))
        b.append(Box(12, 22, zb + 6, 13, 25, zb + 7, hose))
        b.append(Box(12, 24, zb + 6, 13, 25, zb + 12, hose))
    return b


def mangueira_chao_boxes():
    """Mangueira largada no chão com o bico (continua a da bomba; começa em A 0)."""
    b = []
    pts = [(12.5, 0), (13, 6), (16, 12), (22, 16), (30, 18), (38, 16), (44, 18)]
    for (l0, a0), (l1, a1) in zip(pts, pts[1:]):
        n = int(max(abs(l1 - l0), abs(a1 - a0)) * 2) + 1
        for q in range(n):
            t = q / n
            l, a = l0 + (l1 - l0) * t, a0 + (a1 - a0) * t
            b.append(Box(l - 0.6, a - 0.6, 0, l + 0.6, a + 0.6, 1.6, ("escuro", 1)))
    b.append(Box(44, 16.5, 0, 50, 19.5, 2.5, lambda k, L, A, z: ("conc", 3) if L > 47 else ("asf", 1)))  # bico
    b.append(Box(50, 17.5, 0.5, 54, 18.5, 1.5, ("conc", 2)))
    b.append(Box(46, 19.5, 0, 48, 21, 1.5, ("asf", 1)))  # gatilho
    return b


def placa_precos_boxes(orient):
    """Placa alta do posto (4 células): nome em 2 linhas e preços em âmbar (um dígito caído)."""
    n = 64
    nome = TEXTO_POSTO.split(" ", 1)

    def board(k, L, A, z):
        u = L if orient == "x" else n - L
        if k != "side":
            return ("conc", 3) if k == "top" else ("azul", 0)
        if u < 2 or u >= n - 2 or z < 98 or z >= 176:
            return ("conc", 3)
        if z >= 140:
            for q, ln in enumerate(nome):
                w = text_width(ln, 2)
                if text_on_pt(ln, u - (n / 2 - w / 2), (171 - q * 14) - z, 2):
                    return ("branco", 2)
            if 140 <= z < 141:
                return ("ambar", 1)
            return ("azul", 1) if rnd(int(L), int(z), 923) > 0.04 else ("azul", 0)
        for q, (comb, preco) in enumerate(PRECOS):
            zt = 134 - q * 12
            if zt - 8 <= z < zt + 2:
                if text_on_pt(comb, u - 5, zt - z):
                    return ("branco", 2)
                if 38 <= u < 60:
                    pv = preco if q != 1 else preco[:-1] + " "  # dígito queimado
                    if text_on(pv, u - 42, zt - z):
                        return ("ambar", 2)
                    return ("escuro", 0)
        return ("asf", 1)
    leg = metal_rust("conc", 1, 924, 0.06)
    return [Box(14, 6, 0, 18, 10, 98, leg), Box(46, 6, 0, 50, 10, 98, leg),
            Box(0, 7, 96, n, 11, 178, board), Box(10, 4, 0, 54, 12, 3, ("conc", 2))]


def wall_loja_ext(tipo, o="x"):
    """Fachada da loja: bloco aparente embaixo, pintura creme, vitrine, porta de vidro, platibanda."""
    def m(k, L, A, z):
        i, zi = int(L), int(z)
        if k != "side":
            return ("conc", 3) if k == "top" else ("creme", 2)
        if z >= LOJA_H - 2:
            return ("conc", 3)  # rufo
        if z >= 66:
            if 68 <= z < 70 or LOJA_H - 7 <= z < LOJA_H - 5:
                return ("azul", 1)
            return ("creme", 3) if rnd(i, zi, 925) > 0.08 else ("creme", 2)
        if tipo in ("vitrine", "vitrine_cartaz", "vitrine_quebrada"):
            if z < 6 or z >= 63 or L < 1:
                return ("conc", 3)  # caixilho (montante em L 0, contínuo de célula em célula)
            if 44 <= z < 45:
                return ("conc", 3)
            if tipo == "vitrine_cartaz" and 3 <= L < 11 and 18 <= z < 38:  # cartaz colado por dentro
                if L < 3.6 or L >= 10.4 or z < 18.6 or z >= 37.4:
                    return ("creme", 2)
                if z >= 29:
                    return ("ambar", 2) if not (31 <= z < 35 and 5 <= L < 9) else ("asf", 1)
                return ("asf", 3) if int(z) % 3 == 0 and 4 <= L < 10 else ("creme", 3)
            c = window_glass(L, z, 1, 16, 6, 63, curtain=False, broken=tipo == "vitrine_quebrada", seed=i + 3)
            if c in (("vidro", 0), ("vidro", 1)) and int(z) % 11 == 0 and z < 40:
                return ("asf", 1)  # prateleiras lá dentro
            return c
        if tipo == "porta" and 1 <= L < 15 and DOOR_H + 2 <= z < DOOR_H + 8:  # placa 24H sobre a porta
            if L < 1.6 or L >= 14.4 or z < DOOR_H + 2.6 or z >= DOOR_H + 7.4:
                return ("conc", 3)
            return ("ambar", 1) if text_on("24H", (L if o == "x" else 16 - L) - 2.5, DOOR_H + 6.5 - z) else ("escuro", 0)
        if tipo == "porta" and 2 <= L < 14 and z < DOOR_H + 2:
            if L < 3 or L >= 13 or z >= DOOR_H:
                return ("conc", 3)
            if 27 <= z < 29:
                return ("conc", 4)  # barra
            return window_glass(L, z, 3, 13, 0, DOOR_H, curtain=False)
        if tipo == "porta_fundos" and 2 <= L < 14 and z < DOOR_H + 2:
            if L < 3 or L >= 13 or z >= DOOR_H:
                return ("conc", 1)
            if 27 <= z < 29 and 4 <= L < 12:
                return ("conc", 4)
            return ("conc", 2) if rnd(i, zi, 926) > 0.1 else ("terra", 2)
        if z < 20:
            if zi % 5 == 0 or (i + (zi // 5) * 4) % 8 == 0:
                return ("conc", 1)  # bloco aparente
            return ("conc", 2) if rnd(i, zi, 927) > 0.15 else ("creme", 1)
        if 20 <= z < 22:
            return ("azul", 1)
        if z < 30 and rnd(i, zi, 928) < (30 - z) / 20:
            return ("creme", 1)
        return ("creme", 3) if rnd(i, zi, 929) > 0.05 else ("creme", 2)
    return m


def wall_loja_int(tipo):
    """Parede da loja por dentro: barrado azul, filete âmbar, pintura clara; 'cartazes'."""
    def m(k, L, A, z):
        i, zi = int(L), int(z)
        if k != "side":
            return ("creme", 2)
        if z < 4:
            return ("asf", 2)  # rodapé de borracha
        if z >= LOJA_INT_H - 3:
            return ("conc", 3)
        if 24 <= z < 26:
            return ("ambar", 1)
        if z < 24:
            return ("azul", 1) if rnd(i, zi, 931) > 0.06 else ("azul", 0)
        if tipo == "cartazes":
            if 2 <= L < 8 and 32 <= z < 56:
                if L < 2.6 or L >= 7.4 or z < 32.6 or z >= 55.4:
                    return ("creme", 2)
                if 46 <= z < 52:
                    return ("ambar", 0) if int(L) % 2 else ("asf", 1)  # título
                return ("ambar", 2) if z >= 40 else (("branco", 2) if int(z) % 3 else ("asf", 3))
            if 9 <= L < 15 and 36 <= z < 52:
                if (L - 12) ** 2 + (z - 45) ** 2 < 6:
                    return ("laranja", 1)
                return ("branco", 2) if z >= 40 else ("azul", 1)
        if rnd(i, zi // 2, 932) < 0.04 or (z < 40 and rnd(i, zi, 933) < (40 - z) / 120):
            return ("creme", 2)  # encardido
        return ("creme", 3)
    return m


def loja_feature(tipo, L, z):
    """Tipos de parede só da loja (face +A); None = parede lisa."""
    if tipo == "porta_fundos":
        if 2 <= L < 14 and z < DOOR_H + 1:
            if L < 3 or L >= 13 or z >= DOOR_H:
                return ("conc", 1)
            if 27 <= z < 29 and 4 <= L < 12:
                return ("conc", 4)  # barra antipânico
            if z < 6:
                return ("conc", 3)
            return ("conc", 2) if rnd(int(L), int(z), 934) > 0.06 else ("conc", 1)
        if 4 <= L < 12 and 62 <= z < 68:  # placa de saída (verde, seta)
            if (z - 65) ** 2 * 3 + 0 < 4 and 5 <= L < 10 or (L >= 8 and abs(z - 65) < 11 - L):
                return ("branco", 2)
            return ("verde", 4)
        return None
    if tipo == "janela_interna":
        if not (1 <= L < 15 and 26 <= z < 60):
            return None
        if z < 28 or z >= 58 or L < 2 or L >= 14:
            return ("conc", 3)
        if z >= 47:
            return ("creme", 2) if int(z) % 2 else ("creme", 3)  # persiana meio fechada
        if (L * 2 + (58 - z)) % 13 < 1.3:
            return ("vidro", 2)
        if 30 <= z < 40 and (3 <= L < 6 or 9 <= L < 12):
            return ("asf", 1)  # silhuetas (prateleiras / mesa)
        return ("vidro", 0) if z < 38 else ("vidro", 1)
    if tipo in ("vitrine_noite", "vitrine_dia"):
        if z >= 64 or L < 1:
            return ("conc", 3) if z < 66 or L < 1 else None
        if z < 6:
            return ("conc", 3)
        if 44 <= z < 45:
            return ("conc", 3)
        return win_light(L, z, 1, 16, 6, 64, tipo[8:], seed=5)
    if tipo == "porta_vidro":
        if not (2 <= L < 14 and z < DOOR_H + 1):
            return None
        if L < 3 or L >= 13 or z >= DOOR_H:
            return ("conc", 3)
        if 10.5 <= L < 11.5 and 20 <= z < 40:
            return ("conc", 4)  # puxador
        if z < 5:
            return ("conc", 3)
        return win_light(L, z, 3, 13, 5, DOOR_H, "dia", seed=6)
    return None


LOJA_TIPOS_NOVOS = ("porta_fundos", "janela_interna", "vitrine_noite", "vitrine_dia", "porta_vidro", "cartazes")


def loja_int_boxes(acab, tipo, o):
    if tipo not in LOJA_TIPOS_NOVOS:
        return int_wall_boxes("loja", acab, tipo, o)
    base = wall_loja_int("cartazes") if tipo == "cartazes" else int_finish("loja", acab)

    def m(k, L, A, z):
        if k == "side":
            c = loja_feature(tipo, L, z)
            if c:
                return c
        return base(k, L, A, z)
    return [Box(0, 0, 0, CELL, WALL_T, LOJA_INT_H, m)]


def corner_loja_ext_boxes():
    face = wall_loja_ext("lisa")

    def m(k, L, A, z):
        if k == "top":
            return face("top", L, A, z)
        return face("side", (L if k == "side" else A) + 6, A, z)
    return [Box(0, 0, 0, WALL_T, WALL_T, LOJA_H, m)]


def telhado_loja_boxes(seed, dirty=False):
    mat = roof_flat_boxes(seed, dirty)[0].mat
    return [Box(0, 0, LOJA_ROOF - 4, CELL, CELL, LOJA_ROOF, mat)]


def letreiro_loja_boxes(orient, n_cel=8):
    """Faixa CONVENIÊNCIA presa na platibanda (na frente da parede, A 4..6)."""
    n = n_cel * CELL
    s = "CONVENIÊNCIA"

    def band(k, L, A, z):
        u = L if orient == "x" else n - L
        if k != "side":
            return ("azul", 0)
        if z < 70 or z >= 86 or u < 1 or u >= n - 1:
            return ("conc", 3)
        w = text_width(s, 2)
        uu = (L - (n / 2 - w / 2)) if orient == "x" else ((n / 2 + w / 2) - L)
        if text_on_pt(s, uu, 81 - z, 2):
            return ("branco", 2) if rnd(int(L), int(z), 935) > 0.06 else ("creme", 2)
        return ("azul", 1)
    return [Box(0, WALL_T, 68, n, WALL_T + 2, 88, band)]


def compressor_ar_boxes():
    def m(k, L, A, z):
        if k == "top":
            return ("conc", 3)
        if k == "side":
            if 26 <= z < 33 and 3 <= L < 13:
                return ("branco", 2) if not text_on("AR", L - 5, 31 - z) else ("azul", 0)
            if (L - 8) ** 2 + (z - 19) ** 2 < 6:
                return ("branco", 2) if (L - 8) ** 2 + (z - 19) ** 2 > 1 else ("asf", 0)  # manômetro
        r = rnd(int(L), int(A), int(z), 936)
        if r < 0.07:
            return ("terra", 2)
        return ("azul", 1) if k == "side" else ("azul", 0)
    b = [Box(2, 3, 0, 14, 13, 2, ("conc", 1)), Box(4, 5, 2, 12, 11, 34, m), Box(3.5, 4.5, 34, 12.5, 11.5, 36, ("conc", 3))]
    hose = ("escuro", 1)
    b.append(Box(12, 7, 8, 13, 8, 26, hose))  # mangueira enrolada no gancho
    b += [Box(12, 6, 24, 15, 9, 25, hose), Box(14, 6, 10, 15, 9, 25, hose), Box(12, 6, 10, 15, 9, 11, hose)]
    return b


def lixeira_posto_boxes():
    def m(k, L, A, z):
        if k == "side" and 14 <= z < 20 and 4 <= L < 12:
            return ("escuro", 0)  # boca
        r = rnd(int(L), int(A), int(z), 937)
        if r < 0.06:
            return ("terra", 2)
        return ("azul", 1) if k != "end" else ("azul", 0)
    return [Box(3, 3, 0, 13, 13, 24, m), Box(2, 2, 24, 14, 14, 27, ("conc", 3)), Box(4, 4, 27, 12, 12, 29, ("conc", 2)),
            Box(5, 13, 5, 11, 15, 12, lambda k, L, A, z: ("branco", 2) if k != "top" else ("conc", 3))]  # toalhas


def balde_rodo_boxes():
    b = cyl(7, 8, 4, 0, 9, cyl_mat("azul", 1, 7, 4, top=("vidro", 1)))
    b.append(Box(9, 7.5, 9, 10, 8.5, 30, ("conc", 2)))  # cabo
    b.append(Box(8, 5, 29, 11, 11, 32, ("asf", 1)))  # rodo
    return b


def bau_gelo_boxes(orient):
    """Baú de gelo da loja (2 células): portas, GELO em azul, condensação."""
    def m(k, L, A, z):
        u = L if orient == "x" else 32 - L
        if k == "top":
            return ("conc", 3) if int(L) % 4 else ("conc", 2)
        if z < 3:
            return ("asf", 2)
        if k == "side":
            if 30 <= z < 42 and 1 <= u < 31:
                w = text_width("GELO", 2)
                if text_on("GELO", u - (16 - w / 2), 40 - z, 2):
                    return ("azul", 1)
                return ("branco", 2)
            if 15.5 <= u < 16.5:
                return ("conc", 2)  # junta das portas
            if 22 <= z < 25 and (12 <= u < 14 or 18 <= u < 20):
                return ("conc", 4)  # puxadores
            if 5 <= z < 14 and rnd(int(L), int(z), 938) < 0.25:
                return ("vidro", 2)
        return ("branco", 1) if k == "side" else ("conc", 3)
    return [Box(1, 2, 0, 31, 14, 44, m), Box(2, 0, 0, 6, 2, 2, ("escuro", 1))]


# --- loja por dentro ---

def gondola_boxes(saqueada=False, seed=941):
    """Gôndola dupla (3 células): 4 prateleiras dos 2 lados, produtos coloridos; saqueada: vazia."""
    n = 48
    b = [Box(0, 2, 0, n, 14, 4, ("asf", 2)), Box(0, 7, 4, n, 9, 44, lambda k, L, A, z: ("conc", 3) if int(L + z) % 3 else ("conc", 2))]

    def borda(k, L, A, z):
        if k == "top":
            return ("conc", 4)
        return ("ambar", 1) if int(L) % 8 in (2, 3) else ("branco", 2)  # etiquetas de preço
    for zs in (4, 14, 24, 34):
        b.append(Box(0, 2, zs, n, 14, zs + 1.2, borda))
        for lado, (a0, a1) in enumerate(((9.3, 13.5), (2.5, 6.7))):
            l = 0.5
            q = 0
            while l < n - 3:
                q += 1
                w = 2.5 + int(rnd(seed, zs, lado, q, 1) * 3)
                r = rnd(seed, zs, lado, q, 2)
                vazio = r < (0.65 if saqueada else 0.08)
                if not vazio:
                    c = CORES_PRODUTO[int(rnd(seed, zs, lado, q, 3) * len(CORES_PRODUTO))]
                    h = 4 + int(rnd(seed, zs, lado, q, 4) * 5)
                    if saqueada and rnd(seed, zs, lado, q, 5) < 0.3:  # caído de lado
                        b.append(Box(l, a0, zs + 1.2, min(n, l + h), a1, zs + 1.2 + w * 0.7,
                                     lambda k, L, A, z, c=c: (c[0], c[1] - (k == "end"))))
                        l += h + 0.5
                        continue
                    b.append(Box(l, a0, zs + 1.2, l + w - 0.4, a1, zs + 1.2 + h,
                                 lambda k, L, A, z, c=c, h=h, zs=zs: (c[0], c[1] - 1) if (k == "side" and int(z - zs) == int(h / 2)) else c))
                l += w
    b.append(Box(n - 1.5, 2, 4, n, 14, 46, lambda k, L, A, z: ("azul", 1) if z < 40 else ("branco", 2)))  # ponta
    b.append(Box(-0.01, 2, 4, 1.5, 14, 46, ("azul", 1)))
    return b


def gondola_tombada_boxes(seed=944):
    b = [Box(0, 4, 0, 48, 18, 3, ("conc", 3)), Box(0, 18, 0, 48, 22, 6, ("asf", 2))]
    for a in (6, 10, 14):
        b.append(Box(0, a, 3, 48, a + 1, 11, ("conc", 4)))
    b.append(Box(46.5, 4, 0, 48, 22, 12, ("azul", 1)))
    for q in range(18):
        l, a = rnd(seed, q, 1) * 44, 22 + rnd(seed, q, 2) * 18
        c = CORES_PRODUTO[int(rnd(seed, q, 3) * len(CORES_PRODUTO))]
        w = 2 + rnd(seed, q, 4) * 3
        b.append(Box(l, a, 0, l + w, a + 2.5, 2 + rnd(seed, q, 5) * 2, lambda k, L, A, z, c=c: (c[0], c[1] - (k != "top"))))
    return b


def geladeira_bebidas_boxes(orient="x", aberta=False, seed=945):
    """Geladeira de bebidas com 2 portas de vidro (2 células, encostar na parede)."""
    def garrafas(L, z, z0, vazio):
        """Garrafas em 5 prateleiras; L local da porta."""
        if int(z - z0) % 11 == 0:
            return ("conc", 3)  # prateleira
        sl = int((z - z0) // 11)
        col = int(L // 3)
        if rnd(seed, sl, col, 1) < vazio:
            return ("escuro", 1) if aberta else ("vidro", 0)
        c = [("verde", 3), ("ambar", 1), ("azul", 2), ("branco", 2), ("laranja", 1), ("vidro", 2)][int(rnd(seed, sl, col, 2) * 6)]
        hz = (z - z0) % 11
        if L % 3 < 0.6 or (hz > 7 and abs(L % 3 - 1.6) > 0.6):
            return ("escuro", 1)
        return c

    def m(k, L, A, z):
        if k == "top":
            return ("conc", 3)
        if z >= 62:
            if k == "side" and 64 <= z < 70:
                return ("branco", 2) if text_on("BEBIDAS", (L if orient == "x" else 32 - L) - 2.5, 69 - z) else ("azul", 1)
            return ("azul", 1)
        if z < 4:
            return ("asf", 1)
        if k != "side":
            return ("conc", 2)
        u = L % 16
        if u < 1.2 or u >= 14.8 or z < 5 or z >= 60:
            return ("conc", 4)  # caixilho
        if 12.5 <= u < 13.5 and 22 <= z < 44 and L < 16:
            return ("conc", 3)  # puxador
        if 2.5 <= u < 3.5 and 22 <= z < 44 and L >= 16 and not aberta:
            return ("conc", 3)
        c = garrafas(u, z, 5, 0.6 if (aberta and L >= 16) else 0.15)
        if not (aberta and L >= 16) and (L + (60 - z)) % 15 < 1.6:
            return ("vidro", 2)  # reflexo
        return c
    b = [Box(0, 0, 0, 32, 14, 72, m)]
    if aberta:
        def porta(k, L, A, z):
            if k == "top":
                return ("conc", 4)
            if A < 15.2 or A >= 27.8 or z < 5 or z >= 60:
                return ("conc", 4)
            return ("vidro", 2) if (A + z) % 12 < 1.5 else ("vidro", 1)
        b.append(Box(30.5, 14, 4, 32, 28, 61, porta))
    return b


def balcao_loja_boxes(ponta=False):
    def body(k, L, A, z):
        if z < 3:
            return ("asf", 1)
        if k == "side":
            if int(L) % 8 == 0 or 14 <= z < 15:
                return ("marrom", 1)
            return ("marrom", 2) if rnd(int(L), int(z), 946) > 0.07 else ("terra", 2)
        if k == "end" and ponta:
            return ("marrom", 2) if int(A) % 6 else ("marrom", 1)
        return ("marrom", 1)

    def tampo(k, L, A, z):
        if k == "top":
            return ("creme", 3) if rnd(int(L), int(A), 947) > 0.1 else ("creme", 2)
        return ("conc", 3)
    return [Box(0, 3, 0, CELL, 13, Z_BALCAO - 2, body), Box(0, 2, Z_BALCAO - 2, CELL, 14, Z_BALCAO, tampo)]


def caixa_loja_boxes():
    """Caixa registradora da loja com a gaveta aberta (só um curativo dentro, decisão 50)."""
    zb = Z_BALCAO

    def gaveta(k, L, A, z):
        if k != "top":
            return ("asf", 2)
        if 5 <= L < 10 and 11.5 <= A < 13.5:  # curativo
            return ("creme", 1) if 6.8 <= L < 8.2 else ("creme", 3)
        if int(L) % 3 == 0 or A < 10.6:
            return ("asf", 1)  # divisórias
        return ("asf", 0)
    return [Box(3, 3, zb, 13, 10, zb + 5, lambda k, L, A, z: ("asf", 2) if k == "top" else ("asf", 1)),
            Box(4, 3.5, zb + 5, 12, 5.5, zb + 6, ("asf", 1)),
            Box(6, 4, zb + 6, 10, 5, zb + 12, lambda k, L, A, z: ("vidro", 1) if k == "side" else ("asf", 1)),
            Box(3, 10, zb, 13, 15, zb + 3, gaveta)]


def expositor_balas_boxes():
    zb = Z_BALCAO

    def degrau(k, L, A, z):
        if k == "top":
            c = CORES_PRODUTO[int(L // 2.5) % len(CORES_PRODUTO)]
            return c if rnd(int(L // 2.5), int(z), 948) > 0.35 else ("asf", 3)  # caixas faltando
        return ("conc", 2)
    return [Box(2, 3, zb, 14, 13, zb + 3, degrau), Box(2, 3, zb + 3, 14, 10, zb + 6, degrau),
            Box(2, 3, zb + 6, 14, 7, zb + 9, degrau)]


def prateleira_cigarros_boxes(orient="x", seed=949):
    """Armário atrás do balcão (3 células): gaveteiro embaixo, maços em cima (muitos faltando)."""
    n = 48

    def rack(k, L, A, z):
        if k == "top":
            return ("marrom", 2)
        if k == "side":
            if z >= 66:
                return ("branco", 2) if text_on("TABACARIA", (L if orient == "x" else 48 - L) - 6.5, 70 - z) else ("azul", 1)
            zz = z - 30
            if zz < 0:
                return ("marrom", 1)
            if int(zz) % 6 == 0:
                return ("marrom", 1)  # prateleira
            col = int(L // 3)
            sl = int(zz // 6)
            if rnd(seed, col, sl) < 0.45 or L % 3 < 0.5:
                return ("escuro", 1)  # vazio (saque)
            c = [("branco", 2), ("creme", 3), ("ambar", 1), ("azul", 2), ("verde", 4), ("conc", 3)][int(rnd(seed, col, sl, 1) * 6)]
            return c if zz % 6 > 2 else ("branco", 2)
        return ("marrom", 1)

    def base(k, L, A, z):
        if k == "side":
            if int(L) % 16 == 0 or int(z) in (12, 13):
                return ("marrom", 0)
            if 6 <= L % 16 < 10 and 18 <= z < 19:
                return ("conc", 3)
            return ("marrom", 2)
        return ("marrom", 3) if k == "top" else ("marrom", 1)
    return [Box(0, 0, 0, n, 10, 26, base), Box(0, 0, 30, n, 6, 72, rack), Box(0, 0, 26, n, 3, 30, ("marrom", 1))]


def revisteiro_boxes(seed=950):
    def revistas(k, L, A, z):
        if k != "side":
            return ("conc", 2)
        col = int(L // 5)
        if L % 5 < 0.6:
            return ("conc", 1)
        if rnd(seed, col, int(z // 10)) < 0.3:
            return ("conc", 1)  # faltando
        c = CORES_PRODUTO[int(rnd(seed, col, int(z // 10), 1) * len(CORES_PRODUTO))]
        return ("branco", 2) if int(z) % 10 == 7 else c
    b = [Box(0, 4, 0, 32, 12, 2, ("conc", 1))]
    for q, (a0, z0) in enumerate(((9, 4), (6.5, 14), (4, 24))):
        b.append(Box(1, a0, z0, 31, a0 + 3, z0 + 9, revistas))
    b.append(Box(0, 3, 0, 1, 5, 34, ("conc", 1)))
    b.append(Box(31, 3, 0, 32, 5, 34, ("conc", 1)))
    return b


def estacao_cafe_boxes():
    zb = Z_BALCAO
    b = balcao_loja_boxes() + [Box(b0.l0 + CELL, b0.a0, b0.z0, b0.l1 + CELL, b0.a1, b0.z1, b0.mat) for b0 in balcao_loja_boxes()]

    def maq(k, L, A, z):
        if k == "side" and zb + 10 <= z < zb + 14 and 5 <= L < 11:
            return ("ambar", 0) if int(L) % 2 else ("escuro", 0)
        return ("asf", 1) if k != "top" else ("asf", 2)
    b.append(Box(3, 3, zb, 13, 10, zb + 18, maq))
    for l in (4, 9):
        b.append(Box(l, 10, zb, l + 3, 13, zb + 5, lambda k, L, A, z: ("marrom", 0) if z < zb + 2 else ("vidro", 1)))
    b += cyl(20, 7, 2, zb, zb + 8, cyl_mat("branco", 1, 20, 2))  # copos empilhados
    b += cyl(25, 6, 2, zb, zb + 5, cyl_mat("branco", 1, 25, 2))
    b.append(Box(22, 9, zb, 30, 13, zb + 0.6, lambda k, L, A, z: ("marrom", 0) if (L - 26) ** 2 + (A - 11) ** 2 < 5 else None))
    b.append(Box(27, 3, zb, 31, 7, zb + 3, ("branco", 2)))  # sachês
    return b


def fardos_agua_boxes():
    def m(k, L, A, z):
        if k == "top":
            return ("azul", 2) if (int(L) % 3 == 1 and int(A) % 3 == 1) else ("vidro", 2)
        if int(z) % 6 in (2, 3):
            return ("azul", 1)  # rótulo
        return ("vidro", 2) if int(L + A) % 3 else ("vidro", 1)
    return [Box(2, 2, 0, 14, 14, 6, m), Box(2, 2, 6, 14, 14, 12, m), Box(3, 3, 12, 13, 13, 18, m)]


def cesta_compras_boxes():
    def m(k, L, A, z):
        if k != "top" and int(L + z) % 2 == 0 and 1 <= z < 5:
            return ("azul", 0)
        return ("azul", 1) if k != "top" else ("azul", 2)
    return [Box(3, 4, 0, 13, 12, 6, m), Box(4, 5, 0.5, 12, 11, 1, ("ambar", 2)),
            Box(5, 7.5, 6, 11, 8.5, 8, ("asf", 1))]


# --- sala do gerente ---

def mesa_escritorio_boxes():
    z = Z_MESA_ESC
    wood3 = lambda k, L, A, zz: wood(k, L, A, zz, 2)
    b = [Box(0, 1, z - 2, 32, 15, z, wood3), Box(1, 2, 0, 3, 14, z - 2, wood3), Box(3, 2, 4, 21, 3, z - 2, wood3)]

    def gav(k, L, A, zz):
        if k == "side" and int(zz) in (8, 16):
            return ("marrom", 0)
        if k == "side" and 25 <= L < 28 and int(zz) in (5, 12, 20):
            return ("conc", 3)
        return wood(k, L, A, zz, 2)
    b.append(Box(22, 2, 0, 31, 14, z - 2, gav))
    b.append(Box(23, 14, 9, 30, 19, 15, lambda k, L, A, zz: ("creme", 3) if k == "top" and L > 24 else ("marrom", 2)))  # gaveta aberta
    # monitor de tubo, teclado, papéis, caneca
    b.append(Box(4, 2, z, 13, 10, z + 9, lambda k, L, A, zz: ("vidro", 0) if (k == "side" and 5 <= L < 12 and z + 2 <= zz < z + 8) else ("creme", 2)))
    b.append(Box(4, 11, z, 13, 14, z + 1, lambda k, L, A, zz: ("creme", 3) if k == "top" and int(L + A) % 2 else ("creme", 2)))
    for q, (l, a, ang) in enumerate(((16, 4, 0), (20, 8, 1), (26, 3, 0))):
        b.append(Box(l, a, z, l + 5, a + 6, z + 0.6 + q * 0.3, lambda k, L, A, zz, q=q: ("branco", 2) if int(A) % 2 or q == 1 else ("asf", 3)))
    b += cyl(29, 11, 1.6, z, z + 4, cyl_mat("ambar", 1, 29, 1.6, top=("marrom", 0)))
    return b


def radio_comunicacao_boxes():
    """Rádio de comunicação sobre a mesa (elevação Z_MESA_ESC): visor âmbar, microfone de mesa."""
    z = Z_MESA_ESC

    def corpo(k, L, A, zz):
        if k == "top":
            return ("asf", 2)
        if k == "side":
            if 4 <= L < 9 and z + 2 <= zz < z + 4:
                return ("ambar", 2)  # visor
            if 10 <= L < 13 and z + 1 <= zz < z + 5:
                return ("asf", 0) if int(L + zz) % 2 else ("asf", 2)  # alto-falante
            if int(L) in (4, 6, 8) and z + 0.5 <= zz < z + 1.5:
                return ("conc", 3)  # botões
        return ("asf", 1)
    return [Box(3, 3, z, 14, 10, z + 6, corpo), Box(12, 4, z + 6, 13, 5, z + 20, ("asf", 0)),
            Box(3, 11, z, 7, 14, z + 1, ("asf", 1)), Box(4.5, 12, z + 1, 5.5, 13, z + 6, ("conc", 2)),
            Box(4, 11.5, z + 6, 6.5, 13.5, z + 8.5, ("asf", 2)), Box(7, 12, z, 12, 13, z + 0.6, ("escuro", 1))]


def cadeira_escritorio_boxes():
    estofo = lambda k, L, A, z: ("asf", 2) if k == "top" else ("asf", 1)
    return [Box(3, 7, 0, 13, 9, 1, ("asf", 1)), Box(7, 3, 0, 9, 13, 1, ("asf", 1)),
            Box(7.5, 7.5, 1, 8.5, 8.5, 12, ("conc", 2)), Box(3, 3, 12, 13, 13, 15, estofo),
            Box(3, 2, 15, 13, 4, 32, estofo), Box(2, 5, 17, 3, 12, 19, ("asf", 1)), Box(13, 5, 17, 14, 12, 19, ("asf", 1))]


def arquivo_boxes(aberto=False):
    def m(k, L, A, z):
        if k == "top":
            return ("conc", 3)
        if k == "side":
            if int(z) % 11 == 0:
                return ("conc", 0)
            if 6 <= L < 10 and int(z) % 11 == 8:
                return ("branco", 2)  # etiqueta
            if 7 <= L < 9 and int(z) % 11 == 5:
                return ("conc", 4)
        return ("conc", 2) if rnd(int(L), int(z), 951) > 0.05 else ("conc", 1)
    b = [Box(2, 0, 0, 14, 10, 44, m)]
    if aberto:
        def gav(k, L, A, z):
            if k == "top":
                return ("ambar", 1) if int(L) % 3 else ("creme", 3)  # pastas
            return ("conc", 2)
        b.append(Box(3, 10, 23, 13, 16, 32, gav))
    return b


def cofre_boxes():
    def m(k, L, A, z):
        if k == "top":
            return ("asf", 2)
        if k == "side":
            if 2.5 <= L < 13.5 and 3 <= z < 23 and (L < 3.2 or L >= 12.8 or z < 3.6 or z >= 22.4):
                return ("asf", 0)  # porta
            d = (L - 8) ** 2 + (z - 15) ** 2
            if d < 8:
                return ("conc", 3) if d > 2 else ("conc", 1)  # segredo
            if 6 <= L < 10 and 8 <= z < 9:
                return ("conc", 4)  # maçaneta
        return ("asf", 1)
    return [Box(2, 2, 0, 14, 14, 26, m)]


def quadro_avisos_boxes(orient="x"):
    """Quadro de avisos de cortiça (2 células, na célula da parede, elevação 30)."""
    def m(k, L, A, z):
        if k != "side":
            return ("marrom", 3)
        if L < 1 or L >= 31 or z < 31 or z >= 53:
            return ("marrom", 3)
        for q, (l0, z0, w, h, c) in enumerate(((3, 40, 8, 10, ("branco", 2)), (13, 42, 7, 9, ("creme", 3)),
                                                (22, 38, 7, 12, ("ambar", 2)), (6, 32, 10, 6, ("branco", 1)),
                                                (19, 32, 9, 5, ("azul", 2)))):
            if l0 <= L < l0 + w and z0 <= z < z0 + h:
                if q == 0 and 45 <= z < 50 and text_on("ESC", (L if orient == "x" else 32 - L) - (3.5 if orient == "x" else 17.5), 49 - z):
                    return ("asf", 1)
                if int(z - z0) % 2 == 0 and l0 + 1 <= L < l0 + w - 1 and z < z0 + h - 2:
                    return ("asf", 3)  # linhas de texto
                if abs(L - l0 - w / 2) < 0.6 and z >= z0 + h - 1:
                    return ("ambar", 0)  # tachinha
                return c
        return ("terra", 3) if rnd(int(L), int(z), 952) > 0.3 else ("terra", 2)
    return [Box(0, WALL_T, 30, 32, WALL_T + 1, 54, m)]


def catalog_posto(P, floor, obj, nat):
    """Peças da T-084 (no fim do catálogo; nenhuma peça existente muda)."""
    def decal(nome, nl, na, mat, desc, prio=1):
        obj(nome, prio, nl, na, 0, [Box(0, 0, 0, nl * CELL, na * CELL, 0, mat)], desc, contorno=False,
            camada="decoracao", solido=False, grupo="decoracao")

    def parede(nome, h, boxes, solido, desc, orients=("x", "y"), prio=1):
        P.append(dict(nome=nome, grupo="parede", camada="parede", prioridade=prio, nl=1, na=1, altura=h,
                      orients=orients, boxes=boxes, contorno=False, solido=solido, descricao=desc))

    # chão
    floor("chao_posto", 1, floor_posto(951), "Pátio de concreto do posto (placas de 1 célula)")
    floor("chao_posto_b", 1, floor_posto(952, oleo=True), "Pátio do posto com mancha de óleo")
    floor("chao_posto_c", 2, floor_posto(953, marcas=True), "Pátio do posto com marcas de pneu")
    floor("chao_gramado", 1, floor_gramado(954), "Gramado de casa aparado (faixas)")
    floor("chao_gramado_b", 1, floor_gramado(955, alto=True), "Gramado alto, sem cortar, com capim seco")
    floor("chao_asfalto_bueiro", 2, floor_bueiro(956), "Asfalto com tampa de bueiro")
    floor("chao_loja", 1, floor_loja(957), "Piso vinílico da loja de conveniência")
    floor("chao_loja_b", 1, floor_loja(958, sujo=True), "Piso da loja sujo de barro")
    floor("chao_escritorio", 1, floor_escritorio(959), "Carpete em placas da sala do gerente")

    # decalques
    decal("decal_mercadoria", 3, 3, decal_posto(961, 48, 48, "mercadoria"), "Mercadoria espalhada no chão (saque)")
    decal("decal_mercadoria_b", 2, 2, decal_posto(962, 32, 32, "mercadoria"), "Mercadoria espalhada (pouca)")
    decal("decal_sangue", 3, 3, decal_posto(963, 48, 48, "sangue"),
          "Rastro de gotas de sangue e mancha de mão (cor sangue, decisão 45)")
    decal("decal_combustivel", 3, 3, decal_posto(964, 48, 48, "combustivel"), "Poça de combustível com reflexo")

    # rua
    for nome, kind, color, seed, mud, ab, bag, tq, desc in (
            ("carro_g", "sedan", "cinza", 107, 0.15, ("dianteira",), 2, False, "Sedã cinza com a porta aberta e malas no teto"),
            ("carro_h", "perua", "azul", 108, 0.2, ("dianteira", "traseira"), 4, False,
             "Perua azul com as duas portas abertas e malas amarradas no bagageiro"),
            ("carro_i", "picape", "marrom", 109, 0.3, ("dianteira",), 3, False, "Picape marrom com a porta aberta e malas na caçamba"),
            ("carro_posto", "sedan", "creme", 110, 0.1, ("dianteira",), 0, True,
             "Sedã bege parado na bomba: porta aberta e tampa do tanque aberta")):
        obj(nome, 1, 7, 5, 40, car_boxes(kind, color, seed, mud, ab, bag, tq), desc + " (porta ocupa até A 70)", ("x", "y"))
    obj("barreira_concreto", 1, 4, 1, 24, barreira_concreto_boxes(), "Barreira de concreto (New Jersey) com faixa refletiva",
        ("x", "y"))
    obj("barreira_concreto_tombada", 1, 4, 2, 13, barreira_concreto_boxes(True), "Barreira de concreto tombada de lado",
        ("x", "y"))
    obj("barreira_plastico", 1, 2, 1, 30, barreira_plastico_boxes(), "Barreira plástica laranja e branca", ("x", "y"))
    obj("barreira_plastico_tombada", 1, 2, 2, 11, barreira_plastico_boxes(True), "Barreira plástica tombada",
        ("x", "y"), solido=False)
    obj("cavalete_policia", 1, 4, 1, 42, lambda o: cavalete_policia_boxes(o), "Cavalete da polícia (POLÍCIA)", ("x", "y"))
    obj("cavalete_policia_tombado", 1, 4, 3, 4, lambda o: cavalete_policia_boxes(o, True),
        "Cavalete da polícia caído no chão", ("x", "y"), solido=False)
    obj("placa_bem_vindo", 1, 6, 1, 80, placa_bem_vindo_boxes,
        "Placa BEM-VINDO A / ASHFORD em postes de madeira (texto em TEXTO_BEM_VINDO)", ("x", "y"))
    obj("poste_rua", 1, 1, 3, 128, poste_rua_boxes(), "Poste urbano com braço para a rua (+A) e luminária apagada",
        ("x", "y"), contorno=False)
    obj("hidrante", 1, 1, 1, 22, hidrante_boxes(), "Hidrante (amarelo âmbar, sem vermelho)")
    obj("caixa_correio", 1, 1, 1, 37, caixa_correio_boxes(), "Caixa de correio no poste, bandeira âmbar", ("x", "y"))
    obj("caixa_correio_aberta", 2, 2, 2, 37, caixa_correio_boxes(True), "Caixa de correio aberta com cartas no chão",
        ("x", "y"))
    obj("cerca_madeira", 1, 2, 1, 29, cerca_madeira_boxes(), "Cerca de estacas branca (módulo de 2 células, mourão no início)",
        ("x", "y"))
    obj("cerca_madeira_quebrada", 1, 2, 2, 29, cerca_madeira_boxes(True), "Cerca de estacas quebrada", ("x", "y"))
    obj("cerca_madeira_fim", 1, 1, 1, 29, [Box(0, 5, 0, 3, 9, 28, ("branco", 2)), Box(0, 5, 28, 3, 9, 29, ("branco", 1))],
        "Mourão que fecha a cerca de estacas", ("x", "y"))
    obj("mala_tombada", 1, 1, 1, 7, mala_tombada_boxes(), "Mala deitada no chão", solido=False)
    obj("mala_tombada_b", 2, 1, 1, 7, mala_tombada_boxes(("azul", 1), 917), "Mala azul deitada no chão", solido=False)
    obj("bolsa_viagem", 1, 2, 1, 9, bolsa_viagem_boxes(), "Bolsa de viagem largada, roupa para fora", solido=False)

    # posto
    obj("pilar_cobertura", 1, 1, 1, COB_Z0, pilar_cobertura_boxes(), "Pilar da cobertura das bombas (base zebrada)")
    obj("cobertura_posto", 1, 1, 1, COB_Z1, cobertura_posto_boxes(), "Cobertura das bombas (módulo; testeira branca e azul)",
        contorno=False, camada="telhado", solido=False, grupo="telhado", elevacao=COB_Z0)
    obj("cobertura_posto_b", 2, 1, 1, COB_Z1, cobertura_posto_boxes(suja=True), "Cobertura com poça e sujeira",
        contorno=False, camada="telhado", solido=False, grupo="telhado", elevacao=COB_Z0)
    obj("cobertura_posto_luz", 1, 1, 1, COB_Z1, cobertura_posto_boxes(luz=True),
        "Cobertura com luminária pendurada na borda +A (usar na borda da frente)", ("x", "y"), contorno=False,
        camada="telhado", solido=False, grupo="telhado", elevacao=COB_Z0 - 4)
    obj("ilha_bombas", 1, 5, 2, Z_ILHA + 20, ilha_bombas_boxes(), "Ilha das bombas (borda zebrada, protetores)", ("x", "y"))
    obj("bomba", 1, 1, 2, Z_ILHA + 51, lambda o: bomba_boxes(o), "Bomba de combustível (visor e bicos em +A)", ("x", "y"),
        elevacao=Z_ILHA, sobre="ilha_bombas")
    obj("bomba_mangueira", 1, 1, 2, Z_ILHA + 51, lambda o: bomba_boxes(o, True), "Bomba com um bico fora do suporte (mangueira desce para +A)",
        ("x", "y"), elevacao=Z_ILHA, sobre="ilha_bombas")
    obj("mangueira_chao", 1, 4, 2, 3, mangueira_chao_boxes(), "Mangueira e bico largados no chão (sai da bomba_mangueira)",
        ("x", "y"), solido=False)
    obj("placa_precos", 1, 4, 1, 178, placa_precos_boxes, "Placa alta do posto com nome e preços (TEXTO_POSTO, PRECOS)",
        ("x", "y"))
    obj("letreiro_loja", 1, 8, 1, 88, letreiro_loja_boxes, "Faixa CONVENIÊNCIA na platibanda (mesmas células da parede)",
        ("x", "y"), camada="sobreposicao", solido=False, elevacao=68)
    obj("compressor_ar", 1, 1, 1, 36, compressor_ar_boxes(), "Compressor de ar (AR) com mangueira enrolada")
    obj("lixeira_posto", 1, 1, 1, 29, lixeira_posto_boxes(), "Lixeira do posto com toalhas de papel")
    obj("balde_rodo", 2, 1, 1, 32, balde_rodo_boxes(), "Balde com rodo de limpar para-brisa", solido=False)
    obj("bau_gelo", 1, 2, 1, 44, bau_gelo_boxes, "Baú de gelo da loja (GELO)", ("x", "y"))
    # loja: paredes de fora e telhado
    for tipo, sol, desc in (("lisa", True, "lisa (bloco embaixo, pintura creme)"), ("vitrine", True, "vitrine de vidro"),
                            ("vitrine_cartaz", True, "vitrine com cartaz colado"),
                            ("vitrine_quebrada", True, "vitrine quebrada"), ("porta", False, "porta de vidro (24H)"),
                            ("porta_fundos", False, "porta de aço dos fundos")):
        parede(f"parede_loja_ext_{tipo}", LOJA_H, lambda o, t=tipo: [Box(0, 0, 0, CELL, WALL_T, LOJA_H, wall_loja_ext(t, o))], sol,
               f"Parede da loja de conveniência, face frente: {desc}")
    parede("canto_loja_ext", LOJA_H, corner_loja_ext_boxes(), True, "Pilar de canto externo da loja", orients=("-",))
    obj("telhado_loja", 1, 1, 1, LOJA_ROOF, telhado_loja_boxes(965), "Laje da loja (manta e brita)",
        contorno=False, camada="telhado", solido=False, grupo="telhado", elevacao=LOJA_ROOF - 4)
    obj("telhado_loja_b", 2, 1, 1, LOJA_ROOF, telhado_loja_boxes(966, True), "Laje da loja com poça e lixo",
        contorno=False, camada="telhado", solido=False, grupo="telhado", elevacao=LOJA_ROOF - 4)

    # loja por dentro: paredes cheias (fundo) e cortadas
    desc_t = {"lisa": "lisa", "porta": "porta fechada", "porta_aberta": "porta aberta (folha girada para dentro, +A)",
              "porta_banheiro": "porta do banheiro (placa WC)", "porta_fundos": "porta de aço dos fundos (placa verde de saída)",
              "janela_noite": "janela com luz de fora à noite (chuva)", "janela_dia": "janela com luz de fora de dia (nublado)",
              "janela_interna": "janela interna com persiana (sala do gerente <-> loja)",
              "vitrine_noite": "vitrine vista de dentro, noite (contínua de célula em célula)",
              "vitrine_dia": "vitrine vista de dentro, dia (contínua de célula em célula)",
              "porta_vidro": "porta de vidro da entrada vista de dentro", "cartazes": "cartazes de promoção"}
    for acab, tipo in [("", t) for t in desc_t] + [("azulejo", t) for t in ("lisa", "porta", "porta_aberta", "porta_banheiro")]:
        nome_t = tipo if not acab else (acab if tipo == "lisa" else f"{acab}_{tipo}")
        solido = not tipo.startswith("porta")
        parede(f"parede_loja_int_{nome_t}", LOJA_INT_H, lambda o, a=acab, t=tipo: loja_int_boxes(a, t, o), solido,
               f"Parede da loja cheia (fundo do interior){', azulejo' if acab else ''}: {desc_t[tipo]}")
    for corte, h in CORTE_H.items():
        alt = "meia altura" if corte == "meia" else "só o rodapé"
        parede(f"parede_loja_corte_{corte}", h, lambda o, c=corte: corte_boxes("loja", c), True,
               f"Parede da loja cortada ({alt}, {h} px): frente do mapa interno ou divisória")
        parede(f"parede_loja_corte_{corte}_porta", h, lambda o, c=corte: corte_boxes("loja", c, True), False,
               f"Parede da loja cortada ({alt}) com vão de porta e soleira")
        parede(f"canto_loja_corte_{corte}", h, corte_boxes("loja", corte, canto=True), True,
               f"Pilar que fecha o encontro de duas paredes cortadas da loja ({alt})", orients=("-",))

    # loja por dentro: objetos
    obj("gondola", 1, 3, 1, 46, gondola_boxes(), "Gôndola dupla com produtos (4 prateleiras dos dois lados)", ("x", "y"))
    obj("gondola_saqueada", 1, 3, 1, 46, gondola_boxes(True, 942), "Gôndola saqueada (quase vazia, produtos caídos)", ("x", "y"))
    obj("gondola_tombada", 1, 3, 3, 12, gondola_tombada_boxes(), "Gôndola tombada com produtos espalhados", ("x", "y"))
    obj("geladeira_bebidas", 1, 2, 1, 72, lambda o: geladeira_bebidas_boxes(o), "Geladeira de bebidas com 2 portas de vidro (BEBIDAS)",
        ("x", "y"))
    obj("geladeira_bebidas_aberta", 1, 2, 2, 72, lambda o: geladeira_bebidas_boxes(o, True, 946),
        "Geladeira de bebidas com a porta aberta e prateleiras saqueadas", ("x", "y"))
    obj("balcao_loja", 1, 1, 1, Z_BALCAO, balcao_loja_boxes(), "Balcão do caixa da loja (módulo, tampo em 28)", ("x", "y"))
    obj("balcao_loja_ponta", 1, 1, 1, Z_BALCAO, balcao_loja_boxes(True), "Ponta do balcão da loja (fecha em +L)", ("x", "y"))
    obj("caixa_loja", 1, 1, 1, Z_BALCAO + 12, caixa_loja_boxes(),
        "Caixa registradora com a gaveta aberta e só um curativo dentro (decisão 50)", elevacao=Z_BALCAO,
        sobre="balcao_loja", solido=False)
    obj("expositor_balas", 2, 1, 1, Z_BALCAO + 9, expositor_balas_boxes(), "Expositor de balas no balcão (faltando caixas)",
        elevacao=Z_BALCAO, sobre="balcao_loja", solido=False)
    obj("prateleira_cigarros", 1, 3, 1, 72, lambda o: prateleira_cigarros_boxes(o),
        "Armário de cigarros atrás do balcão (TABACARIA), maços faltando", ("x", "y"))
    obj("revisteiro", 1, 2, 1, 34, revisteiro_boxes(), "Revisteiro de arame com revistas", ("x", "y"))
    obj("estacao_cafe", 1, 2, 1, Z_BALCAO + 18, estacao_cafe_boxes(), "Bancada do café: máquina, jarras, copos e sachês",
        ("x", "y"))
    obj("fardos_agua", 1, 1, 1, 18, fardos_agua_boxes(), "Fardos de garrafas de água (estoque)")
    obj("cesta_compras", 1, 1, 1, 8, cesta_compras_boxes(), "Cesta de compras largada no chão", solido=False)
    # sala do gerente
    obj("mesa_escritorio", 1, 2, 1, Z_MESA_ESC + 9, mesa_escritorio_boxes(),
        "Mesa do gerente: monitor, teclado, papéis, caneca, gaveta aberta", ("x", "y"))
    obj("radio_comunicacao", 1, 1, 1, Z_MESA_ESC + 20, radio_comunicacao_boxes(),
        "Rádio de comunicação com microfone de mesa (mensagem oficial, decisão 50)", ("x", "y"),
        elevacao=Z_MESA_ESC, sobre="mesa_escritorio", solido=False)
    obj("cadeira_escritorio", 1, 1, 1, 32, cadeira_escritorio_boxes(), "Cadeira giratória do escritório", ("x", "y"))
    obj("arquivo", 1, 1, 1, 44, arquivo_boxes(), "Arquivo de aço de 4 gavetas", ("x", "y"))
    obj("arquivo_aberto", 1, 1, 1, 44, arquivo_boxes(True), "Arquivo com uma gaveta aberta (pastas)", ("x", "y"))
    obj("cofre", 1, 1, 1, 26, cofre_boxes(), "Cofre de aço com segredo (fechado)", ("x", "y"))
    obj("quadro_avisos", 1, 2, 1, 54, lambda o: quadro_avisos_boxes(o), "Quadro de avisos de cortiça com escala e recados",
        ("x", "y"), solido=False, elevacao=30)



# --------------------------------------------------------------------------------------
# Kit do bairro (T-094, decisão 56; roteiro 7.5): 7 casas com arquitetura distinta (paredes de
# fora por célula, telhados por módulo, chaminés, varandas), pátios (cercas, portões, varal,
# brinquedos, churrasqueira, galpão, lixeiras, caixas de correio), rua (faixa de pedestre,
# placas de rua, entrada de garagem), viatura da polícia e igreja por fora (torre, porta dupla,
# vitrais, adro). Moradores (T-093) com traços genéricos; ajustar depois se for preciso.
# --------------------------------------------------------------------------------------

IGREJA_H = 130  # paredes da nave (~4,8 m)
IGREJA_FUNDO = 10  # profundidade (células) do módulo de telhado da igreja
REBOCO_H = 86  # casa de reboco: platibanda
REBOCO_ROOF = 80  # topo da laje
VARANDA_Z = 70  # beiral da cobertura da varanda (junto da parede)
TEXTO_IGREJA = "IGREJA DA COLINA|PORTAS ABERTAS"  # linhas separadas por "|" (T-093, ruas_pt_BR.json)
PLACAS_RUA = (("rua_tilias", "RUA DAS TÍLIAS"), ("rua_moinho", "RUA DO MOINHO"), ("rua_igreja", "RUA DA IGREJA"),
              ("travessa_fonte", "TRAVESSA DA FONTE"), ("rua_alta", "RUA ALTA"))
TEXTO_EVACUACAO = "EVACUAÇÃO|SIGA PARA A PRAÇA"
TEXTO_AGUA = "ÁGUA IMPRÓPRIA|NÃO BEBER"


# --- revestimentos (cor por pixel da face; L ao longo da parede, z altura) ---

def clad_siding(ramp, lo, mid, hi, seed, period=5):
    """Tábuas horizontais (lap siding) com escorridos."""
    def f(L, z):
        i, zi = int(L), int(z)
        b = zi % period
        r = rnd(i, zi, seed)
        streak = rnd(i, seed + 1) < 0.18 and rnd(i, zi // 7, seed + 2) < 0.5
        if b == 0:
            return (ramp, lo)
        if b == period - 1:
            return (ramp, mid) if streak else (ramp, hi)
        if streak or r < 0.04:
            return (ramp, lo)
        return (ramp, mid)
    return f


def clad_tijolo(seed):
    """Tijolo aparente (fiadas de 4 px, tijolos de 8 px desencontrados), argamassa clara."""
    def f(L, z):
        zi = int(z)
        row = zi // 4
        if zi % 4 == 0:
            return ("conc", 1)
        u = int(L + (4 if row % 2 else 0))
        if u % 8 == 0:
            return ("conc", 1)
        r = rnd(u // 8, row, seed)
        if r < 0.16:
            return ("terra", 2)
        if r < 0.24:
            return ("terra", 1)
        if r < 0.3:
            return ("terra", 3)
        return ("laranja", 1) if rnd(int(L), zi, seed + 1) > 0.06 else ("terra", 2)
    return f


def clad_pedra(seed, rowh=6):
    """Pedra em fiadas irregulares, junta escura, musgo embaixo."""
    def f(L, z):
        zi = int(z)
        row = zi // rowh
        u = int(L) + int(rnd(row, seed) * 8)
        if zi % rowh == 0 or u % 8 == 0:
            return ("conc", 0)
        if z < 14 and rnd(int(L), zi, seed + 3) < (14 - z) / 40:
            return ("verde", 2)
        r = rnd(u // 8, row, seed + 2)
        lvl = 2 + int(r * 3)
        if rnd(int(L), zi, seed + 4) < 0.1:
            lvl -= 1
        return ("conc", min(lvl, 4))
    return f


def clad_vertical(ramp, lo, mid, hi, seed, peel=0.0):
    """Tábuas verticais com mata-juntas; peel: tinta descascada (madeira por baixo)."""
    def f(L, z):
        i, zi = int(L), int(z)
        u = i % 5
        if u == 0:
            return (ramp, lo)
        if u == 1:
            return (ramp, hi)
        if peel and vnoise(L / 4, z / 8, seed, period=4) < peel:
            return ("marrom", 2) if rnd(i, zi, seed + 1) > 0.3 else ("marrom", 1)
        if rnd(i, zi // 3, seed + 2) < 0.06:
            return (ramp, lo)
        return (ramp, mid)
    return f


def clad_reboco(seed):
    """Reboco liso pintado, com manchas e escorridos."""
    def f(L, z):
        i, zi = int(L), int(z)
        r = rnd(i, zi, seed)
        if vnoise(L / 4, z / 10, seed, period=4) < 0.16:
            return ("conc", 2)
        if rnd(i, seed + 1) < 0.1 and rnd(i, zi // 6, seed + 2) < 0.5:
            return ("conc", 2)  # escorrido
        return ("conc", 3) if r > 0.05 else ("conc", 2)
    return f


def clad_escama(ramp, lo, mid, hi, seed):
    """Telhas de madeira em escama (shingle) nas paredes."""
    def f(L, z):
        zi = int(z)
        row = zi // 5
        v = zi % 5
        u = int(L + 2 * (row % 2)) % 4
        if v == 0 or (v == 1 and u in (0, 3)):
            return (ramp, lo)
        if v == 4 and u in (1, 2):
            return (ramp, hi)
        if rnd(int(L) // 4, row, seed) < 0.12:
            return (ramp, lo + 1 if lo + 1 < mid else mid)
        return (ramp, mid)
    return f


# --- as 7 casas ---

CASAS = {
    "casa_azul": dict(andares=1, clad=clad_siding("azul", 1, 2, 3, 1101), trim=("branco", 2), porta=("ambar", 1),
                      porta_tipo="painel", veneziana=("branco", 2), telha="asfalto", pitch=0.55, fundo=8,
                      desc="1 andar, tábuas azuis, venezianas brancas, porta amarela"),
    "casa_tijolo": dict(andares=2, clad=clad_tijolo(1102), trim=("conc", 3), porta=("verde", 2), porta_tipo="vidro",
                        veneziana=None, verga=True, telha="ardosia", pitch=0.5, fundo=8, garagem=("creme", 3),
                        chamine="tijolo", desc="sobrado de tijolo aparente, vergas de concreto, porta verde, garagem"),
    "casa_branca": dict(andares=2, clad=clad_siding("branco", 1, 2, 2, 1103, 6), trim=("verde", 2), porta=("marrom", 1),
                        porta_tipo="bandeira", veneziana=("verde", 2), telha="marrom", pitch=0.6, fundo=9,
                        desc="sobrado de madeira branca, venezianas verdes, porta de madeira com bandeira"),
    "casa_chale": dict(andares=1, clad=clad_vertical("marrom", 1, 2, 3, 1104), base_pedra=24, trim=("creme", 3),
                       porta=("marrom", 0), porta_tipo="vidro", veneziana=None, telha="metal_verde", pitch=0.95, fundo=8,
                       chamine="pedra", desc="chalé: base de pedra, tábuas verticais marrons, telhado verde íngreme"),
    "casa_reboco": dict(andares=1, clad=clad_reboco(1105), trim=("asf", 2), porta=("azul", 1), porta_tipo="moderna",
                        veneziana=None, telha="laje", garagem=("conc", 3), altura=REBOCO_H,
                        desc="térrea de reboco cinza, laje com platibanda, porta azul, garagem"),
    "casa_verde": dict(andares=1, clad=clad_escama("verde", 2, 4, 5, 1106), trim=("creme", 3), porta=("creme", 3),
                       porta_tipo="painel", veneziana=("creme", 2), telha="ceramica", pitch=0.6, fundo=7,
                       desc="bangalô de escamas verdes, acabamento creme, telha cerâmica"),
    "casa_velha": dict(andares=2, clad=clad_vertical("creme", 0, 2, 3, 1107, peel=0.2), trim=("marrom", 1),
                       porta=("marrom", 2), porta_tipo="painel", veneziana=None, telha="asfalto_remendo", pitch=0.7,
                       fundo=8, desc="sobrado velho de tábuas creme descascadas, telhado remendado"),
}
CASA_TIPOS = ("lisa", "porta", "porta_aberta", "porta_fundos", "porta_tabuas", "janela", "janela_quebrada", "tabuas")


def casa_h(cfg):
    return cfg.get("altura", ANDAR * cfg["andares"])


def _trim(cfg, d=0):
    r, l = cfg["trim"]
    return (r, max(0, l + d))


def house_window(L, z, z0, z1, cfg, tipo, seed=0):
    """Janela de guilhotina com moldura, peitoril, venezianas; quebrada; tapada com tábuas."""
    if tipo == "tabuas" and 1 <= L < 15 and z0 - 3 <= z < z1 + 3:
        k = int((z - z0 + 3) // 6)
        v = (z - z0 + 3 + (L - 8) * 0.12 * (1 if k % 2 else -1)) % 6
        if v < 0.8:
            return ("escuro", 0)  # fresta
        if int(L) in (3, 12) and 2.5 <= v < 3.5:
            return ("conc", 3)  # prego
        return [("marrom", 2), ("marrom", 3), ("creme", 1), ("marrom", 2)][(k + seed) % 4] \
            if rnd(int(L), int(z), 1110) > 0.07 else ("marrom", 1)
    ven = cfg.get("veneziana")
    if ven and (0 <= L < 2.5 or 13.5 <= L < 16) and z0 <= z < z1:
        if tipo == "janela_quebrada" and L >= 13.5 and z < z0 + 12:
            return None
        return (ven[0], ven[1] - 1) if int(z) % 2 == 0 or L < 0.5 or L >= 15.5 else ven
    if 2.5 <= L < 13.5 and z0 - 2 <= z < z1 + 2:
        if z < z0:
            return _trim(cfg, 1) if z >= z0 - 1 else _trim(cfg)  # peitoril
        if cfg.get("verga") and z >= z1:
            return ("conc", 3) if z >= z1 + 1 else ("conc", 2)
        if L < 3.5 or L >= 12.5 or z >= z1 or abs(z - (z0 + z1) / 2) < 0.7:
            return _trim(cfg)
        if abs(L - 8) < 0.5 and tipo != "janela_quebrada":
            return _trim(cfg, -1)
        return window_glass(L, z, 3.5, 12.5, z0, z1, curtain=True, broken=tipo == "janela_quebrada", seed=seed)
    return None


def house_door(L, z, cfg, tipo):
    """Porta da frente: batente, folha no estilo da casa, luminária ao lado."""
    pr, pl = cfg["porta"]
    H = DOOR_H
    t = cfg["porta_tipo"] if tipo != "porta_fundos" else "fundos"
    if t == "bandeira" and 2 <= L < 14 and H <= z < H + 9:  # bandeira (meia-lua de vidro)
        d = math.hypot(L - 8, (z - H) * 1.1)
        if d < 5.5:
            return ("vidro", 2) if (int(L) + int(z)) % 3 == 0 else ("vidro", 1)
        if d < 7:
            return _trim(cfg)
    if 13.5 <= L < 15.5 and 42 <= z < 48:
        return ("ambar", 2) if z < 46 and L < 15 else ("asf", 1)  # luminária
    if not (2 <= L < 14 and z < H + 2):
        return None
    if L < 3 or L >= 13 or z >= H:
        return _trim(cfg)  # batente
    if tipo == "porta_aberta":
        if L < 4.5:
            return (pr, max(0, pl - 1))  # folha aberta para dentro (de lado)
        if z < 3:
            return ("marrom", 0)
        return ("escuro", 0) if rnd(int(L), int(z), 1111) > 0.06 else ("asf", 0)
    if tipo == "porta_tabuas":
        for c0, c1 in ((6, 40), (2, 54)):
            if abs((z - c0) - (L - 3) * (c1 - c0) / 10) < 2.2 or abs((z - c0) - (13 - L) * (c1 - c0) / 10) < 2.2:
                return ("marrom", 3) if rnd(int(L), int(z), 1112) > 0.1 else ("marrom", 1)
        if 24 <= z < 30:
            return ("creme", 1) if int(L) % 5 else ("marrom", 1)
    if 10 <= L < 11.5 and 26 <= z < 29:
        return ("ambar", 2)  # maçaneta
    zz = z
    if t == "vidro" and 5 <= L < 11 and 34 <= zz < 52:
        if abs(L - 8) < 0.5 or abs(zz - 43) < 0.5:
            return (pr, max(0, pl - 1))
        return window_glass(L, zz, 5, 11, 34, 52, curtain=False)
    if t == "moderna":
        if 10.5 <= L < 12 and 6 <= zz < 52:
            return ("vidro", 1) if int(zz) % 9 else ("vidro", 2)
        if 9 <= L < 9.6 and 22 <= zz < 34:
            return ("conc", 4)  # puxador
        return (pr, pl) if rnd(int(L), int(zz), 1113) > 0.05 else (pr, max(0, pl - 1))
    if t == "fundos":
        if 5 <= L < 11 and 36 <= zz < 50:
            return _trim(cfg) if L < 5.6 or L >= 10.4 or zz < 36.6 or zz >= 49.4 else window_glass(L, zz, 5.6, 10.4, 36.6, 49.4)
        return (pr, pl) if rnd(int(L), int(zz), 1114) > 0.08 else (pr, max(0, pl - 1))
    if (5 <= L < 11 and int(zz) in (8, 26, 30, 50)) or (int(L) in (5, 10) and 8 <= zz < 50) or \
            (int(L) == 8 and (8 <= zz < 26 or 30 <= zz < 50)):
        return (pr, max(0, pl - 1))  # almofadas
    return (pr, pl) if rnd(int(L), int(zz), 1115) > 0.06 else (pr, max(0, pl - 1))


def garage_door(L, z, cfg, aberta=False):
    gr, gl = cfg["garagem"]
    if z >= 56:
        return _trim(cfg) if z < 59 else None
    if aberta and z < 38:
        if z < 2:
            return ("conc", 1)
        return ("escuro", 0) if rnd(int(L), int(z), 1116) > 0.05 else ("asf", 0)
    if int(z) % 7 == 0:
        return (gr, max(0, gl - 1))
    if 44 <= z < 48 and 2 <= L % 8 < 6:
        return ("vidro", 1)
    return (gr, gl) if rnd(int(L), int(z), 1117) > 0.05 else (gr, max(0, gl - 1))


def wall_casa_ext(estilo, tipo):
    cfg = CASAS[estilo]
    H = casa_h(cfg)
    clad = cfg["clad"]
    dois = cfg["andares"] > 1

    def m(k, L, A, z):
        if k != "side":
            return _trim(cfg, 1) if k == "top" else _trim(cfg)
        if estilo == "casa_reboco":
            if z >= H - 2:
                return ("conc", 3)  # rufo
            if H - 8 <= z < H - 6:
                return ("asf", 2)  # friso da platibanda
        elif z >= H - 3:
            return _trim(cfg, 1) if z >= H - 1 else _trim(cfg)  # testeira
        pedra = cfg.get("base_pedra", 0)
        if z < 6 and not pedra:
            return ("conc", 1) if rnd(int(L), int(z), 1118) > 0.2 else ("conc", 0)  # fundação
        if dois and ANDAR - 2 <= z < ANDAR + 2:
            return _trim(cfg, -1) if z < ANDAR - 1 else _trim(cfg)  # faixa entre andares
        zb = ANDAR if (dois and z >= ANDAR) else 0
        t = tipo
        if zb:  # andar de cima
            t = {"porta": "janela", "porta_aberta": "janela", "janela_quebrada": "janela", "garagem": "janela",
                 "garagem_aberta": "janela", "porta_tabuas": "tabuas", "porta_fundos": "lisa"}.get(tipo, tipo)
        c = None
        if t in ("garagem", "garagem_aberta"):
            c = garage_door(L, z, cfg, t == "garagem_aberta")
        elif t.startswith("porta"):
            c = house_door(L, z - zb, cfg, t)
        elif t in ("janela", "janela_quebrada", "tabuas"):
            c = house_window(L, z, zb + 24, zb + 54, cfg, t, seed=int(zb) + len(estilo))
        if c:
            return c
        if pedra and z < pedra:
            if z >= pedra - 2:
                return ("conc", 3)  # capa da base de pedra
            return clad_pedra(1119)(L, z)
        if z < 14 and rnd(int(L), int(z), 1120) < (14 - z) / 26:
            return ("terra", 2) if rnd(int(L), int(z), 1121) < 0.5 else ("creme", 1)  # respingo
        return clad(L, z)
    return m


def casa_wall_boxes(estilo, tipo):
    b = [Box(0, 0, 0, CELL, WALL_T, casa_h(CASAS[estilo]), wall_casa_ext(estilo, tipo))]
    if tipo.startswith("porta") and tipo != "porta_tabuas":
        b.append(Box(2, WALL_T, 0, 14, WALL_T + 5, 3, lambda k, L, A, z: ("conc", 3 if k == "top" else 2)))  # degrau
    return b


def casa_corner_boxes(estilo):
    cfg = CASAS[estilo]
    H = casa_h(cfg)
    face = wall_casa_ext(estilo, "lisa")

    def m(k, L, A, z):
        if k == "top":
            return face("top", L, A, z)
        u = (L if k == "side" else A) + 6
        c = face("side", u, A, z)
        if estilo in ("casa_tijolo", "casa_reboco") or z < cfg.get("base_pedra", 6) or z >= H - 3:
            return c
        return _trim(cfg, 1) if (L if k == "side" else A) < 1.5 else _trim(cfg)  # cantoneira
    return [Box(0, 0, 0, WALL_T, WALL_T, H, m)]


# --- telhados ---

def telha_mat(kind, seed):
    """Material do telhado (tampa e degraus); a: posição em A (0..D)."""
    def pn(L, a, s):
        return vnoise(L / 4, a / 6, s, period=4)  # periódico em L (sem emenda entre módulos)

    def f(k, L, a, peak):
        r = rnd(int(L), a, seed)
        if abs(a + 0.5 - peak) < 1.5:
            return ("terra", 1) if kind == "ceramica" else (("verde", 1) if kind == "metal_verde" else ("asf", 0))  # cumeeira
        if kind in ("asfalto", "asfalto_remendo"):
            row = int((a + 8) // 4)
            u = int(L) + (3 if row % 2 else 0)
            if kind == "asfalto_remendo":
                t = rnd(u // 6, row, seed + 1)
                if t < 0.06 and (a + 8) % 4:
                    return ("marrom", 1) if r > 0.3 else ("marrom", 0)  # telha faltando (madeira)
                if rnd(u // 12, row // 2, seed + 2) < 0.1:
                    return ("asf", 4) if (a + 8) % 4 else ("asf", 3)  # remendo
            if (a + 8) % 4 == 0 or u % 6 == 0:
                return ("asf", 0)
            if pn(L, a, seed) < (0.2 if kind == "asfalto_remendo" else 0.1) and r < 0.6:
                return ("verde", 2)  # musgo
            if r < 0.06:
                return ("asf", 3)
            return ("asf", 2) if k == "top" else ("asf", 1)
        if kind == "ardosia":
            row = int((a + 8) // 3)
            u = int(L) + 2 * (row % 2)
            if (a + 8) % 3 == 0 or u % 5 == 0:
                return ("azul", 0)
            if r < 0.08:
                return ("vidro", 1)
            return ("azul", 1) if k == "top" else ("azul", 0)
        if kind == "ceramica":
            u, v = int(L) % 4, (a + 8) % 6
            if v == 0:
                return ("terra", 1)
            if pn(L, a, seed) < 0.12 and r < 0.6:
                return ("terra", 2)  # encardido
            if u == 0:
                return ("terra", 2)
            if u == 2 and v >= 4:
                return ("laranja", 2) if r < 0.5 else ("laranja", 1)
            return ("laranja", 1)
        if kind == "zinco":
            if pn(L, a, seed) < 0.16:
                return ("terra", 1 + (r > 0.5))  # ferrugem
            return ("conc", 0) if int(L) % 3 == 0 else ("conc", 1 + (int(L) % 3 == 1))
        if kind == "metal_verde":
            u = int(L) % 4
            if pn(L, a, seed) < 0.08:
                return ("terra", 2)  # ferrugem
            if u == 0:
                return ("verde", 4)
            return ("verde", 3) if u == 1 else ("verde", 2)
        # marrom (como o motel)
        row = int((a + 8) // 4)
        i = int(L) + (3 if row % 2 else 0)
        if (a + 8) % 4 == 0 or i % 6 == 0:
            return ("marrom", 1)
        if pn(L, a, seed) < 0.15 and r < 0.6:
            return ("verde", 2)
        return ("marrom", 2) if k == "top" else ("marrom", 1)
    return f


def roof_gable_boxes(H, depth, kind, pitch, oitao, trim, seed, vent=True):
    """Telhado de duas águas, módulo de 1 célula ao longo de L, depth células em A, beiral de 8.
    oitao(L, z): revestimento do oitão (face +L, visível na última célula)."""
    D = depth * CELL
    peak = D / 2
    tm = telha_mat(kind, seed)
    boxes = []
    for a in range(-8, D + 8):
        zr = H + 4 + pitch * (peak + 8 - abs(a + 0.5 - peak))
        z0 = zr - 3 if (a < 0 or a >= D) else H

        def m(k, L, A, z, zr=zr, a=a):
            if k == "end":
                if z >= zr - 3:
                    return trim if z >= zr - 2 else (trim[0], max(0, trim[1] - 1))  # testeira do oitão
                if vent and abs(a + 0.5 - peak) < 5 and zr - 24 < z < zr - 12 and z > H + 6:
                    return trim if int(z) % 2 else ("escuro", 1)  # respiro
                return oitao(a + 0.5, z)
            return tm(k, L, a, peak)
        boxes.append(Box(0, a, z0, CELL, a + 1, zr, m))
    return boxes


def casa_ridge(cfg):
    return casa_h(cfg) + 4 + cfg["pitch"] * (cfg["fundo"] * CELL / 2 + 8)


def casa_roof_boxes(estilo, var=0):
    cfg = CASAS[estilo]
    return roof_gable_boxes(casa_h(cfg), cfg["fundo"], cfg["telha"], cfg["pitch"], cfg["clad"], cfg["trim"],
                            1130 + len(estilo) + 53 * var)


def chamine_boxes(kind, h):
    """Chaminé externa encostada no oitão (1 célula), do chão até acima da cumeeira."""
    mat = clad_tijolo(1131) if kind == "tijolo" else clad_pedra(1132)

    def m(k, L, A, z):
        if k == "top":
            return ("asf", 1)
        return mat(L if k == "side" else A + 3, z)
    b = [Box(4, 2, 0, 14, 14, 30, m), Box(5, 4, 30, 13, 12, h, m)]
    b.append(Box(4, 3, h, 14, 13, h + 2, lambda k, L, A, z: ("conc", 3 if k == "top" else 2)))
    b.append(Box(6, 6, h + 2, 9, 9, h + 6, ("asf", 1)))  # cano
    return b


def laje_casa_boxes(seed, dirty=False):
    mat = roof_flat_boxes(seed, dirty)[0].mat
    return [Box(0, 0, REBOCO_ROOF - 4, CELL, CELL, REBOCO_ROOF, mat)]


# --- varanda ---

def floor_deck(seed, ramp="marrom"):
    """Deck de madeira da varanda: tábuas ao longo de L (gire com a _y)."""
    def m(k, L, A, z):
        i, j = int(L), int(A)
        r = rnd(i // 5, j // 3, seed)
        if j % 3 == 0:
            return ("marrom", 0)
        if (i + (j // 3) * 7) % 16 == 0:
            return ("marrom", 1)
        if rnd(i, j, seed + 1) < 0.05:
            return ("marrom", 1)
        return ("marrom", 2) if r > 0.3 else ("marrom", 3)
    return m


def varanda_coluna_boxes(cor=("branco", 2)):
    r, l = cor

    def m(k, L, A, z):
        if rnd(int(L), int(A), int(z), 1133) < 0.05:
            return (r, max(0, l - 1))
        return (r, l)
    return [Box(4, 10, 0, 10, 16, 4, m), Box(5, 11, 4, 9, 15, VARANDA_Z - 6, m), Box(4, 10, VARANDA_Z - 6, 10, 16, VARANDA_Z - 3, m)]


def varanda_cobertura_boxes(kind="asfalto", trim=("branco", 2)):
    """Cobertura da varanda (1 x 3 células): água única da parede (A 0) para a frente, beiral em A 52."""
    tm = telha_mat(kind, 1134)
    b = []
    for a in range(0, 52):
        zr = VARANDA_Z + 6 - a * 0.16
        front = a >= 48

        def m(k, L, A, z, a=a, front=front):
            if front or k == "end":
                return trim if k != "end" or z > VARANDA_Z - 4 else (trim[0], trim[1] - 1)
            return tm(k, L, a, -99)
        b.append(Box(0, a, zr - (4 if front else 2), CELL, a + 1, zr, m))
    return b


def guarda_corpo_boxes(cor=("branco", 2)):
    r, l = cor
    b = [Box(0, 12, 22, CELL, 14, 24, (r, l)), Box(0, 12, 3, CELL, 14, 5, (r, l))]
    for q in range(1, 16, 3):
        b.append(Box(q, 12.5, 5, q + 1.4, 13.5, 22, (r, max(0, l - 1))))
    return b


def cadeira_balanco_boxes():
    """Cadeira de balanço de madeira com manta (frente em +A)."""
    w = lambda k, L, A, z: wood(k, L, A, z, 2)
    b = []
    for l in (3, 12):
        for q in range(14):
            a = 1 + q
            dz = ((a - 8) / 7) ** 2 * 3
            b.append(Box(l, a, dz, l + 1.5, a + 1, dz + 1.5, w))
    for l, a in ((3, 4), (12, 4), (3, 12), (12, 12)):
        b.append(Box(l, a, 2, l + 1.5, a + 1.5, 12, w))
    b.append(Box(3, 4, 12, 13.5, 13, 14, w))  # assento
    for q in range(5):
        b.append(Box(3.5 + q * 2.2, 3, 14, 4.7 + q * 2.2, 4, 34, w))  # encosto
    b.append(Box(3, 3, 34, 13.5, 4.5, 36, w))
    b.append(Box(4, 4, 14, 12, 9, 15.5, ("azul", 1)))  # manta
    b.append(Box(4, 3.5, 15, 12, 4.5, 28, lambda k, L, A, z: ("azul", 1) if int(L + z) % 4 else ("creme", 2)))
    return b


# --- cercas, muros e portões ---

def cerca_ripas_boxes(tipo="modulo"):
    """Cerca alta de ripas (privacidade, ~1,7 m), módulo de 2 células; portão; portão aberto."""
    def ripa(k, L, A, z):
        r = rnd(int(L), int(A), int(z), 1135)
        if k == "end":
            return ("marrom", 1)
        if int(L) % 4 == 3:
            return ("marrom", 0)
        if z < 10 and r < (10 - z) / 20:
            return ("verde", 2)
        return ("marrom", 2) if r > 0.12 else ("marrom", 3)
    post = lambda k, L, A, z: wood(k, L, A, z, 1 if k != "top" else 1)
    b = [Box(0, 5, 0, 3, 9, 48, post)]
    if tipo == "fim":
        return b
    if tipo == "portao_aberto":
        for a in range(9, 37, 4):
            b.append(Box(3, a, 2, 5, a + 3.4, 44, lambda k, L, A, z: ripa("side", A, L, z)))
        b.append(Box(5, 10, 20, 6, 36, 23, ("marrom", 1)))
        return b
    for l in range(3, 32, 4):
        top = 44 + (1 if l % 8 == 3 else 0)
        b.append(Box(l, 6, 0 if tipo == "modulo" else 2, l + 3.6, 8, top, ripa))
    if tipo == "portao":
        b.append(Box(4, 8, 8, 31, 9, 11, ("marrom", 1)))
        b.append(Box(4, 8, 34, 31, 9, 37, ("marrom", 1)))
        for q in range(12):
            l = 5 + q * 2.1
            zz = 11 + q * 2
            b.append(Box(l, 8, zz, l + 2.2, 9, zz + 3, ("marrom", 1)))  # diagonal
        b.append(Box(28, 9, 22, 30, 10, 26, ("conc", 2)))  # trinco
    return b


def cerca_madeira_portao_boxes(aberto=False):
    """Portão da cerca de estacas branca (2 células)."""
    def tinta(k, L, A, z):
        r = rnd(int(L), int(A), int(z), 1136)
        if r < 0.1:
            return ("creme", 1)
        return ("branco", 2) if k != "end" else ("branco", 1)
    b = [Box(0, 5, 0, 3, 9, 30, tinta), Box(0, 5, 30, 3, 9, 31, ("branco", 1))]
    if aberto:
        b.append(Box(4, 9, 7, 5, 32, 9, tinta))
        b.append(Box(4, 9, 19, 5, 32, 21, tinta))
        for a in range(10, 32, 4):
            b.append(Box(3.5, a, 1, 5.5, a + 2.5, 24, tinta))
        return b
    b.append(Box(4, 7, 7, 30, 8, 9, tinta))
    b.append(Box(4, 7, 19, 30, 8, 21, tinta))
    for q in range(12):
        b.append(Box(5 + q * 2.1, 7.5, 8 + q, 7.2 + q * 2.1, 8.5, 10 + q, tinta))
    for l in range(4, 30, 4):
        b.append(Box(l, 6, 1, l + 2.5, 8, 24, tinta))
        b.append(Box(l + 0.6, 6, 24, l + 1.9, 8, 26, tinta))
    b.append(Box(29, 8, 14, 31, 9, 17, ("conc", 1)))  # trinco
    return b


def muro_baixo_boxes():
    """Mureta de tijolo com capa de concreto (2 células)."""
    tj = clad_tijolo(1137)
    m = lambda k, L, A, z: tj(L if k == "side" else A, z) if k != "top" else ("conc", 3)
    cap = lambda k, L, A, z: ("conc", 3) if k == "top" else ("conc", 2)
    return [Box(0, 5, 0, 32, 11, 22, m), Box(-0.5, 4, 22, 32.5, 12, 25, cap)]


def muro_pilar_boxes(luz=True):
    tj = clad_tijolo(1138)
    m = lambda k, L, A, z: tj(L if k == "side" else A + 2, z) if k != "top" else ("conc", 3)
    cap = lambda k, L, A, z: ("conc", 3) if k == "top" else ("conc", 2)
    b = [Box(2, 2, 0, 14, 14, 34, m), Box(1, 1, 34, 15, 15, 37, cap)]
    if luz:
        b += cyl(8, 8, 3.5, 37, 45, cyl_mat("creme", 3, 8, 3.5, top=("creme", 3)))
        b.append(Box(6, 6, 45, 10, 10, 47, ("asf", 1)))
    return b


def portao_ferro_boxes(aberto=False):
    """Portão de ferro com lanças (2 células), preto fosco com ferrugem."""
    def ferro(k, L, A, z):
        if rnd(int(L), int(A), int(z), 1139) < 0.1:
            return ("terra", 1)
        return ("asf", 1) if k == "top" else ("asf", 0)
    b = []
    if aberto:
        for z0, z1 in ((3, 5), (14, 16), (27, 29)):
            b.append(Box(1, 8, z0, 2, 34, z1, ferro))
        for a in range(9, 34, 3):
            b.append(Box(1, a, 2, 2, a + 1, 31, ferro))
            b.append(Box(0.8, a - 0.2, 31, 2.2, a + 1.2, 33, ferro))
        return b
    for z0, z1 in ((3, 5), (14, 16), (27, 29)):
        b.append(Box(1, 7, z0, 31, 8, z1, ferro))
    for l in range(2, 31, 3):
        b.append(Box(l, 7, 2, l + 1, 8, 31, ferro))
        b.append(Box(l - 0.2, 6.8, 31, l + 1.2, 8.2, 33, ferro))
    for q in range(6):
        cx, cz = 8 + q * 3.2, 21.5
        b.append(Box(cx, 7, cz + (q % 2) * 2, cx + 1.4, 8, cz + 1.2 + (q % 2) * 2, ferro))  # arabesco
    return b


def cerca_viva_boxes(falha=False, seed=1140):
    """Cerca viva podada (2 células); falha: buraco e galhos secos."""
    def folha(k, L, A, z):
        r = rnd(int(L), int(A), int(z), seed)
        r2 = rnd(int(L) // 2, int(A) // 2, int(z) // 2, seed + 1)
        if falha and r < 0.08:
            return ("marrom", 1)
        base = 3 if k == "top" else 2
        return ("verde", base + (r2 > 0.6) - (r < 0.15))
    b = []
    for l in range(0, 32, 2):
        if falha and 12 <= l < 20:
            h = 10 + rnd(l, seed) * 4
        else:
            h = 28 + rnd(l, seed + 2) * 4 - (2 if l in (0, 30) else 0)
        b.append(Box(l, 2 + rnd(l, seed + 3), 0, l + 2, 14 - rnd(l, seed + 4), h, folha))
    return b


# --- pátio ---

def varal_boxes(uniforme=False, seed=1141):
    """Varal de dois postes em T (4 células) com roupas; uniforme: farda azul da polícia."""
    poste = lambda k, L, A, z: ("conc", 2) if k != "top" else ("conc", 3)
    b = []
    for l in (2, 61):
        b.append(Box(l, 7, 0, l + 2, 9, 52, poste))
        b.append(Box(l - 0.5, 3, 50, l + 2.5, 13, 52, poste))
    for a in (4, 11):
        b.append(Box(4, a, 49.4, 61, a + 0.6, 50, ("conc", 3)))
    roupas = [(6, 18, 24, ("branco", 2)), (20, 28, 34, ("azul", 2)), (30, 38, 30, ("ambar", 1)),
              (40, 58, 20, ("creme", 3))]
    if uniforme:
        roupas = [(6, 16, 30, "camisa"), (18, 26, 22, "calca"), (28, 38, 30, "camisa"), (42, 58, 22, ("branco", 2))]
    for q, (l0, l1, h, cor) in enumerate(roupas):
        a = 4 if q % 2 == 0 else 11

        def m(k, L, A, z, cor=cor, l0=l0, l1=l1, h=h):
            u = L - l0
            if cor == "camisa":
                if 49 - h * 0.45 > z and (u < 2 or u > l1 - l0 - 2):
                    return None  # mangas curtas
                if 3 <= u < 4.5 and 42 <= z < 45:
                    return ("ambar", 2)  # distintivo
                if abs(u - (l1 - l0) / 2) < 0.5:
                    return ("azul", 1)
                return ("azul", 0)
            if cor == "calca":
                if z < 49 - h * 0.35 and abs(u - (l1 - l0) / 2) < 1:
                    return None
                return ("azul", 0) if int(u) not in (1, int(l1 - l0) - 2) else ("ambar", 0)
            if int(z) % 6 == 0 and cor[0] == "branco":
                return ("branco", 1)
            return cor
        b.append(Box(l0, a, 49 - h, l1, a + 0.8, 49.4, m))
        for l in (l0 + 1, l1 - 2):
            b.append(Box(l, a - 0.2, 48.6, l + 1, a + 1, 50.4, ("ambar", 1)))  # prendedor
    if uniforme:
        b.append(Box(28, 3, 0, 36, 9, 3, ("creme", 2)))  # cesto
        b.append(Box(29, 4, 3, 35, 8, 4, ("azul", 0)))
    return b


def balanco_boxes(seed=1142):
    """Balanço de cavalete (4 x 2 células), um assento torto."""
    def metal(k, L, A, z):
        if rnd(int(L), int(A), int(z), seed) < 0.08:
            return ("terra", 2)
        return ("azul", 3) if k == "top" else ("azul", 2)
    b = []
    for l in (2, 60):
        for a0, a1 in ((2, 15), (30, 17)):
            for q in range(27):
                z = q * 2
                a = a0 + (a1 - a0) * q / 27
                b.append(Box(l, a, z, l + 2, a + 2, z + 2, metal))
    b.append(Box(1, 15, 54, 63, 18, 57, metal))
    for l0, torto in ((16, False), (38, True)):
        if torto:
            b.append(Box(l0 + 2, 16, 18, l0 + 2.6, 16.6, 54, ("conc", 3)))
            b.append(Box(l0 + 1, 15, 12, l0 + 3, 21, 18, ("azul", 2)))  # assento pendurado de um lado
        else:
            for l in (l0, l0 + 10):
                b.append(Box(l, 16, 16, l + 0.6, 16.6, 54, ("conc", 3)))
            b.append(Box(l0 - 1, 13, 14, l0 + 11, 20, 16, ("ambar", 1)))
    b.append(Box(28, 22, 0, 36, 30, 0.6, ("terra", 1)))  # grama gasta
    return b


def escorregador_boxes():
    """Escorregador (4 x 2): escada em L 0, plataforma, rampa descendo para +L."""
    metal = lambda k, L, A, z: ("conc", 3) if k == "top" else ("conc", 2)
    b = []
    for a in (8, 22):
        b.append(Box(2, a, 0, 4, a + 2, 40, metal))
        b.append(Box(12, a, 0, 14, a + 2, 36, metal))
    for z in range(6, 36, 6):
        b.append(Box(2, 10, z, 4, 22, z + 1.4, metal))
    b.append(Box(2, 8, 34, 14, 24, 36, ("azul", 2)))
    for q in range(48):
        l = 14 + q
        z = 36 - 32 * (q / 48) ** 0.9
        b.append(Box(l, 10, z - 2, l + 1, 22, z, lambda k, L, A, z: ("ambar", 1) if k == "top" else ("ambar", 0)))
        if q % 2 == 0:
            for a in (9, 22):
                b.append(Box(l, a, z, l + 1, a + 1, z + 3, ("ambar", 0)))
    b.append(Box(56, 12, 0, 58, 14, 6, metal))
    b.append(Box(56, 18, 0, 58, 20, 6, metal))
    return b


def caixa_areia_boxes():
    def areia(k, L, A, z):
        r = rnd(int(L), int(A), 1143)
        return ("creme", 3) if r > 0.3 else ("creme", 2)
    w = lambda k, L, A, z: wood(k, L, A, z, 2)
    b = [Box(2, 2, 0, 30, 30, 3, areia)]
    for l0, a0, l1, a1 in ((0, 0, 32, 2), (0, 30, 32, 32), (0, 2, 2, 30), (30, 2, 32, 30)):
        b.append(Box(l0, a0, 0, l1, a1, 6, w))
    b += cyl(10, 12, 3, 3, 8, cyl_mat("azul", 2, 10, 3, top=("escuro", 1)))  # baldinho
    b.append(Box(16, 18, 3, 22, 20, 4, ("ambar", 1)))  # pazinha
    b.append(Box(21, 8, 3, 25, 12, 7, ("verde", 4)))  # forminha
    return b


def flat_draw(seed, nl, na, fn, h=1.2):
    """Objeto achatado no chão (desenho na tampa): fn(L, A) -> cor ou None."""
    def m(k, L, A, z):
        return fn(L, A)
    return [Box(0, 0, 0, nl * CELL, na * CELL, h, m)]


def bicicleta_fn(infantil=False, cor=("azul", 2)):
    R = 5 if infantil else 7
    c1, c2 = ((7, 8), (21, 8)) if infantil else ((8, 8), (26, 8))

    def fn(L, A):
        for cx, ca in (c1, c2):
            d = math.hypot(L - cx, (A - ca) * 1.15)
            if R - 1.2 <= d < R:
                return ("escuro", 1)
            if d < 1 or (d < R - 1 and abs((math.atan2(A - ca, L - cx) * 3) % 1.0) < 0.12):
                return ("conc", 2)  # cubo e raios
        if seg_dist(L, A, c1[0], c1[1], (c1[0] + c2[0]) / 2, c1[1] - 1) < 0.9 or \
                seg_dist(L, A, (c1[0] + c2[0]) / 2, c1[1] - 1, c2[0], c2[1]) < 0.9 or \
                seg_dist(L, A, (c1[0] + c2[0]) / 2, c1[1] - 1, c1[0] + 4, c1[1] + 3) < 0.9:
            return cor
        if seg_dist(L, A, c2[0] - 1, c2[1] - 2, c2[0] + 2, c2[1] - 5) < 0.8:
            return ("conc", 3)  # guidão
        if infantil and (math.hypot(L - 3, A - 13) < 1.6 or math.hypot(L - 3, A - 3) < 1.6):
            return ("escuro", 1)  # rodinhas
        if math.hypot(L - (c1[0] + 3), A - (c1[1] + 4)) < 1.8:
            return ("escuro", 1)  # selim
        return None
    return fn


def decal_brinquedos_fn(seed):
    def fn(L, A):
        if math.hypot(L - 8, A - 7) < 3.2:
            return ("branco", 2) if (L - 8) * (A - 7) > 0 else ("azul", 2)  # bola
        for q in range(5):
            bl, ba = 16 + rnd(q, seed) * 12, 4 + rnd(q, seed + 1) * 22
            if bl <= L < bl + 2.5 and ba <= A < ba + 2.5:
                return [("ambar", 2), ("azul", 2), ("verde", 4), ("branco", 2), ("laranja", 2)][q]
        if 6 <= L < 14 and 20 <= A < 23 or (8 <= L < 11 and 18 <= A < 25):
            return ("creme", 3) if L < 10 else ("azul", 1)  # boneco
        if math.hypot(L - 24, A - 26) < 2.5:
            return ("ambar", 1)  # carrinho
        return None
    return fn


def churrasqueira_boxes():
    """Churrasqueira de bola (chaleira) com tampa entreaberta e cinza."""
    b = []
    for l, a in ((4, 4), (12, 5), (7, 12)):
        b.append(Box(l, a, 0, l + 1, a + 1, 16, ("asf", 1)))
    b += cyl(8, 8, 6.5, 16, 24, cyl_mat("asf", 2, 8, 6.5, top=lambda L, A: ("conc", 1) if rnd(int(L), int(A), 1144) > 0.3 else ("asf", 1)))
    b += cyl(9, 5, 6.5, 24, 26, cyl_mat("asf", 2, 9, 6.5))  # tampa caída para trás
    b += cyl(9, 5, 4.5, 26, 28, cyl_mat("asf", 3, 9, 4.5))
    b.append(Box(8, 4, 28, 10, 6, 30, ("conc", 3)))
    b.append(Box(3, 10, 6, 13, 13, 7, ("asf", 1)))  # bandeja
    return b


def churrasqueira_tijolo_boxes():
    tj = clad_tijolo(1145)

    def m(k, L, A, z):
        if k == "top":
            return ("conc", 3)
        if k == "side" and 8 <= L < 24 and 14 <= z < 24:
            if int(z) % 3 == 0 and z < 22:
                return ("conc", 2)  # grelha
            return ("escuro", 0) if z > 16 else ("asf", 1)
        return tj(L if k == "side" else A, z)
    b = [Box(2, 3, 0, 30, 14, 26, m), Box(1, 2, 26, 31, 15, 28, ("conc", 2))]
    b.append(Box(12, 4, 28, 20, 11, 50, lambda k, L, A, z: tj(L if k == "side" else A, z) if k != "top" else ("escuro", 0)))
    b.append(Box(11, 3, 50, 21, 12, 52, ("conc", 3)))
    return b


def galpao_boxes(variante="madeira"):
    """Galpão de ferramentas (3 x 3): madeira com porta dupla e janela; 'metal': chapa ondulada."""
    D, Lw, H = 40, 44, 46
    if variante == "metal":
        D, H = 28, 40

    def parede(k, L, A, z):
        u = L if k == "side" else A
        if variante == "metal":
            if k == "side" and 8 <= L < 36 and z < 34:  # portas de correr
                if abs(L - 22) < 0.5 or L < 8.6 or L >= 35.4:
                    return ("asf", 2)
                if 20 <= L < 21 and 14 <= z < 20:
                    return ("conc", 3)
                return ("azul", 1) if int(L) % 3 else ("azul", 0)
            if rnd(int(u), int(z), 1146) < 0.06:
                return ("terra", 2)
            return ("azul", 2) if int(u) % 3 == 0 else ("azul", 1)
        if k == "side" and 13 <= L < 31 and z < 36:  # porta dupla com X
            if L < 14 or L >= 30 or z >= 35 or abs(L - 22) < 0.6:
                return ("creme", 3)
            ul = (L - 14) % 8
            if abs(ul - (z % 35) * 8 / 35) < 0.9 or abs(ul - 8 + (z % 35) * 8 / 35) < 0.9:
                return ("creme", 3)
            return ("verde", 2)
        if k == "end" and 14 <= A < 26 and 18 <= z < 30:
            if A < 15 or A >= 25 or z < 19 or z >= 29 or abs(A - 20) < 0.5:
                return ("creme", 3)
            return window_glass(A, z, 15, 25, 19, 29, curtain=False)
        return clad_vertical("verde", 1, 2, 3, 1147)(u, z) if z > 3 else ("conc", 1)
    b = [Box(2, 2, 0, Lw, D, H, parede)]
    peak = (D - 2) / 2 + 2
    tm = telha_mat("zinco" if variante == "metal" else "asfalto", 1148)
    for a in range(-2, D + 4):
        zr = H + 2 + (0.55 if variante != "metal" else 0.25) * (peak + 4 - abs(a + 0.5 - peak))

        def m(k, L, A, z, a=a, zr=zr):
            if k == "end":
                if z >= zr - 2:
                    return ("creme", 3) if variante != "metal" else ("conc", 3)
                return parede("end", L, a, z) if variante == "metal" else clad_vertical("verde", 1, 2, 3, 1147)(a, z)
            return tm(k, L, a, peak)
        b.append(Box(0, a, zr - 2 if (a < 2 or a >= D) else H, Lw + 2, a + 1, zr, m))
    return b


def casinha_cachorro_boxes():
    """Casinha de cachorro vazia (2 x 2), tigela e corrente solta no chão."""
    def parede(k, L, A, z):
        if k == "side" and 9 <= L < 17 and z < 11 + (4 - abs(L - 13)) * 0.8:
            return ("escuro", 0)  # entrada
        u = L if k == "side" else A
        return ("creme", 2) if int(u) % 4 else ("creme", 1)
    b = [Box(4, 4, 0, 22, 20, 16, parede)]
    for a in range(2, 23):
        zr = 16 + 0.7 * (10 - abs(a - 12))
        b.append(Box(3, a, zr - 2 if a < 4 or a >= 20 else 16, 23, a + 1, zr,
                     lambda k, L, A, z, zr=zr: ("marrom", 1) if k == "end" and z < zr - 2 else
                     (("marrom", 2) if int(A) % 3 else ("marrom", 1))))
    b += cyl(26, 24, 3, 0, 2.5, cyl_mat("azul", 1, 26, 3, top=("escuro", 1)))  # tigela vazia

    def corrente(L, A):
        for q in range(9):
            cl, ca = 14 + q * 1.9, 21 + math.sin(q * 0.9) * 2.4 + q * 0.6
            if math.hypot(L - cl, A - ca) < (1.0 if q % 2 else 0.8):
                return ("conc", 3) if q % 2 else ("conc", 1)
        if math.hypot(L - 31, A - 27) < 1.6:
            return ("asf", 2)  # coleira aberta
        return None
    b.append(Box(10, 18, 0, 32, 30, 0.8, lambda k, L, A, z: corrente(L, A)))
    return b


LIXEIRA_CORES = {"verde": ("verde", 3), "azul": ("azul", 1), "cinza": ("conc", 1)}


def lixeira_rodas_boxes(cor="verde", tombada=False, seed=1149):
    r, l = LIXEIRA_CORES[cor]

    def corpo(k, L, A, z):
        rr = rnd(int(L), int(A), int(z), seed)
        if rr < 0.05:
            return (r, max(0, l - 1))
        return (r, l + (1 if k == "top" else 0))
    if tombada:
        b = [Box(2, 3, 0, 30, 13, 10, corpo), Box(30, 2, 0, 32, 14, 12, lambda k, L, A, z: (r, l + 1))]
        b += cyl_h(3, 7, 2, 5, 3.4, ("escuro", 1))
        b.append(Box(31, 12, 0, 46, 16, 1, lambda k, L, A, z: ("creme", 2) if rnd(int(L), int(A), seed) > 0.4 else None))
        b.append(Box(33, 3, 0, 38, 7, 4, ("escuro", 1)))  # saco
        return b
    b = [Box(3, 3, 3, 13, 14, 34, corpo), Box(2, 2, 34, 14, 15, 36, lambda k, L, A, z: (r, l + 1))]
    b.append(Box(4, 1, 31, 12, 2, 34, ("asf", 1)))  # alça
    b += cyl_h(3, 4, 4, 3, 3, ("escuro", 1))
    b += cyl_h(12, 13, 4, 3, 3, ("escuro", 1))
    return b


def caixa_correio_tijolo_boxes():
    tj = clad_tijolo(1150)

    def m(k, L, A, z):
        if k == "top":
            return ("conc", 3)
        if k == "side" and 4 <= L < 12 and 22 <= z < 25:
            return ("escuro", 0)  # boca
        if k == "side" and 5 <= L < 11 and 14 <= z < 19:
            return ("ambar", 1) if 6 <= L < 10 and 15 <= z < 18 else ("conc", 3)  # número
        return tj(L if k == "side" else A, z)
    return [Box(2, 3, 0, 14, 14, 32, m), Box(1, 2, 32, 15, 15, 35, ("conc", 2))]


def caixa_correio_casinha_boxes():
    w = lambda k, L, A, z: wood(k, L, A, z, 2)

    def casa(k, L, A, z):
        if k == "side" and 6 <= L < 10 and 30 <= z < 32:
            return ("escuro", 0)
        return ("creme", 3) if k != "end" else ("creme", 2)
    b = [Box(7, 7, 0, 9, 9, 26, w), Box(3, 4, 26, 13, 12, 34, casa)]
    for a in range(3, 13):
        zr = 34 + 0.8 * (4.5 - abs(a - 7.5)) + 1
        b.append(Box(2, a, zr - 1.5, 14, a + 1, zr, ("verde", 2)))
    return b


def mesa_jardim_boxes():
    """Mesa redonda com guarda-sol fechado pela metade (2 x 2)."""
    b = cyl(16, 16, 11, 18, 19.5, cyl_mat("branco", 2, 16, 11, top=("branco", 2)))
    b += cyl(16, 16, 1, 0, 18, ("conc", 2))
    b += cyl(16, 16, 4, 0, 1, ("conc", 2))
    b += cyl(16, 16, 0.8, 19.5, 52, ("conc", 3))
    for q in range(12):
        z0 = 36 + q * 1.4
        r = 2 + q * 0.9
        b += cyl(16, 16, r, z0, z0 + 1.4,
                 lambda k, L, A, z: ("creme", 3) if int(math.atan2(A - 16, L - 16) * 8 / math.pi) % 2 else ("verde", 3))
    b.append(Box(15, 15, 53, 17, 17, 55, ("conc", 3)))
    return b


def cadeira_jardim_boxes(tombada=False):
    """Cadeira de plástico branca (frente em +A)."""
    m = lambda k, L, A, z: ("branco", 2) if k == "top" else ("branco", 1)
    if tombada:
        return [Box(2, 3, 0, 14, 14, 2, m), Box(2, 14, 0, 14, 16, 12, m), Box(3, 1, 1, 5, 3, 10, m), Box(11, 1, 1, 13, 3, 10, m)]
    b = [Box(l, a, 0, l + 1.5, a + 1.5, 11, m) for l, a in ((3, 3), (11.5, 3), (3, 12), (11.5, 12))]
    b.append(Box(2.5, 2.5, 11, 14, 14, 12.5, m))
    b.append(Box(2.5, 2.5, 12.5, 14, 4, 26, m))
    b.append(Box(2, 4, 16, 3.5, 13, 17.5, m))
    b.append(Box(13, 4, 16, 14.5, 13, 17.5, m))
    return b


def vaso_ext_boxes(lista):
    """Vasos de barro com plantas: lista de (L, A, r, h, planta: 'folha'|'flor'|'seca')."""
    b = []
    for q, (cl, ca, r, h, pl) in enumerate(lista):
        b += cyl(cl, ca, r, 0, h, cyl_mat("laranja", 1, cl, r, top=("terra", 0)))
        b += cyl(cl, ca, r + 0.6, h - 1.2, h, cyl_mat("laranja", 1, cl, r + 0.6, top=("terra", 0)))
        for s in range(9):
            a = rnd(q, s, 1151) * 6.28
            rr = rnd(q, s, 1152) * r
            hh = h + 2 + rnd(q, s, 1153) * r * (2.2 if pl != "seca" else 1.2)
            cor = ("verde", 3 + (s % 2)) if pl != "seca" else ("terra", 3)
            if pl == "flor" and s % 3 == 0:
                cor = ("ambar", 2) if s % 2 else ("branco", 2)
            b.append(Box(cl + math.cos(a) * rr - 1, ca + math.sin(a) * rr - 1, h, cl + math.cos(a) * rr + 1,
                         ca + math.sin(a) * rr + 1, hh, cor))
    return b


def cortador_grama_boxes():
    deck = lambda k, L, A, z: ("verde", 4) if k == "top" else ("verde", 3)
    b = []
    for l, a in ((4, 2), (4, 12), (14, 2), (14, 12)):
        b += cyl_h(l - 1.5, l + 1.5, a + 1, 2.5, 2.5, ("escuro", 1))
    b.append(Box(2, 3, 2, 18, 13, 8, deck))
    b += cyl(10, 8, 3.5, 8, 14, cyl_mat("asf", 2, 10, 3.5))
    b.append(Box(9, 7, 14, 11, 9, 15, ("ambar", 1)))
    for q in range(10):
        b.append(Box(-q * 1.4, 4, 8 + q * 1.8, -q * 1.4 + 1.6, 5, 10 + q * 1.8, ("conc", 2)))
        b.append(Box(-q * 1.4, 11, 8 + q * 1.8, -q * 1.4 + 1.6, 12, 10 + q * 1.8, ("conc", 2)))
    b.append(Box(-14, 4, 26, -12, 12, 28, ("asf", 1)))
    return b


def piscina_inflavel_boxes():
    """Piscina inflável (3 x 3) com água turva e folhas."""
    def boia(k, L, A, z):
        return ("azul", 2) if int(z) % 6 < 3 else ("branco", 2)

    def agua(k, L, A, z):
        r = rnd(int(L), int(A), 1154)
        if r < 0.04:
            return ("ambar", 0)  # folha
        if (L + A * 0.5) % 9 < 1:
            return ("vidro", 2)
        return ("verde", 2) if vnoise(L / 6, A / 6, 1155) < 0.3 else ("azul", 1)
    b = [Box(6, 6, 0, 42, 42, 6, agua)]
    R, r0 = 22, 16
    for d in range(-R, R):
        x = d + 0.5
        h = math.sqrt(max(0, R * R - x * x))
        hi = math.sqrt(max(0, r0 * r0 - x * x))
        if hi > 0:
            b.append(Box(24 + d, 24 - h, 0, 25 + d, 24 - hi, 10, boia))
            b.append(Box(24 + d, 24 + hi, 0, 25 + d, 24 + h, 10, boia))
        else:
            b.append(Box(24 + d, 24 - h, 0, 25 + d, 24 + h, 10, boia))
    return b


def galoes_agua_boxes():
    """Galões de água fervida enfileirados (2 x 1)."""
    b = []
    for q in range(5):
        cl = 3 + q * 6
        cheio = 13 - (q % 3) * 3

        def m(k, L, A, z, cheio=cheio, cl=cl):
            if k == "top":
                return ("vidro", 2)
            if z < cheio:
                return ("vidro", 2) if L < cl - 1 else ("vidro", 1)
            return ("branco", 1) if L < cl else ("conc", 3)
        b += cyl(cl, 8, 2.8, 0, 16, m)
        b += cyl(cl, 8, 1.3, 16, 18, cyl_mat("azul", 2, cl, 1.3))
    return b


def canteiro_boxes(seed=1156):
    """Canteiro de flores com borda de tijolo (2 x 1)."""
    b = []
    for l in range(0, 32, 4):
        b.append(Box(l, 2, 0, l + 3.6, 4, 4, ("laranja", 1)))
        b.append(Box(l, 13, 0, l + 3.6, 15, 4, ("laranja", 1)))
    b.append(Box(0, 4, 0, 32, 13, 2.5, lambda k, L, A, z: ("terra", 1) if rnd(int(L), int(A), seed) > 0.3 else ("terra", 0)))
    for q in range(22):
        l, a = 1 + rnd(q, seed) * 29, 5 + rnd(q, seed + 1) * 7
        h = 4 + rnd(q, seed + 2) * 6
        b.append(Box(l, a, 2.5, l + 1, a + 1, h, ("verde", 3)))
        cor = [("ambar", 2), ("branco", 2), ("azul", 2), ("creme", 3)][q % 4]
        if rnd(q, seed + 3) < 0.25:
            cor = ("terra", 3)  # murcha
        b.append(Box(l - 0.6, a - 0.6, h, l + 1.6, a + 1.6, h + 1.5, cor))
    return b


# --- rua ---

def floor_entrada(seed, oleo=False):
    """Entrada de garagem: placas de concreto com grama nas juntas, marcas e óleo."""
    def m(k, L, A, z):
        i, j = int(L), int(A)
        r = rnd(i, j, seed)
        if i == 0 or j == 0:
            return ("verde", 2 + (r > 0.5)) if r > 0.25 else ("conc", 0)
        if oleo and (L - 9) ** 2 + ((A - 8) * 1.3) ** 2 < 14 + (vnoise(L / 2, A / 2, seed) - 0.5) * 16:
            return ("asf", 1) if r > 0.2 else ("escuro", 1)
        n = vnoise(L / 4, A / 4, seed, period=4)
        if n < 0.15 and r < 0.6:
            return ("conc", 1)
        return ("conc", 2) if r > 0.08 else ("conc", 1)
    return m


def floor_faixa_pedestre(seed):
    base = asphalt(seed)

    def m(k, L, A, z):
        if 3 <= A < 13:
            r = rnd(int(L), int(A), seed + 1)
            if r < 0.07 or vnoise(L / 4, A / 4, seed, period=4) < 0.12 and r < 0.5:
                return ("asf", 3)  # tinta gasta
            return ("branco", 2) if A < 12 else ("branco", 1)
        return base(k, L, A, z)
    return m


def floor_caminho(seed):
    """Caminho de pedras chatas na grama até a porta."""
    gr = floor_gramado(seed)

    def m(k, L, A, z):
        for q, (cl, ca) in enumerate(((4, 4), (12, 5), (5, 12), (12, 12.5))):
            d = ((L - cl) / 3.4) ** 2 + ((A - ca) / 3.0) ** 2 + (rnd(q, seed) - 0.5) * 0.3
            if d < 1:
                if d > 0.75:
                    return ("conc", 1)
                return ("conc", 3) if rnd(int(L), int(A), seed + q) > 0.2 else ("conc", 2)
        return gr(k, L, A, z)
    return m


def floor_adro(seed, musgo=0.0):
    """Adro da igreja: lajotas de pedra irregulares; musgo nas juntas."""
    def m(k, L, A, z):
        row = int(A // 5)
        u = L + rnd(row, seed) * 8
        r = rnd(int(u // 8), row, seed + 1)
        if A % 5 < 0.9 or u % 8 < 0.9:
            if musgo and rnd(int(L), int(A), seed + 2) < musgo:
                return ("verde", 2)
            return ("conc", 0)
        if rnd(int(L), int(A), seed + 3) < 0.06:
            return ("conc", 1)
        return ("conc", 2 + int(r * 2.6))
    return m


def placa_rua_boxes(texto, orient):
    """Placa de nome de rua verde num poste de metal (texto centrado, lê na _x e na _y)."""
    w = text_width(texto) + 6
    cl = 8

    def lamina(k, L, A, z):
        if k != "side":
            return ("verde", 2)
        if abs(L - (cl - w / 2)) < 0.6 or abs(L - (cl + w / 2)) < 0.8 or z < 64.6 or z >= 73.4:
            return ("branco", 2)
        if label_on(texto, L, z, cl, 71, orient, pt=True):
            return ("branco", 2)
        return ("verde", 2) if rnd(int(L), int(z), 1157) > 0.05 else ("verde", 1)
    return [Box(7, 7, 0, 9, 9, 76, ("conc", 2)), Box(cl - w / 2, 9, 64, cl + w / 2, 10, 74, lamina)]


def placa_aviso_boxes(texto, orient, cor=("laranja", 2), letra=("asf", 0), n_cel=4, seed=1158):
    """Placa de aviso em 2 postes (evacuação, água imprópria): 2 linhas, pichada de leve."""
    n = n_cel * CELL
    linhas = texto.split("|")

    def board(k, L, A, z):
        u = L if orient == "x" else n - L
        if k != "side":
            return (cor[0], cor[1] - 1)
        if u < 2 or u >= n - 2 or z < 34 or z >= 56:
            return ("branco", 2)
        if label_on(linhas[0], L, z, n / 2, 52, orient, pt=True):
            return letra
        if len(linhas) > 1 and label_on(linhas[1], L, z, n / 2, 43, orient, pt=True):
            return letra
        if rnd(int(L), int(z), seed) < 0.04:
            return ("creme", 1)
        return cor
    return [Box(6, 7, 0, 9, 10, 58, ("conc", 2)), Box(n - 9, 7, 0, n - 6, 10, 58, ("conc", 2)),
            Box(0, 10, 32, n, 11, 58, board)]


# --- viatura ---

def carro_policia_boxes(orient, aberta=False):
    """Viatura branca com faixa azul e POLÍCIA nas portas, giroflex (azul e âmbar), para-choque de impulsão."""
    def pintura(k, L, A, z):
        if k == "side" and 9.5 <= z < 17 and 8 <= L < 104:
            if label_on("POLÍCIA", L, z, 66, 15, orient, pt=True):
                return ("branco", 2)
            return ("azul", 0)
        if k == "side" and 8.5 <= z < 9.5 and 8 <= L < 104:
            return ("azul", 1)
        if k == "top" and 46 <= L < 58 and 8 <= A < 40:
            return ("azul", 1)  # teto azul (número)
        return None
    b = car_boxes("sedan", "branco", 1160, 0.12, ("dianteira",) if aberta else (), 0, False, pintura)
    for a0 in range(9, 39, 3):
        cor = ("azul", 2) if (a0 // 3) % 2 else ("ambar", 1)
        if a0 in (21, 24):
            cor = ("conc", 3)
        b.append(Box(60, a0, 37, 66, a0 + 3, 40, lambda k, L, A, z, c=cor: c if k != "end" else (c[0], max(0, c[1] - 1))))
    b.append(Box(59, 8, 36.5, 67, 40, 37.5, ("asf", 1)))
    b.append(Box(113, 8, 6, 116, 40, 18, ("asf", 1)))  # para-choque de impulsão
    b.append(Box(113, 12, 18, 116, 14, 22, ("asf", 1)))
    b.append(Box(113, 34, 18, 116, 36, 22, ("asf", 1)))
    return b


# --- igreja ---

def vitral(L, z, l0, l1, z0, z1, seed):
    """Vitral em chumbo: losangos âmbar, azul e verde (sem vermelho)."""
    u, v = L - l0, z - z0
    if (u + v * 0.5) % 4 < 0.7 or (u - v * 0.5) % 4 < 0.7:
        return ("escuro", 1)
    q = rnd(int((u + v * 0.5) // 4), int((u - v * 0.5) // 4), seed)
    return [("ambar", 1), ("azul", 1), ("verde", 3), ("ambar", 2), ("azul", 2), ("vidro", 2)][int(q * 6)]


def ogiva(L, z, cl, half, zs):
    """Dentro de um arco ogival centrado em cl, meia largura half, nascendo em zs?"""
    if z < zs:
        return abs(L - cl) < half
    return (L - (cl - half)) ** 2 + (z - zs) ** 2 < (2 * half) ** 2 and \
        (L - (cl + half)) ** 2 + (z - zs) ** 2 < (2 * half) ** 2


def wall_igreja_ext(tipo, u0=0):
    """Igreja por fora: pedra clara, vitrais ogivais, porta dupla (dois módulos, u0 0 ou 16)."""
    pedra = clad_pedra(1161, 7)
    H = IGREJA_H

    def m(k, L, A, z):
        if k != "side":
            return ("conc", 4) if k == "top" else ("conc", 3)
        u = L + u0
        if z >= H - 5:
            return ("conc", 4) if z >= H - 2 or int(u) % 4 else ("conc", 2)  # cornija
        if z < 8:
            return ("conc", 1) if int(u) % 8 and int(z) != 7 else ("conc", 0)  # embasamento
        if tipo in ("janela", "janela_quebrada", "tabuas"):
            if ogiva(L, z, 8, 5, 82) and z >= 33:
                if not ogiva(L, z, 8, 4, 82) or z < 37:
                    return ("conc", 4)  # moldura
                if tipo == "tabuas" and z < 92:
                    k2 = int((z - 37) // 6)
                    if (z - 37) % 6 < 0.8:
                        return ("escuro", 0)
                    return ("marrom", 2 + (k2 % 2))
                if tipo == "janela_quebrada":
                    d = math.hypot((L - 8) * 1.6, z - 62) + (rnd(int(L), int(z), 1162) - 0.5) * 6
                    if d < 12:
                        return ("escuro", 0) if d < 10 else ("vidro", 2)
                return vitral(L, z, 4, 12, 37, 96, 1163)
            if 3 <= L < 13 and 33 <= z < 36:
                return ("conc", 4)  # peitoril
        if tipo == "contraforte" and 5 <= L < 11:
            return ("conc", 1)
        if tipo == "porta" and ogiva(L, z, 8, 5, 46):
            if not ogiva(L, z, 8, 4, 46):
                return ("conc", 4)
            if int(z) in (14, 34) or abs(L - 8) < 0.4:
                return ("asf", 1)  # ferragens
            return ("marrom", 1) if int(L) % 3 else ("marrom", 0)
        if tipo in ("porta_dupla", "porta_dupla_aberta"):
            d = math.hypot(u - 16, z - 108)
            if d < 11:  # rosácea sobre a porta
                if d >= 9.6:
                    return ("conc", 4)
                ang = math.atan2(z - 108, u - 16)
                if d < 2.5 or abs((ang * 6 / math.pi) % 2 - 1) < 0.16 or abs(d - 6) < 0.5:
                    return ("escuro", 1)
                return [("azul", 1), ("ambar", 1), ("verde", 3), ("ambar", 2)][int((ang + math.pi) * 6 / math.pi) % 4]
            if ogiva(u, z, 16, 14.5, 62) and not ogiva(u, z, 16, 11, 62):  # arquivolta em 3 anéis
                if not ogiva(u, z, 16, 13.5, 62):
                    return ("conc", 2)
                if not ogiva(u, z, 16, 12, 62):
                    return ("branco", 2) if int(z) % 7 else ("conc", 4)
                return ("conc", 1)
            if ogiva(u, z, 16, 11, 62):
                if z >= 66:  # tímpano
                    if math.hypot(u - 16, z - 78) < 5:
                        return vitral(u, z, 11, 21, 73, 83, 1164)
                    return ("conc", 3) if math.hypot(u - 16, z - 78) > 6 else ("conc", 4)
                if tipo == "porta_dupla_aberta":
                    if abs(u - 16) > 8 and z < 58:
                        if int(z) in (12, 13, 40, 41):
                            return ("asf", 1)
                        return ("marrom", 2) if abs(u - 16) > 9.5 else ("marrom", 1)  # folhas abertas para dentro
                    g = math.hypot((u - 16) * 0.7, (z - 4) * 0.6)
                    if z < 3:
                        return ("ambar", 1) if abs(u - 16) < 6 else ("marrom", 0)  # chão iluminado
                    if g < 5:
                        return ("ambar", 2) if g < 2.5 else ("ambar", 1)  # luz das velas
                    if g < 9:
                        return ("ambar", 0) if rnd(int(u), int(z), 1173) > 0.3 else ("marrom", 0)
                    return ("escuro", 0) if g > 12 or rnd(int(u), int(z), 1174) > 0.3 else ("marrom", 0)
                if abs(u - 16) < 0.6 or 64 <= z < 66:
                    return ("marrom", 0)
                if int(z) in (12, 13, 40, 41):
                    return ("asf", 1)  # dobradiças
                if 13 <= u < 15.5 and 30 <= z < 33 or 16.5 <= u < 19 and 30 <= z < 33:
                    return ("asf", 2)  # argolas
                if (int(u) % 4 == 0 and int(z) % 6 == 3):
                    return ("asf", 2)  # cravos
                return ("marrom", 2) if int(u) % 3 else ("marrom", 1)
        if tipo == "rosacea" and math.hypot(L - 8, z - 96) < 8:
            d = math.hypot(L - 8, z - 96)
            if d >= 7:
                return ("conc", 4)
            ang = math.atan2(z - 96, L - 8)
            if d < 2 or abs((ang * 8 / math.pi) % 2 - 1) < 0.18:
                return ("escuro", 1)
            return [("azul", 1), ("ambar", 1), ("verde", 3), ("ambar", 2)][int((ang + math.pi) * 8 / math.pi) % 4]
        return pedra(u, z)
    return m


def igreja_wall_boxes(tipo):
    if tipo == "porta_dupla_esq":
        return [Box(0, 0, 0, CELL, WALL_T, IGREJA_H, wall_igreja_ext("porta_dupla", 0)),
                Box(3, WALL_T, 0, CELL, WALL_T + 10, 4, ("conc", 3))]
    if tipo == "porta_dupla_dir":
        return [Box(0, 0, 0, CELL, WALL_T, IGREJA_H, wall_igreja_ext("porta_dupla", 16)),
                Box(0, WALL_T, 0, 13, WALL_T + 10, 4, ("conc", 3))]
    if tipo == "porta_dupla_aberta_esq":
        return [Box(0, 0, 0, CELL, WALL_T, IGREJA_H, wall_igreja_ext("porta_dupla_aberta", 0)),
                Box(3, WALL_T, 0, CELL, WALL_T + 10, 4, ("conc", 3))]
    if tipo == "porta_dupla_aberta_dir":
        return [Box(0, 0, 0, CELL, WALL_T, IGREJA_H, wall_igreja_ext("porta_dupla_aberta", 16)),
                Box(0, WALL_T, 0, 13, WALL_T + 10, 4, ("conc", 3))]
    b = [Box(0, 0, 0, CELL, WALL_T, IGREJA_H, wall_igreja_ext(tipo))]
    if tipo == "contraforte":
        pedra = clad_pedra(1165, 7)
        m = lambda k, L, A, z: pedra(L if k == "side" else A, z) if k != "top" else ("conc", 4)
        b += [Box(5, WALL_T, 0, 11, WALL_T + 10, 50, m), Box(5, WALL_T, 50, 11, WALL_T + 6, 90, m),
              Box(5, WALL_T, 90, 11, WALL_T + 2, 110, m)]
    if tipo == "porta":
        b.append(Box(2, WALL_T, 0, 14, WALL_T + 6, 3, ("conc", 3)))
    return b


def igreja_corner_boxes():
    face = wall_igreja_ext("lisa")

    def m(k, L, A, z):
        if k == "top":
            return ("conc", 4)
        uu = (L if k == "side" else A)
        if 8 <= z < IGREJA_H - 5 and int(z // 7) % 2 == (uu < 2):
            return ("conc", 4)  # cunhais
        return face("side", uu + 6, A, z)
    return [Box(0, 0, 0, WALL_T + 2, WALL_T + 2, IGREJA_H, m)]


def torre_igreja_boxes():
    """Torre sineira (3 x 3): base de pedra, janelinhas, campanário com sino, flecha de ardósia e cruz."""
    pedra = clad_pedra(1166, 7)
    Z1, Z2, Z3 = 196, 240, 248  # base, campanário, cornija

    def base(k, L, A, z):
        if k == "top":
            return ("conc", 4)
        u = L if k == "side" else A
        if (u < 3 or u >= 45) and int(z // 7) % 2 == (u < 3):
            return ("conc", 4)  # cunhais
        if ogiva(u, z, 24, 3, 150) and 130 <= z:
            return ("escuro", 0) if ogiva(u, z, 24, 2, 150) else ("conc", 4)  # seteira
        if k == "side" and 100 <= z < 116 and abs(u - 24) < 8:  # relógio parado
            d = math.hypot(u - 24, z - 108)
            if d < 7:
                if d >= 6:
                    return ("conc", 4)
                if seg_dist(u, z, 24, 108, 24, 112) < 0.6 or seg_dist(u, z, 24, 108, 27, 106) < 0.6:
                    return ("escuro", 0)
                return ("creme", 3) if d > 1 else ("escuro", 0)
        if z >= Z1 - 4:
            return ("conc", 4) if z >= Z1 - 2 else ("conc", 3)
        if z < 8:
            return ("conc", 1)
        return pedra(u, z)

    def campanario(k, L, A, z):
        if k == "top":
            return ("conc", 4)
        u = L if k == "side" else A
        if z < Z1 + 4:
            return ("conc", 4) if z >= Z1 + 2 else ("conc", 3)  # parapeito
        for c in (14, 34):
            if ogiva(u, z, c, 7, Z1 + 26):
                if not ogiva(u, z, c, 6, Z1 + 26):
                    return ("conc", 4)
                if c == 34 and k == "side" and Z1 + 8 <= z < Z1 + 24 and abs(u - 34) < 6.5 - (z - (Z1 + 8)) * 0.25:
                    return ("ambar", 1) if u < 33 else ("ambar", 0)  # sino
                if c == 34 and k == "side" and Z1 + 5 <= z < Z1 + 8 and abs(u - 34) < 1.2:
                    return ("ambar", 0)  # badalo
                if int(z - Z1) % 4 == 0 and z < Z1 + 22:
                    return ("marrom", 1)  # venezianas
                return ("escuro", 0)
        return pedra(u, z)
    b = [Box(0, 0, 0, 48, 48, Z1, base), Box(1, 1, Z1, 47, 47, Z2, campanario),
         Box(-1, -1, Z2, 49, 49, Z3, lambda k, L, A, z: ("conc", 4) if k == "top" or z >= Z3 - 2 else ("conc", 3))]
    tm = telha_mat("ardosia", 1167)
    H = 110
    for q in range(H):
        w = 23 * (1 - q / H)
        if w < 0.6:
            break
        b.append(Box(24 - w, 24 - w, Z3 + q, 24 + w, 24 + w, Z3 + q + 1,
                     lambda k, L, A, z, q=q: tm(k, L + A, q, -99) if k == "top" else (("azul", 0) if q % 3 == 0 else ("azul", 1))))
    zc = Z3 + H - 6
    cruz = lambda k, L, A, z: ("ambar", 1) if k != "end" else ("ambar", 0)
    b.append(Box(23, 23, zc, 25, 25, zc + 22, cruz))
    b.append(Box(19, 23, zc + 13, 29, 25, zc + 15, cruz))
    return b


def igreja_roof_boxes():
    pedra = clad_pedra(1168, 7)
    return roof_gable_boxes(IGREJA_H, IGREJA_FUNDO, "ardosia", 0.95, pedra, ("conc", 4), 1169, vent=False)


def placa_igreja_boxes(orient):
    """Quadro de avisos da igreja em moldura de madeira com telhadinho (5 células)."""
    n = 80
    linhas = TEXTO_IGREJA.split("|")

    def board(k, L, A, z):
        u = L if orient == "x" else n - L
        if k != "side":
            return ("marrom", 2)
        if u < 3 or u >= n - 3 or z < 30 or z >= 58:
            return ("marrom", 3) if rnd(int(L), int(z), 1170) > 0.15 else ("marrom", 1)
        if label_on(linhas[0], L, z, n / 2, 52, orient, pt=True):
            return ("branco", 2)
        if len(linhas) > 1 and label_on(linhas[1], L, z, n / 2, 41, orient, pt=True):
            return ("ambar", 2)
        if 45 <= z < 46 and 10 <= u < n - 10:
            return ("creme", 1)
        return ("asf", 0) if rnd(int(L), int(z), 1171) > 0.04 else ("asf", 1)
    post = lambda k, L, A, z: wood(k, L, A, z, 2)
    return [Box(8, 5, 0, 12, 9, 62, post), Box(n - 12, 5, 0, n - 8, 9, 62, post),
            Box(2, 9, 28, n - 2, 11, 60, board),
            Box(0, 5, 60, n, 14, 63, lambda k, L, A, z: ("marrom", 1) if k != "top" else ("marrom", 2))]


def banco_adro_boxes():
    """Banco de madeira e ferro (3 x 1), encosto em A baixo."""
    w = lambda k, L, A, z: wood(k, L, A, z, 2)
    b = []
    for l in (3, 42):
        b.append(Box(l, 4, 0, l + 2, 13, 2, ("asf", 1)))
        b.append(Box(l, 11, 0, l + 2, 12, 12, ("asf", 1)))
        b.append(Box(l, 4, 0, l + 2, 5, 26, ("asf", 1)))
    for a in (6, 8.5, 11):
        b.append(Box(1, a, 12, 47, a + 2, 13.5, w))
    for z in (16, 20, 24):
        b.append(Box(1, 3.5, z, 47, 4.5, z + 2.5, w))
    return b


def poste_lampiao_boxes():
    """Poste de ferro antigo com lampião apagado (adro, praça)."""
    ferro = lambda k, L, A, z: ("asf", 1) if k != "top" else ("asf", 2)
    b = cyl(8, 8, 3, 0, 6, ferro) + cyl(8, 8, 1.2, 6, 78, ferro)
    b += cyl(8, 8, 2, 78, 80, ferro)
    b.append(Box(4, 4, 80, 12, 12, 81, ferro))
    for l, a in ((4.5, 4.5), (10.5, 4.5), (4.5, 10.5), (10.5, 10.5)):
        b.append(Box(l, a, 81, l + 1, a + 1, 92, ferro))
    b.append(Box(5.5, 5.5, 81, 10.5, 10.5, 92, lambda k, L, A, z: ("creme", 2) if k != "top" else ("creme", 3)))
    for q in range(5):
        w = 4.5 - q
        b.append(Box(8 - w, 8 - w, 92 + q, 8 + w, 8 + w, 93 + q, ferro))
    return b


def grade_ferro_boxes():
    """Gradil de ferro com lanças entre pilaretes de pedra (2 células)."""
    pedra = clad_pedra(1172, 7)
    m = lambda k, L, A, z: pedra(L if k == "side" else A, z) if k != "top" else ("conc", 4)
    b = [Box(0, 4, 0, 5, 12, 38, m), Box(-0.5, 3.5, 38, 5.5, 12.5, 40, ("conc", 4))]
    b.append(Box(5, 6, 0, 32, 10, 6, m))
    for z0, z1 in ((10, 11.5), (28, 29.5)):
        b.append(Box(5, 7.5, z0, 32, 8.5, z1, ("asf", 0)))
    for l in range(7, 32, 3):
        b.append(Box(l, 7.5, 6, l + 1, 8.5, 33, ("asf", 0)))
        b.append(Box(l - 0.3, 7.2, 33, l + 1.3, 8.8, 35, ("asf", 1)))
    return b


def catalog_bairro(P, floor, obj, nat):
    """Peças da T-094 (no fim do catálogo; nenhuma peça existente muda)."""
    def parede(nome, h, boxes, solido, desc, orients=("x", "y"), prio=1):
        P.append(dict(nome=nome, grupo="parede", camada="parede", prioridade=prio, nl=1, na=1, altura=h,
                      orients=orients, boxes=boxes, contorno=False, solido=solido, descricao=desc))

    def decal(nome, nl, na, fn, desc, prio=1):
        obj(nome, prio, nl, na, 0, [Box(0, 0, 0, nl * CELL, na * CELL, 0, lambda k, L, A, z: fn(L, A))], desc,
            contorno=False, camada="decoracao", solido=False, grupo="decoracao")

    # chão
    floor("chao_entrada", 1, floor_entrada(1180), "Entrada de garagem: placas de concreto com grama nas juntas")
    floor("chao_entrada_b", 1, floor_entrada(1181, oleo=True), "Entrada de garagem com mancha de óleo")
    floor("chao_caminho", 1, floor_caminho(1182), "Caminho de pedras chatas na grama (até a porta)")
    floor("chao_deck", 1, floor_deck(1183), "Deck de madeira da varanda (tábuas ao longo de L)", orients=("x", "y"))
    floor("chao_adro", 1, floor_adro(1184), "Adro da igreja: lajotas de pedra")
    floor("chao_adro_b", 1, floor_adro(1185, musgo=0.5), "Adro com musgo nas juntas")
    floor("chao_faixa_pedestre", 1, floor_faixa_pedestre(1186),
          "Faixa de pedestre: 1 listra por célula ao longo de L (na rua ao longo de x use a _x)", orients=("x", "y"))
    decal("decal_brinquedos", 2, 2, decal_brinquedos_fn(1187), "Brinquedos espalhados na grama (bola, blocos, boneco)")
    decal("decal_bicicleta", 2, 1, bicicleta_fn(), "Bicicleta caída no chão", 1)
    decal("decal_bicicleta_infantil", 2, 1, bicicleta_fn(True, ("ambar", 1)), "Bicicleta infantil caída (rodinhas)")

    # casas: paredes de fora, cantos, telhados, chaminés
    desc_t = {"lisa": "lisa", "porta": "porta da frente (degrau, luminária)", "porta_aberta": "porta aberta (folha para dentro)",
              "porta_fundos": "porta dos fundos/cozinha", "porta_tabuas": "porta pregada com tábuas",
              "janela": "janela", "janela_quebrada": "janela quebrada", "tabuas": "janela tapada com tábuas",
              "garagem": "porta de garagem (contínua de célula em célula)", "garagem_aberta": "garagem meio aberta"}
    for estilo, cfg in CASAS.items():
        H = casa_h(cfg)
        tipos = CASA_TIPOS + (("garagem", "garagem_aberta") if cfg.get("garagem") else ())
        for tipo in tipos:
            solido = tipo not in ("porta", "porta_aberta", "porta_fundos")
            parede(f"parede_{estilo}_ext_{tipo}", H, lambda o, e=estilo, t=tipo: casa_wall_boxes(e, t), solido,
                   f"Casa ({cfg['desc']}), face frente: {desc_t[tipo]}",
                   prio=1 if tipo in ("lisa", "porta", "janela") else 2)
        parede(f"canto_{estilo}_ext", H, casa_corner_boxes(estilo), True, f"Canto externo da {estilo.replace('_', ' ')}",
               orients=("-",))
        if cfg["telha"] == "laje":
            obj(f"telhado_{estilo}", 1, 1, 1, REBOCO_ROOF, laje_casa_boxes(1188), "Laje da casa de reboco (manta e brita)",
                contorno=False, camada="telhado", solido=False, grupo="telhado", elevacao=REBOCO_ROOF - 4)
            obj(f"telhado_{estilo}_b", 2, 1, 1, REBOCO_ROOF, laje_casa_boxes(1189, True), "Laje da casa de reboco com poça",
                contorno=False, camada="telhado", solido=False, grupo="telhado", elevacao=REBOCO_ROOF - 4)
        else:
            obj(f"telhado_{estilo}", 1, 1, cfg["fundo"], int(math.ceil(casa_ridge(cfg))), casa_roof_boxes(estilo),
                f"Telhado de duas águas da {estilo.replace('_', ' ')} ({cfg['telha'].replace('_', ' ')}), módulo de 1 célula "
                f"x {cfg['fundo']} de fundo; a _y vira oitão para a frente", ("x", "y"), contorno=False, camada="telhado",
                solido=False, grupo="telhado", elevacao=H)
            obj(f"telhado_{estilo}_b", 1, 1, cfg["fundo"], int(math.ceil(casa_ridge(cfg))), casa_roof_boxes(estilo, 1),
                f"Variação do telhado da {estilo.replace('_', ' ')} (alternar com o módulo comum para quebrar a repetição)",
                ("x", "y"), contorno=False, camada="telhado", solido=False, grupo="telhado", elevacao=H)
        if cfg.get("chamine"):
            h = int(casa_ridge(cfg)) + 10
            obj(f"chamine_{estilo}", 1, 1, 1, h + 6, chamine_boxes(cfg["chamine"], h),
                f"Chaminé de {cfg['chamine']} encostada no oitão da {estilo.replace('_', ' ')} (célula fora da parede +x)")
    # varanda
    obj("varanda_coluna", 1, 1, 1, VARANDA_Z, varanda_coluna_boxes(), "Coluna branca da varanda (borda da frente da célula)")
    obj("varanda_coluna_madeira", 1, 1, 1, VARANDA_Z, varanda_coluna_boxes(("marrom", 2)), "Coluna de madeira da varanda")
    obj("varanda_cobertura", 1, 1, 3, VARANDA_Z + 6, varanda_cobertura_boxes(),
        "Cobertura da varanda (1 x 3, água única, beiral branco), encosta na fachada", ("x", "y"), contorno=False,
        camada="telhado", solido=False, grupo="telhado", elevacao=VARANDA_Z - 6)
    obj("varanda_cobertura_metal", 2, 1, 3, VARANDA_Z + 6, varanda_cobertura_boxes("metal_verde", ("creme", 3)),
        "Cobertura da varanda de chapa verde", ("x", "y"), contorno=False, camada="telhado", solido=False, grupo="telhado",
        elevacao=VARANDA_Z - 6)
    obj("varanda_guarda_corpo", 1, 1, 1, 24, guarda_corpo_boxes(), "Guarda-corpo branco da varanda (borda +A)", ("x", "y"),
        contorno=False)
    obj("varanda_guarda_corpo_madeira", 2, 1, 1, 24, guarda_corpo_boxes(("marrom", 2)), "Guarda-corpo de madeira",
        ("x", "y"), contorno=False)
    obj("cadeira_balanco", 1, 1, 1, 36, cadeira_balanco_boxes(), "Cadeira de balanço com manta (varanda)", ("x", "y"))
    # cercas, muros, portões
    for nome, tipo, sol, desc in (("cerca_ripas", "modulo", True, "Cerca alta de ripas (módulo de 2 células)"),
                                  ("cerca_ripas_portao", "portao", True, "Portão da cerca de ripas (fechado)"),
                                  ("cerca_ripas_portao_aberto", "portao_aberto", False, "Portão da cerca de ripas aberto para +A"),
                                  ("cerca_ripas_fim", "fim", True, "Mourão que fecha a cerca de ripas")):
        nl = 1 if tipo == "fim" else 2
        na = 3 if tipo == "portao_aberto" else 1
        obj(nome, 1, nl, na, 48, cerca_ripas_boxes(tipo), desc, ("x", "y"), solido=sol)
    obj("cerca_madeira_portao", 1, 2, 1, 31, cerca_madeira_portao_boxes(), "Portão da cerca de estacas (fechado)", ("x", "y"))
    obj("cerca_madeira_portao_aberto", 1, 2, 2, 31, cerca_madeira_portao_boxes(True), "Portão da cerca de estacas aberto",
        ("x", "y"), solido=False)
    obj("muro_baixo", 1, 2, 1, 25, muro_baixo_boxes(), "Mureta de tijolo com capa (2 células)", ("x", "y"))
    obj("muro_pilar", 1, 1, 1, 47, muro_pilar_boxes(), "Pilar de tijolo com luminária (ponta da mureta, portão)")
    obj("muro_pilar_b", 2, 1, 1, 37, muro_pilar_boxes(False), "Pilar de tijolo sem luminária")
    obj("portao_ferro", 1, 2, 1, 33, portao_ferro_boxes(), "Portão de ferro (2 células)", ("x", "y"))
    obj("portao_ferro_aberto", 1, 2, 3, 33, portao_ferro_boxes(True), "Portão de ferro aberto para +A", ("x", "y"), solido=False)
    obj("cerca_viva", 1, 2, 1, 32, cerca_viva_boxes(), "Cerca viva podada (2 células)", ("x", "y"), contorno=True)
    obj("cerca_viva_falha", 2, 2, 1, 32, cerca_viva_boxes(True, 1190), "Cerca viva com falha (dá para passar)", ("x", "y"),
        solido=False)
    # pátio
    obj("varal", 1, 4, 1, 52, varal_boxes(), "Varal com lençol e roupas (4 células)", ("x", "y"), contorno=False)
    obj("varal_uniforme", 1, 4, 1, 52, varal_boxes(True), "Varal com farda azul da polícia e cesto", ("x", "y"), contorno=False)
    obj("balanco", 1, 4, 2, 57, balanco_boxes(), "Balanço de cavalete, um assento torto", ("x", "y"), contorno=False)
    obj("escorregador", 1, 4, 2, 40, escorregador_boxes(), "Escorregador (desce para +L)", ("x", "y"), contorno=False)
    obj("caixa_areia", 2, 2, 2, 8, caixa_areia_boxes(), "Caixa de areia com balde e pá", solido=False)
    obj("churrasqueira", 1, 1, 1, 30, churrasqueira_boxes(), "Churrasqueira de bola com a tampa aberta")
    obj("churrasqueira_tijolo", 1, 2, 1, 52, churrasqueira_tijolo_boxes(), "Churrasqueira de tijolo com chaminé", ("x", "y"))
    obj("galpao", 1, 3, 3, 64, galpao_boxes(), "Galpão de madeira verde (porta dupla em +A, janela em +L)", ("x", "y"))
    obj("galpao_metal", 2, 3, 2, 50, galpao_boxes("metal"), "Galpão de chapa azul com portas de correr", ("x", "y"))
    obj("casinha_cachorro", 1, 2, 2, 24, casinha_cachorro_boxes(), "Casinha de cachorro vazia, tigela e corrente solta",
        ("x", "y"))
    for cor in LIXEIRA_CORES:
        obj(f"lixeira_rodas_{cor}", 1, 1, 1, 36, lixeira_rodas_boxes(cor), f"Lixeira de rodas ({cor})")
    obj("lixeira_rodas_tombada", 1, 3, 1, 12, lixeira_rodas_boxes("verde", True), "Lixeira de rodas tombada com lixo",
        ("x", "y"), solido=False)
    obj("caixa_correio_tijolo", 1, 1, 1, 35, caixa_correio_tijolo_boxes(), "Caixa de correio em pilar de tijolo", ("x", "y"))
    obj("caixa_correio_casinha", 1, 1, 1, 40, caixa_correio_casinha_boxes(), "Caixa de correio em forma de casinha",
        ("x", "y"))
    obj("mesa_jardim", 1, 2, 2, 55, mesa_jardim_boxes(), "Mesa redonda de jardim com guarda-sol")
    obj("cadeira_jardim", 1, 1, 1, 26, cadeira_jardim_boxes(), "Cadeira de plástico branca (frente em +A)", ("x", "y"))
    obj("cadeira_jardim_tombada", 2, 1, 1, 12, cadeira_jardim_boxes(True), "Cadeira de plástico tombada", ("x", "y"),
        solido=False)
    obj("vaso_planta_ext", 1, 1, 1, 20, vaso_ext_boxes([(8, 8, 4.5, 8, "folha")]), "Vaso de barro com planta")
    obj("vasos_flores", 1, 2, 1, 20, vaso_ext_boxes([(6, 8, 4, 7, "flor"), (17, 6, 3, 6, "folha"), (26, 9, 4.5, 8, "seca")]),
        "Vasos de barro em grupo (flores, folhagem, planta seca)", ("x", "y"))
    obj("cortador_grama", 2, 2, 1, 28, cortador_grama_boxes(), "Cortador de grama largado (cabo para -L)", ("x", "y"), solido=False)
    obj("piscina_inflavel", 2, 3, 3, 10, piscina_inflavel_boxes(), "Piscina inflável com água turva e folhas")
    obj("galoes_agua", 1, 2, 1, 18, galoes_agua_boxes(), "Galões de água fervida enfileirados", ("x", "y"))
    obj("canteiro", 1, 2, 1, 14, canteiro_boxes(), "Canteiro de flores com borda de tijolo", ("x", "y"), solido=False)
    # rua
    for chave, texto in PLACAS_RUA:
        obj(f"placa_{chave}", 1, 1, 1, 76, lambda o, t=texto: placa_rua_boxes(t, o), f"Placa de rua {texto} (PLACAS_RUA)",
            ("x", "y"))
    obj("placa_evacuacao", 1, 5, 1, 58, lambda o: placa_aviso_boxes(TEXTO_EVACUACAO, o, n_cel=5),
        "Placa laranja da evacuação (TEXTO_EVACUACAO)", ("x", "y"))
    obj("placa_agua", 1, 4, 1, 58, lambda o: placa_aviso_boxes(TEXTO_AGUA, o, ("ambar", 2), ("asf", 0), 4, 1191),
        "Placa amarela de água imprópria (TEXTO_AGUA)", ("x", "y"))
    nat("arvore_c", 1, 1, lambda: arvore(1192, 124, 50), "Árvore grande de rua (copa larga)", h=124)
    nat("arvore_d", 2, 1, lambda: arvore(1193, 96, 38, autumn=True), "Árvore média amarelando", h=96)
    nat("arbusto_jardim", 1, 1, lambda: arbusto(1194, 12, 8, 2.8), "Arbusto de jardim", h=26)
    # viatura
    obj("carro_policia", 1, 7, 3, 42, lambda o: carro_policia_boxes(o), "Viatura da polícia fechada (POLÍCIA, giroflex)",
        ("x", "y"))
    obj("carro_policia_aberto", 1, 7, 5, 42, lambda o: carro_policia_boxes(o, True),
        "Viatura com a porta do motorista aberta (interagível: pistola, decisão 52); porta ocupa até A 70", ("x", "y"))
    # igreja
    desc_i = {"lisa": "lisa", "janela": "vitral ogival (âmbar, azul, verde)", "janela_quebrada": "vitral quebrado",
              "tabuas": "vitral tapado com tábuas", "contraforte": "com contraforte", "porta": "porta lateral ogival",
              "rosacea": "rosácea (vai no alto; parede lisa embaixo)",
              "porta_dupla_esq": "porta dupla, metade esquerda (com a _dir: 2 células)",
              "porta_dupla_dir": "porta dupla, metade direita",
              "porta_dupla_aberta_esq": "porta dupla aberta, luz de velas lá dentro (metade esquerda)",
              "porta_dupla_aberta_dir": "porta dupla aberta (metade direita)"}
    for tipo, desc in desc_i.items():
        parede(f"parede_igreja_ext_{tipo}", IGREJA_H, lambda o, t=tipo: igreja_wall_boxes(t),
               not (tipo.startswith("porta")), f"Igreja, face frente: {desc}")
    parede("canto_igreja_ext", IGREJA_H, igreja_corner_boxes(), True, "Canto da igreja com cunhais", orients=("-",))
    obj("telhado_igreja", 1, 1, IGREJA_FUNDO, 220, igreja_roof_boxes(),
        f"Telhado de ardósia da nave, módulo de 1 célula x {IGREJA_FUNDO}; a _y põe o oitão de pedra na frente",
        ("x", "y"), contorno=False, camada="telhado", solido=False, grupo="telhado", elevacao=IGREJA_H)
    obj("torre_igreja", 1, 3, 3, 380, torre_igreja_boxes(), "Torre sineira: relógio parado, sino, flecha e cruz (3 x 3)")
    obj("placa_igreja", 1, 5, 1, 63, placa_igreja_boxes, "Quadro da igreja (TEXTO_IGREJA)", ("x", "y"))
    obj("banco_adro", 1, 3, 1, 28, banco_adro_boxes(), "Banco de madeira e ferro do adro (encosto em -A)", ("x", "y"))
    obj("poste_lampiao", 1, 1, 1, 97, poste_lampiao_boxes(), "Poste de ferro com lampião apagado", contorno=False)
    obj("grade_ferro", 1, 2, 1, 40, grade_ferro_boxes(), "Gradil de ferro com pilarete de pedra (2 células)", ("x", "y"))


# --------------------------------------------------------------------------------------
# Interiores das casas e da igreja (T-095; decisões 44, 56, 58). Cada casa da T-094 ganha a família
# de paredes de dentro (acabamento, rodapé, azulejo, porta e janela próprios), mesma convenção das
# _int da T-078 (o gerador de mapas usa `parede_{estilo}_int_*`, `parede_{estilo}_corte_*`,
# `canto_{estilo}_corte_*`). Pisos, escada dos sobrados, mobília comum e os traços de cada família
# (docs/narrativa.md, "Casas das primeiras ruas"); igreja por dentro (nave, bancos, altar, velas,
# cobertores, água lacrada, sacristia, baú da T-101).
# --------------------------------------------------------------------------------------

Z_ARMARIO = 24  # tampo dos armários da cozinha das casas
Z_ALTAR = 28  # tampo do altar
Z_MESINHA = 18  # tampo da mesinha de remédios
IGREJA_INT_H = IGREJA_H  # paredes da nave por dentro (mesma altura de fora)
INT_H["igreja"] = IGREJA_INT_H


# --- acabamentos (cor por pixel da face; L ao longo da parede, z altura) ---

def pap_listras(a, b, linha, seed):
    """Papel de parede listrado e desbotado."""
    def f(L, z):
        i, zi = int(L), int(z)
        u = i % 8
        if u == 0:
            return linha
        c = a if u < 4 else b
        if vnoise(L / 9, z / 9, seed) < 0.22:
            return (c[0], max(0, c[1] - 1))  # desbotado / mancha
        return c if rnd(i, zi, seed) > 0.04 else (c[0], max(0, c[1] - 1))
    return f


def lambri(c, junta, seed, passo=4, nos=False):
    """Tábuas verticais (lambri)."""
    def f(L, z):
        i, zi = int(L), int(z)
        if i % passo == 0:
            return junta
        if nos and rnd(i // passo, zi // 9, seed) < 0.07 and zi % 9 in (3, 4):
            return junta  # nó da madeira
        r = rnd(i, zi // 3, seed + 1)
        return c if r > 0.12 else (c[0], max(0, c[1] - 1))
    return f


def tinta(c, c2, seed, p=0.06):
    """Parede pintada com manchas suaves."""
    def f(L, z):
        if vnoise(L / 7, z / 7, seed) < 0.16 or rnd(int(L), int(z), seed) < p:
            return c2
        return c
    return f


def pap_folhas(seed):
    """Papel verde com raminhos creme em grade desencontrada (casa verde)."""
    def f(L, z):
        i, zi = int(L), int(z)
        row = zi // 8
        u = (i + (4 if row % 2 else 0)) % 8
        v = zi % 8
        if (u, v) in ((3, 3), (4, 4), (5, 3), (4, 2)):
            return ("creme", 2) if (u, v) != (4, 2) else ("verde", 5)
        if (u, v) == (4, 5):
            return ("verde", 3)
        return ("verde", 4) if rnd(i, zi, seed) > 0.05 else ("verde", 3)
    return f


def pap_velho(seed):
    """Papel antigo amarelado em losangos, descascando (reboco aparece) e com umidade."""
    def f(L, z):
        i, zi = int(L), int(z)
        n = vnoise(L / 9, z / 9, seed)
        if n < 0.1:
            return ("conc", 1) if n < 0.08 else ("creme", 0)  # descascado
        if (z > 64 or z < 16) and vnoise(L / 5, z / 3, seed + 1) < 0.3:
            return ("terra", 2) if rnd(i, zi, seed) < 0.6 else ("creme", 0)  # umidade
        if (i + zi) % 8 == 0 or (i - zi) % 8 == 0:
            return ("creme", 1) if rnd(i, zi, seed + 2) > 0.25 else ("marrom", 3)
        if (i + zi) % 8 == 4 and (i - zi) % 8 == 4:
            return ("ambar", 0)
        return ("creme", 2) if rnd(i, zi, seed + 3) > 0.06 else ("creme", 1)
    return f


# Por estilo (as 7 casas da T-094): parede de cima/baixo, rodapé (altura, cor), sanca, porta interna
# (cor, tipo), batente, moldura da janela, azulejo (peça, alternada, faixa, largura, altura).
CASA_INT = {
    "casa_azul": dict(alto=pap_listras(("creme", 2), ("creme", 3), ("ambar", 0), 1301),
                      baixo=lambri(("marrom", 2), ("marrom", 1), 1302), rail=(28, 30, ("marrom", 3)),
                      rodape=(4, ("marrom", 1)), sanca=("creme", 3), porta=("branco", 1), porta_tipo="almofada",
                      batente=("branco", 2), moldura=("branco", 2),
                      azulejo=(("creme", 3), ("creme", 2), ("azul", 1), 8, 8),
                      desc="papel listrado creme sobre lambri de madeira; portas brancas almofadadas"),
    "casa_tijolo": dict(alto=tinta(("vidro", 2), ("azul", 2), 1303), rodape=(5, ("branco", 2)), sanca=("branco", 2),
                        porta=("marrom", 1), porta_tipo="lisa", batente=("branco", 2), moldura=("branco", 2),
                        azulejo=(("branco", 2), ("branco", 1), ("verde", 3), 8, 6),
                        desc="pintura azul-acinzentada, rodapé branco alto; portas lisas de madeira escura"),
    "casa_branca": dict(alto=tinta(("creme", 3), ("creme", 2), 1304), baixo=lambri(("branco", 2), ("branco", 1), 1305, 5),
                        rail=(26, 28, ("verde", 2)), rodape=(4, ("branco", 1)), sanca=("branco", 2),
                        porta=("branco", 2), porta_tipo="almofada", batente=("verde", 2), moldura=("verde", 2),
                        azulejo=(("branco", 2), ("azul", 2), ("azul", 1), 6, 6),
                        desc="creme claro sobre lambri branco com friso verde; portas brancas, batente verde"),
    "casa_chale": dict(alto=lambri(("marrom", 3), ("marrom", 1), 1306, 5, nos=True), rodape=(5, ("marrom", 0)),
                       sanca=("marrom", 1), porta=("marrom", 2), porta_tipo="rustica", batente=("marrom", 1),
                       moldura=("marrom", 1), azulejo=(("creme", 2), ("laranja", 0), ("marrom", 2), 8, 8),
                       desc="tudo em madeira (lambri com nós); portas rústicas de tábuas com travessa em Z"),
    "casa_reboco": dict(alto=tinta(("branco", 2), ("conc", 3), 1307, 0.03), rodape=(3, ("asf", 2)),
                        sanca=("branco", 2), porta=("conc", 3), porta_tipo="lisa_metal", batente=("conc", 3),
                        moldura=("asf", 2), azulejo=(("conc", 3), ("conc", 2), None, 12, 8),
                        desc="branca lisa, rodapé grafite fino; portas lisas cinza com puxador de metal"),
    "casa_verde": dict(alto=pap_folhas(1308), baixo=tinta(("creme", 2), ("creme", 1), 1309), rail=(30, 32, ("creme", 3)),
                       rodape=(5, ("creme", 1)), sanca=("creme", 3), porta=("creme", 3), porta_tipo="almofada",
                       batente=("creme", 3), moldura=("creme", 3),
                       azulejo=(("verde", 5), ("verde", 4), ("creme", 3), 8, 8),
                       desc="papel verde de raminhos sobre barrado creme; portas creme"),
    "casa_velha": dict(alto=pap_velho(1310), rodape=(8, ("marrom", 1)), sanca=("creme", 1), porta=("marrom", 2),
                       porta_tipo="almofada_gasta", batente=("marrom", 1), moldura=("marrom", 1),
                       azulejo=(("creme", 2), ("creme", 1), ("verde", 3), 8, 8), velho=True,
                       desc="papel antigo em losangos descascando, umidade, rodapé alto; portas almofadadas gastas"),
}
CASA_INT_TIPOS = [("", t) for t in ("lisa", "porta", "porta_aberta", "janela_noite", "janela_dia", "tabuas")] + \
                 [("azulejo", t) for t in ("lisa", "porta", "porta_aberta", "janela_noite", "janela_dia")]
Z_AZULEJO = 52  # azulejo até ~1,9 m; pintura acima


def casa_azulejo(cfg):
    tile, alt, faixa, w, h = cfg["azulejo"]
    velho = cfg.get("velho")

    def f(L, z):
        i, zi = int(L), int(z)
        if faixa and 36 <= z < 38:
            return faixa
        if i % w == 0 or zi % h == 0:
            return ("conc", 1) if velho and rnd(i, zi, 1311) < 0.3 else ("conc", 2)  # rejunte
        if velho and rnd(i // w, zi // h, 1312) < 0.06:
            return ("conc", 1)  # azulejo caído
        if velho and abs((L % w) - (z % h) * 0.8) < 0.4 and rnd(i // w, zi // h, 1313) < 0.3:
            return ("asf", 3)  # trinca
        if cfg["azulejo"][1] == ("azul", 2):  # xadrez (casa branca)
            return alt if (i // w + zi // h) % 2 else tile
        if z < 10 and rnd(i, zi, 1314) < (10 - z) / 30:
            return ("creme", 1)
        return alt if rnd(i // w, zi // h, 1315) < 0.12 else tile
    return f


def casa_finish(estilo, acab=""):
    """Material da parede de dentro (k, L, A, z)."""
    cfg = CASA_INT[estilo]
    H = ANDAR
    azul = casa_azulejo(cfg)

    def m(k, L, A, z):
        if k == "top":
            return cfg["sanca"]
        if z >= H - 3:
            return cfg["sanca"] if z < H - 1 else (cfg["sanca"][0], max(0, cfg["sanca"][1] - 1))
        rh, rc = cfg["rodape"]
        if acab == "azulejo":
            if z < Z_AZULEJO:
                return azul(L, z)
            if z < Z_AZULEJO + 1:
                return ("conc", 3)
            return cfg["alto"](L, z)
        if z < rh:
            return (rc[0], min(rc[1] + 1, 4)) if z >= rh - 1 else rc
        rail = cfg.get("rail")
        if rail and rail[0] <= z < rail[1]:
            return rail[2] if z >= rail[0] + 1 else (rail[2][0], max(0, rail[2][1] - 1))
        if rail and z < rail[0] and "baixo" in cfg:
            return cfg["baixo"](L, z)
        return cfg["alto"](L, z)
    return m


def casa_porta_int(cfg, L, z, gasta_seed=0):
    """Porta interna fechada (L 2..14, vão DOOR_H) no estilo da casa."""
    if not (2 <= L < 14 and z < DOOR_H + 2):
        return None
    if L < 3 or L >= 13 or z >= DOOR_H:
        return cfg["batente"]
    pr, pl = cfg["porta"]
    dk = (pr, max(0, pl - 1))
    t = cfg["porta_tipo"]
    if t == "lisa_metal":
        if 9 <= L < 12 and 27 <= z < 28.5:
            return ("conc", 4)
        if 9 <= L < 10 and 25 <= z < 30:
            return ("conc", 4)
        return (pr, pl) if rnd(int(L), int(z), 1316) > 0.03 else dk
    if 10 <= L < 11.5 and 26 <= z < 29:
        return ("ambar", 2) if t != "rustica" else ("asf", 1)
    if t == "lisa":
        return (pr, pl) if rnd(int(L), int(z) // 3, 1317) > 0.12 else dk
    if t == "rustica":
        if int(z) in (10, 11, 46, 47) or abs((z - 12) - (L - 3) * 3.3) < 1.6 and 12 <= z < 46:
            return ("marrom", 1)  # travessas em Z
        if int(L) % 3 == 0:
            return ("marrom", 1)
        return (pr, pl) if rnd(int(L), int(z), 1318) > 0.1 else dk
    # almofadada (4 almofadas); gasta: arranhões e pintura saindo
    if t == "almofada_gasta" and rnd(int(L), int(z), 1319) < 0.07:
        return ("creme", 1)
    if (5 <= L < 11 and int(z) in (8, 26, 30, 50)) or (int(L) in (5, 10) and 8 <= z < 50) or \
            (int(L) == 8 and (8 <= z < 26 or 30 <= z < 50)):
        return dk
    return (pr, pl) if rnd(int(L), int(z), 1320) > 0.05 else dk


def casa_janela_int(cfg, L, z, luz, seed=0):
    """Janela de guilhotina vista de dentro: moldura do estilo, travessa, luz de fora."""
    if not (2 <= L < 14 and 22 <= z < 57):
        return None
    if z < 24:
        return cfg["moldura"] if z >= 23 else (cfg["moldura"][0], max(0, cfg["moldura"][1] - 1))  # peitoril
    if L < 3 or L >= 13 or z >= 54 or 38.5 <= z < 40:
        return cfg["moldura"]
    return win_light(L, z, 3, 13, 24, 54, luz, seed)


def tabuas_janela(L, z, seed=1321):
    """Janela tapada por dentro: tábuas pregadas, fresta de luz entre elas."""
    if not (1 <= L < 15 and 20 <= z < 59):
        return None
    k = int((z - 20) // 6)
    v = (z - 20 + (L - 8) * 0.1 * (1 if k % 2 else -1)) % 6
    if v < 0.9:
        return ("ambar", 0) if rnd(int(L), k, seed) < 0.5 else ("escuro", 0)  # fresta
    if int(L) in (2, 13) and 2.5 <= v < 3.5:
        return ("conc", 3)  # prego
    return [("marrom", 2), ("marrom", 3), ("creme", 1), ("marrom", 2), ("terra", 2)][(k + seed) % 5] \
        if rnd(int(L), int(z), seed + 1) > 0.07 else ("marrom", 1)


def casa_int_boxes(estilo, acab, tipo, o):
    """Parede cheia de dentro (fundo do cômodo), bloco na borda de trás da célula."""
    cfg = CASA_INT[estilo]
    H = ANDAR
    T = WALL_T
    base = casa_finish(estilo, acab)
    if tipo == "porta_aberta":
        frame = cfg["batente"]

        def m(k, L, A, z):
            if k == "end" and L <= 3.5 and z < DOOR_H:
                return frame
            if k == "side" and z < DOOR_H + 2 and (2 <= L < 14):
                return frame
            return base(k, L, A, z)
        pr, pl = cfg["porta"]

        def folha(k, L, A, z):
            if k == "top":
                return (pr, min(pl + 1, 4))
            if k == "end" and WALL_T + 8 <= A < WALL_T + 9 and 26 <= z < 29:
                return ("ambar", 2)
            if k == "end" and cfg["porta_tipo"] in ("almofada", "almofada_gasta") and \
                    (int(A) in (WALL_T + 2, WALL_T + 8) or int(z) in (8, 30, 50)):
                return (pr, max(0, pl - 1))
            return (pr, pl)
        soleira = S(cfg["batente"], (cfg["batente"][0], max(0, cfg["batente"][1] - 1)))
        return [Box(0, 0, 0, 3, T, H, m), Box(13, 0, 0, 16, T, H, m), Box(3, 0, DOOR_H, 13, T, H, m),
                Box(3, 0, 0, 13, T, 0.6, soleira), Box(3, T, 0, 4.5, T + 10, DOOR_H - 1, folha)]

    def m(k, L, A, z):
        if k == "side":
            c = None
            if tipo == "porta":
                c = casa_porta_int(cfg, L, z)
            elif tipo.startswith("janela_"):
                c = casa_janela_int(cfg, L, z, tipo[7:], seed=len(estilo))
            elif tipo == "tabuas":
                c = tabuas_janela(L, z)
                if c is None:
                    c = casa_janela_int(cfg, L, z, "dia")
            if c:
                return c
        return base(k, L, A, z)
    b = [Box(0, 0, 0, CELL, T, H, m)]
    if tipo == "tabuas":
        b.append(Box(1, T, 19, 15, T + 1, 59, lambda k, L, A, z: tabuas_janela(L, z) or ("marrom", 2)))
    return b


def casa_corte_boxes(estilo, corte, porta=False, canto=False):
    """Parede cortada da casa (frente do mapa e divisórias); tampa escura = corte."""
    h = CORTE_H[corte]
    base = casa_finish(estilo)
    cfg = CASA_INT[estilo]
    T = WALL_T

    def m(k, L, A, z):
        if k == "top":
            if A < 0.8 or A >= T - 0.8 or (canto and (L < 0.8 or L >= T - 0.8)):
                return cfg["sanca"]
            return ("escuro", 1)
        return base(k, L + (6 if canto else 0), A, z)
    if canto:
        return [Box(0, 0, 0, T, T, h, m)]
    if porta:
        soleira = S(cfg["batente"], (cfg["batente"][0], max(0, cfg["batente"][1] - 1)))
        return [Box(0, 0, 0, 3, T, h, m), Box(13, 0, 0, 16, T, h, m), Box(3, 0, 0, 13, T, 0.6, soleira)]
    return [Box(0, 0, 0, CELL, T, h, m)]


# --- igreja por dentro ---

def igreja_finish():
    pedra = clad_pedra(1330, 7)
    H = IGREJA_INT_H

    def m(k, L, A, z):
        if k == "top":
            return ("conc", 3)
        i, zi = int(L), int(z)
        if z >= H - 6:
            return ("conc", 4) if z >= H - 3 or i % 4 else ("conc", 2)  # cornija
        if z < 12:
            return pedra(L, z) if z < 11 else ("conc", 4)  # barrado de pedra
        n = vnoise(L / 8, z / 8, 1331)
        if abs(n - 0.5) < 0.012 and z > 30:
            return ("conc", 1)  # trinca no reboco
        if z < 30 and rnd(i, zi, 1332) < (30 - z) / 90:
            return ("creme", 1)  # umidade
        if n < 0.18:
            return ("creme", 2)
        return ("creme", 3) if rnd(i, zi, 1333) > 0.05 else ("creme", 2)
    return m


def igreja_int_feature(tipo, L, z):
    if tipo in ("janela_noite", "janela_dia", "janela_quebrada", "tabuas"):
        if ogiva(L, z, 8, 5, 86) and z >= 40:
            if not ogiva(L, z, 8, 4, 86) or z < 44:
                return ("conc", 4)
            if tipo == "tabuas" and z < 96:
                k2 = int((z - 44) // 6)
                if (z - 44) % 6 < 0.8:
                    return ("ambar", 0)
                return ("marrom", 2 + (k2 % 2))
            if tipo == "janela_quebrada":
                d = math.hypot((L - 8) * 1.6, z - 66) + (rnd(int(L), int(z), 1334) - 0.5) * 6
                if d < 12:
                    return ("escuro", 0) if d < 10 else ("vidro", 2)
            c = vitral(L, z, 4, 12, 44, 100, 1335)
            if tipo == "janela_noite":
                return c if c[0] == "escuro" else (c[0], max(0, c[1] - 1))
            return c
        if 3 <= L < 13 and 38 <= z < 40:
            return ("conc", 4)
    if tipo in ("porta", "porta_aberta") and ogiva(L, z, 8, 5.5, 50):
        if not ogiva(L, z, 8, 4.5, 50):
            return ("conc", 4)
        if tipo == "porta_aberta":
            return ("escuro", 0) if rnd(int(L), int(z), 1336) > 0.05 else ("asf", 0)
        if int(z) in (14, 36) or abs(L - 8) < 0.4:
            return ("asf", 1)
        return ("marrom", 1) if int(L) % 3 else ("marrom", 0)
    if tipo == "via_sacra" and 4 <= L < 12 and 50 <= z < 64:
        if L < 4.8 or L >= 11.2 or z < 50.8 or z >= 63.2:
            return ("marrom", 1)
        if 7.5 <= L < 8.5 and 52 <= z < 61 or 6 <= L < 10 and 57 <= z < 58:
            return ("marrom", 3)  # cruzinha
        return ("creme", 2) if z > 58 else ("creme", 1)
    return None


IGREJA_INT_TIPOS = ("lisa", "porta", "porta_aberta", "janela_noite", "janela_dia", "janela_quebrada", "tabuas",
                    "coluna", "via_sacra")


def igreja_int_boxes(tipo, o):
    H = IGREJA_INT_H
    T = WALL_T
    base = igreja_finish()

    def m(k, L, A, z):
        if k == "side":
            c = igreja_int_feature(tipo, L, z)
            if c:
                return c
        return base(k, L, A, z)
    b = [Box(0, 0, 0, CELL, T, H, m)]
    if tipo == "coluna":  # pilastra com base e capitel
        pedra = clad_pedra(1337, 7)
        pm = lambda k, L, A, z: ("conc", 4) if k == "top" else (pedra(L, z) if z < 12 else
                                                                 (("conc", 3) if int(z) % 12 else ("conc", 2)))
        b += [Box(3, T, 0, 13, T + 5, 12, pm), Box(4, T, 12, 12, T + 4, H - 14, pm),
              Box(3, T, H - 14, 13, T + 5, H - 8, S(("conc", 4), ("conc", 3)))]
    if tipo == "porta_aberta":  # folha aberta para dentro
        b.append(Box(2.5, T, 0, 4, T + 10, 56, lambda k, L, A, z: ("marrom", 1) if int(z) in (14, 36) else ("marrom", 2)))
    if tipo in ("porta", "porta_aberta"):
        b.append(Box(2, T, 0, 14, T + 4, 2, ("conc", 3)))  # soleira de pedra
    return b


def igreja_corte_boxes(corte, porta=False, canto=False):
    h = CORTE_H[corte]
    base = igreja_finish()
    T = WALL_T

    def m(k, L, A, z):
        if k == "top":
            if A < 0.8 or A >= T - 0.8 or (canto and (L < 0.8 or L >= T - 0.8)):
                return ("conc", 3)
            return ("escuro", 1)
        return base(k, L + (6 if canto else 0), A, z)
    if canto:
        return [Box(0, 0, 0, T, T, h, m)]
    if porta:
        return [Box(0, 0, 0, 3, T, h, m), Box(13, 0, 0, 16, T, h, m), Box(3, 0, 0, 13, T, 0.6, S(("conc", 3), ("conc", 2)))]
    return [Box(0, 0, 0, CELL, T, h, m)]


# --- pisos ---

def floor_assoalho(seed, cor=("marrom", 2), cor2=("marrom", 3), junta=("marrom", 0), gasto=0.0, larg=4):
    """Assoalho de tábuas ao longo de L, emendas desencontradas (sem emenda entre células)."""
    def m(k, L, A, z):
        i, j = int(L), int(A)
        r = j // larg
        if j % larg == 0:
            return junta
        off = (r * 7 + 3) % 16
        if i == off or (i == 0 and off > 2):
            return junta
        seg = 0 if i < off else 1
        c = cor if rnd(r, seg, seed) < 0.55 else cor2
        if gasto and vnoise(L / 5, A / 5, seed + 1, period=None) < gasto:
            c = (c[0], max(0, c[1] - 1))
        if rnd(i, j, seed + 2) < 0.07:
            c = (c[0], max(0, c[1] - 1))  # veio
        return c
    return m


def floor_xadrez_casa(seed, a, b, q=8, gasto=0.12):
    def m(k, L, A, z):
        i, j = int(L), int(A)
        c = a if (i // q + j // q) % 2 == 0 else b
        if vnoise(L / 5, A / 5, seed) < gasto:
            return (c[0], max(0, c[1] - 1))
        return c if rnd(i, j, seed + 1) > 0.05 else (c[0], max(0, c[1] - 1))
    return m


def floor_terracota(seed):
    def m(k, L, A, z):
        i, j = int(L), int(A)
        if i % 8 == 0 or j % 8 == 0:
            return ("creme", 0)
        r = rnd(i // 8, j // 8, seed)
        c = ("laranja", 0) if r < 0.5 else (("terra", 2) if r < 0.8 else ("terra", 3))
        return c if rnd(i, j, seed + 1) > 0.08 else ("terra", 1)
    return m


def floor_hidraulico(seed):
    """Ladrilho hidráulico 8 x 8: losango azul, cantos creme, borda cinza."""
    def m(k, L, A, z):
        u, v = L % 8, A % 8
        if int(u) == 0 or int(v) == 0:
            return ("conc", 1)
        d = abs(u - 4) + abs(v - 4)
        if d < 1.2:
            return ("ambar", 1)
        if d < 2.6:
            return ("azul", 1)
        if d < 3.2:
            return ("creme", 3)
        if min(u, v, 8 - u, 8 - v) < 1.6:
            return ("conc", 2)
        return ("creme", 2) if rnd(int(L), int(A), seed) > 0.08 else ("creme", 1)
    return m


def floor_porcelanato(seed):
    def m(k, L, A, z):
        i, j = int(L), int(A)
        if i % 16 == 0 or j % 16 == 0:
            return ("conc", 2)
        if (L + A * 0.5) % 11 < 0.8:
            return ("branco", 2)  # reflexo
        return ("conc", 3) if vnoise(L / 6, A / 6, seed) > 0.2 else ("conc", 2)
    return m


def floor_igreja(seed, barro=0.0):
    """Lajotas de pedra 8 x 8 em xadrez creme e cinza (nave)."""
    def m(k, L, A, z):
        i, j = int(L), int(A)
        if i % 8 == 0 or j % 8 == 0:
            return ("conc", 1)
        if barro and vnoise(L / 4, A / 4, seed) < barro:
            return ("terra", 2) if rnd(i, j, seed) < 0.6 else ("creme", 1)
        c = ("creme", 2) if (i // 8 + j // 8) % 2 == 0 else ("conc", 2)
        if rnd(i, j, seed + 1) < 0.07:
            c = (c[0], c[1] - 1)
        return c
    return m


_PISO_NAVE = floor_igreja(1340)


def floor_tapete_igreja(k, L, A, z):
    """Passadeira azul com borda âmbar ao longo de L (corredor da nave)."""
    i, j = int(L), int(A)
    if A < 1.5 or A >= 14.5:
        return _PISO_NAVE(k, L, A, z)
    if A < 3 or A >= 13:
        return ("ambar", 0) if (i + j) % 4 else ("ambar", 1)
    if (i % 8 == 4 and abs(A - 8) < 2.5 and abs(A - 8) < 3 - abs(L % 8 - 4)) or abs(A - 8) < 0.5 and i % 8 == 4:
        return ("ambar", 0)  # losango bordado
    return ("azul", 1) if rnd(i, j, 1341) > 0.1 else ("azul", 0)


# --- decalques ---

def decal_casa(seed, lx, ly, kind):
    """tapete_oval, tapete, tapete_estrada, brinquedos, cartas, cobertores, cera."""
    g = {}
    R = 2

    def put(x, y, col):
        if 0 <= x < lx and 0 <= y < ly:
            g[(int(x * R), int(y * R))] = col

    def rect(cx, cy, w, h, ang, colf):
        ca, sa = math.cos(ang), math.sin(ang)
        rr = int(max(w, h) * R) + 2
        for a in range(-rr, rr + 1):
            for b in range(-rr, rr + 1):
                x, y = cx + a / R, cy + b / R
                u = (x - cx) * ca + (y - cy) * sa
                v = -(x - cx) * sa + (y - cy) * ca
                if abs(u) <= w / 2 and abs(v) <= h / 2:
                    c = colf(u, v)
                    if c:
                        put(x, y, c)

    if kind == "tapete_oval":  # trançado em anéis
        cs = [("terra", 2), ("creme", 2), ("azul", 1), ("ambar", 0), ("verde", 3), ("creme", 1)]
        for a in range(int(lx * R)):
            for b in range(int(ly * R)):
                x, y = a / R, b / R
                d = math.hypot((x - lx / 2) / (lx / 2 - 1), (y - ly / 2) / (ly / 2 - 1))
                if d < 1:
                    ring = int(d * 7)
                    c = cs[(ring + seed) % len(cs)]
                    if int(x * 2 + y) % 3 == 0:
                        c = (c[0], max(0, c[1] - 1))
                    put(x, y, c)
    elif kind == "tapete":  # retangular com barra
        for a in range(int(lx * R)):
            for b in range(int(ly * R)):
                x, y = a / R, b / R
                e = min(x - 2, y - 2, lx - 2 - x, ly - 2 - y)
                if e < 0:
                    if e > -1 and int(x + y) % 2 == 0:
                        put(x, y, ("creme", 2))  # franja
                    continue
                if e < 2:
                    put(x, y, ("ambar", 0))
                elif e < 3:
                    put(x, y, ("creme", 2))
                else:
                    u, v = (x - lx / 2), (y - ly / 2)
                    if abs(abs(u) * 0.7 + abs(v) - 6) < 1:
                        put(x, y, ("ambar", 1))
                    else:
                        put(x, y, ("verde", 2) if seed % 2 else ("azul", 0))
    elif kind == "tapete_estrada":  # tapete de brincar: ruas, casinhas
        for a in range(int(lx * R)):
            for b in range(int(ly * R)):
                x, y = a / R, b / R
                if x < 1 or y < 1 or x >= lx - 1 or y >= ly - 1:
                    put(x, y, ("azul", 1))
                    continue
                rua = abs(y - ly * 0.45) < 2.5 or abs(x - lx * 0.3) < 2.5 or abs(x - lx * 0.75) < 2.5
                if rua:
                    tr = (abs(y - ly * 0.45) < 0.3 and int(x) % 3 == 0) or \
                         ((abs(x - lx * 0.3) < 0.3 or abs(x - lx * 0.75) < 0.3) and int(y) % 3 == 0)
                    put(x, y, ("branco", 2) if tr else ("asf", 3))
                elif (int(x) // 5 + int(y) // 4) % 5 == 0 and int(x) % 5 < 3 and int(y) % 4 < 3:
                    put(x, y, ("ambar", 1) if int(x) % 2 else ("azul", 2))  # casinhas
                else:
                    put(x, y, ("verde", 4) if rnd(int(x), int(y), seed) > 0.1 else ("verde", 3))
    elif kind == "brinquedos":
        cs = [("azul", 2), ("ambar", 2), ("verde", 4), ("laranja", 1), ("branco", 2)]
        for t in range(14):
            cx, cy = 2 + rnd(seed, t, 1) * (lx - 4), 2 + rnd(seed, t, 2) * (ly - 4)
            c = cs[t % len(cs)]
            ang = rnd(seed, t, 3) * 3.14
            if t % 4 == 0:  # carrinho
                rect(cx, cy, 4, 2, ang, lambda u, v, c=c: ("escuro", 1) if abs(u) > 1.2 and abs(v) > 0.6 else c)
            elif t % 4 == 1:  # bloco
                rect(cx, cy, 1.6, 1.6, ang, lambda u, v, c=c: c)
            elif t % 4 == 2:  # lápis de cor
                rect(cx, cy, 3.5, 0.7, ang, lambda u, v, c=c: ("creme", 3) if u > 1.3 else c)
            else:  # desenho
                rect(cx, cy, 5, 4, ang, lambda u, v, c=c, t=t: c if abs(v + math.sin(u * 2 + t) * 1.2) < 0.4 else ("branco", 2))
    elif kind == "cartas":
        for t in range(7):
            cx, cy = 2.5 + rnd(seed, t, 1) * (lx - 5), 2.5 + rnd(seed, t, 2) * (ly - 5)
            ang = rnd(seed, t, 3) * 3.14
            env = t % 2 == 0

            def fol(u, v, env=env, t=t):
                if env:
                    if u > 1.3 and v < -0.6:
                        return ("azul", 1)  # selo
                    if abs(abs(u) * 0.6 - v - 0.4) < 0.35:
                        return ("creme", 1)  # aba
                    return ("creme", 3)
                if abs(v) < 1.5 and int((v + 3) * 2) % 2 == 0 and abs(u) < 2.0 and rnd(int(u * 4), t, 1342) < 0.7:
                    return ("azul", 0)  # letra à caneta
                return ("branco", 2)
            rect(cx, cy, 5.5 if env else 4.5, 3.6 if env else 5.5, ang, fol)
    elif kind == "cobertores":
        cs = [(("azul", 1), ("creme", 2)), (("verde", 3), ("ambar", 0)), (("marrom", 2), ("creme", 1)),
              (("ambar", 0), ("marrom", 1))]
        for t in range(4):
            cx, cy = lx * (0.25 + 0.5 * (t % 2)) + (rnd(seed, t, 1) - 0.5) * 4, ly * (0.3 + 0.4 * (t // 2)) + (rnd(seed, t, 2) - 0.5) * 3
            a, b2 = cs[(t + seed) % 4]
            ang = rnd(seed, t, 3) * 1.2 - 0.6

            def cob(u, v, a=a, b2=b2, t=t):
                if (int(u + 10) // 2 + int(v + 10) // 2) % 2 == 0 and (int(u + 10) % 2 == 0 or int(v + 10) % 2 == 0):
                    return b2  # xadrez
                d = math.sin(u * 0.8 + v * 0.6 + t)
                return (a[0], max(0, a[1] - 1)) if d > 0.7 else a
            rect(cx, cy, lx * 0.42, ly * 0.32, ang, cob)
            if t % 2 == 0:  # travesseiro
                rect(cx - lx * 0.17, cy - 1, 3.5, 2.5, ang, lambda u, v: ("branco", 2) if u + v < 1 else ("branco", 1))
    elif kind == "cera":  # pingos de cera, fósforos queimados
        for t in range(18):
            cx, cy = 2 + rnd(seed, t, 1) * (lx - 4), 2 + rnd(seed, t, 2) * (ly - 4)
            r0 = 0.6 + rnd(seed, t, 3) * 1.4
            for a in range(-6, 7):
                for b in range(-6, 7):
                    x, y = cx + a / R, cy + b / R
                    if math.hypot(x - cx, y - cy) < r0:
                        put(x, y, ("creme", 3) if (a + b) % 3 else ("branco", 2))
        for t in range(8):
            cx, cy = 2 + rnd(seed, t, 4) * (lx - 4), 2 + rnd(seed, t, 5) * (ly - 4)
            ang = rnd(seed, t, 6) * 3.14
            rect(cx, cy, 2.5, 0.5, ang, lambda u, v: ("escuro", 1) if u > 0.8 else ("creme", 1))

    def m(k, L, A, z):
        return g.get((int(L * R), int(A * R)))
    return m


# --- escada dos sobrados ---

ESC_N = 12  # degraus
ESC_P = 8  # piso (px ao longo de L)
ESC_A = 21  # largura útil (A de WALL_T + 0.5 a 21)


def escada_casa_boxes(cor=("marrom", 2), lado=("creme", 2)):
    """Escada interna (6 x 2) encostada na parede de trás: sobe um andar para -L (o topo fica na ponta -L,
    o pé na ponta +L, de frente para a câmera); corrimão do lado +A, lateral fechada com almofadas."""
    T = WALL_T
    rise = ANDAR / ESC_N
    r, l = cor
    l1 = ESC_N * ESC_P

    def degrau(k, L, A, z):
        if k == "top":
            if L % ESC_P < 1:
                return ("creme", 3)  # bocel claro (lê cada degrau)
            return (r, min(l + 1, 3)) if rnd(int(L), int(A), 1350) > 0.1 else (r, l)
        if k == "side":
            if int(z) % 19 == 0 or int(L) % 24 == 0:
                return (lado[0], max(0, lado[1] - 1))  # almofadas da lateral
            return lado
        return (r, max(0, l - 1)) if z % rise > rise - 1 else (r, l)  # espelho do degrau
    b = []
    for s in range(ESC_N):
        b.append(Box(s * ESC_P, T + 0.5, 0, (s + 1) * ESC_P, ESC_A, (ESC_N - s) * rise, degrau))
    ferro = lambda k, L, A, z: ("marrom", 1) if k != "top" else ("marrom", 3)
    b.append(Box(l1 - 2.5, ESC_A - 0.5, 0, l1, ESC_A + 2, rise + 30, ferro))  # pilar de saída
    zc = lambda L: (ESC_N - L / ESC_P) * rise + 24  # linha do corrimão
    for s in range(ESC_N):
        zt = (ESC_N - s) * rise
        b.append(Box(s * ESC_P + 3, ESC_A, zt, s * ESC_P + 4, ESC_A + 1, zc(s * ESC_P + 3.5), ferro))  # balaústres
    for L in range(0, l1 - 2):
        b.append(Box(L, ESC_A - 0.5, zc(L + 0.5), L + 1, ESC_A + 1.5, zc(L + 0.5) + 2, ferro))  # corrimão
    return b


def escada_descida_render(oo):
    """Vão da escada visto do andar de cima (mesma posição da escada_casa de baixo): chega-se pela ponta
    -L e os degraus descem para +L, recortados no piso; guarda-corpo no lado +A e na ponta +L."""
    T = WALL_T
    rise = ANDAR / ESC_N
    a0, a1, l1 = T + 0.5, ESC_A, ESC_N * ESC_P
    fundo = -44  # o resto do poço fica escuro
    escala = [("marrom", 2), ("marrom", 1), ("marrom", 0), ("asf", 0), ("escuro", 1), ("escuro", 0)]

    def degrau(k, L, A, z):
        n = min(len(escala) - 1, int(-z // 8))
        if k == "top" and L % ESC_P < 1 and n < 3:
            return ("creme", 2) if n == 0 else escala[n - 1]  # bocel
        if k == "end":
            return escala[min(len(escala) - 1, n + 1)]
        return escala[n]

    def poco(k, L, A, z):
        return escala[min(len(escala) - 1, int(-z // 8) + 1)]
    pit = [Box(0, 0, fundo, l1, a0, 0, poco), Box(-4, a0, fundo, 0, a1, 0, poco)]
    for s in range(ESC_N):
        zt = -(s + 1) * rise
        if zt > fundo:
            pit.append(Box(s * ESC_P, a0, fundo, (s + 1) * ESC_P, a1, zt, degrau))
    ferro = lambda k, L, A, z: ("marrom", 1) if k != "top" else ("marrom", 3)
    rail = [Box(0, a1, 0, l1 + 1.5, a1 + 1.5, 1.5, ferro), Box(l1, a0, 0, l1 + 1.5, a1 + 1.5, 1.5, ferro)]
    for l in range(3, l1, 6):
        rail.append(Box(l, a1, 0, l + 1, a1 + 1, 22, ferro))
    for a in range(int(a0) + 2, int(a1), 6):
        rail.append(Box(l1 + 0.5, a, 0, l1 + 1.5, a + 1, 22, ferro))
    rail += [Box(l1, a0, 22, l1 + 1.5, a1 + 1.5, 24, ferro), Box(0, a1 - 0.5, 22, l1 + 1.5, a1 + 1.5, 24, ferro),
             Box(0, a1 - 0.5, 0, 2.5, a1 + 2, 30, ferro)]
    none = lambda k, L, A, z: None
    cw, ch = (6, 2) if oo == "x" else (2, 6)
    allb = pit + rail
    img, anc = render(allb, cw, ch, oo)
    only_rail = [Box(b.l0, b.a0, b.z0, b.l1, b.a1, b.z1, none) for b in pit] + rail
    img_r, anc_r = render(only_rail, cw, ch, oo)
    assert anc == anc_r and img.shape == img_r.shape
    H, W = img.shape[:2]
    ax, ay = anc
    SX, SY = np.meshgrid(np.arange(W) + 0.5 - ax, np.arange(H) + 0.5 - ay)
    X, Y = SY + SX / 2, SY - SX / 2
    L, A = (X, Y) if oo == "x" else (Y, X)
    dentro = (L >= 0) & (L < l1) & (A >= a0) & (A < a1)
    corta = ~dentro & (img_r[:, :, 3] == 0)
    out = img.copy()
    out[corta] = 0
    return out, anc, allb


# --- mobília comum ---

def tecido(cor, seed, costura=()):
    """Estofado liso com costuras em L."""
    def m(k, L, A, z):
        for c in costura:
            if c <= L < c + 0.8:
                return (cor[0], max(0, cor[1] - 1))
        if rnd(int(L), int(A), int(z), seed) < 0.06:
            return (cor[0], max(0, cor[1] - 1))
        return (cor[0], min(cor[1] + 1, 4)) if k == "top" and rnd(int(L), int(A), seed + 1) < 0.08 else cor
    return m


def manta(a, b2):
    """Manta xadrez."""
    def m(k, L, A, z):
        u = int(L) // 2 + (int(A) // 2 if k == "top" else int(z) // 2)
        return b2 if u % 3 == 0 else a
    return m


def sofa_boxes(cor=("verde", 3), seed=1360):
    T = WALL_T
    tec = tecido(cor, seed, (17, 30))
    esc = tecido((cor[0], max(0, cor[1] - 1)), seed + 1)
    pe = ("marrom", 0)
    b = [Box(3, T + 2, 0, 5, T + 4, 3, pe), Box(43, T + 2, 0, 45, T + 4, 3, pe),
         Box(3, 25, 0, 5, 27, 3, pe), Box(43, 25, 0, 45, 27, 3, pe),
         Box(1, T + 1, 3, 47, 28, 8, esc),
         Box(5, T + 7, 8, 43, 28, 13, tec),
         Box(1, T + 1, 8, 47, T + 7, 30, esc),
         Box(5, T + 7, 13, 43, T + 10, 26, tecido(cor, seed + 2, (17, 30))),
         Box(1, T + 1, 8, 5, 28, 20, esc), Box(43, T + 1, 8, 47, 28, 20, esc)]
    return b


def poltrona_casa_boxes(cor=("azul", 1), com_manta=False, seed=1361):
    T = WALL_T
    tec = tecido(cor, seed)
    pe = ("marrom", 0)
    b = [Box(3, T + 1, 0, 4, T + 2, 3, pe), Box(12, T + 1, 0, 13, T + 2, 3, pe),
         Box(3, 14, 0, 4, 15, 3, pe), Box(12, 14, 0, 13, 15, 3, pe),
         Box(2, T + 1, 3, 14, 15, 11, tec), Box(2, T + 1, 11, 14, T + 4, 28, tec),
         Box(1, T + 1, 3, 3, 15, 17, tec), Box(13, T + 1, 3, 15, 15, 17, tec)]
    if com_manta:  # manta xadrez no encosto e no assento; chinelos
        mt = manta(("ambar", 0), ("marrom", 1))
        b += [Box(3, T + 3.5, 18, 13, T + 5, 29, mt), Box(3, T + 4, 11, 13, 15.5, 12.2, mt),
              Box(3, 15, 4, 13, 15.8, 12, mt),
              Box(4, 15.5, 0, 6.5, 19.5 - 3.5, 1.5, ("marrom", 2)), Box(8, 15.5, 0, 10.5, 16, 1.5, ("marrom", 2))]
    return b


def mesa_centro_boxes(seed=1362):
    w = lambda k, L, A, z: wood(k, L, A, z, 2)
    b = [Box(4, 4, 0, 6, 6, 9, w), Box(26, 4, 0, 28, 6, 9, w), Box(4, 10, 0, 6, 12, 9, w), Box(26, 10, 0, 28, 12, 9, w),
         Box(3, 3, 9, 29, 13, 11, lambda k, L, A, z: wood(k, L, A, z, 2))]
    b += [Box(6, 5, 11, 13, 10, 11.6, ("azul", 1)), Box(7, 6, 11.6, 14, 11, 12.1, ("branco", 2)),
          Box(17, 5, 11, 21, 9, 11.4, ("creme", 2))]
    b += cyl(24, 8, 1.5, 11, 14, cyl_mat("branco", 1, 24, 1.5, top=("terra", 1)))  # caneca
    return b


def estante_livros_boxes(seed=1363, vazia=0.0):
    """Estante de livros (2 x 1), prateleiras na face +A."""
    T = WALL_T
    cores = [("azul", 1), ("verde", 3), ("marrom", 3), ("ambar", 0), ("creme", 2), ("azul", 0), ("terra", 2),
             ("verde", 2), ("creme", 3), ("laranja", 0)]
    pr = (0, 15, 29, 43, 57)

    def m(k, L, A, z):
        if k == "top":
            return ("marrom", 3)
        if k == "end":
            return ("marrom", 2)
        if L < 2 or L >= 30:
            return ("marrom", 2)
        for p0 in pr:
            if p0 <= z < p0 + 2:
                return ("marrom", 3) if z >= p0 + 1 else ("marrom", 1)
        p = max(p0 for p0 in pr if p0 <= z)
        u = int(L) + p
        livro = int(u // 2)
        if rnd(livro, p, seed) < vazia:
            return ("marrom", 0)
        h = 8 + rnd(livro, p, seed + 1) * 5
        if z - p - 2 > h:
            return ("marrom", 0)
        c = cores[int(rnd(livro, p, seed + 2) * len(cores))]
        if int(L) % 2 == 1 and rnd(livro, p, seed + 3) < 0.5:
            c = (c[0], max(0, c[1] - 1))
        if abs(z - p - 2 - h * 0.7) < 0.5:
            return ("ambar", 1)  # título na lombada
        return c
    return [Box(1, T + 0.5, 0, 31, T + 9, 59, m)]


def rack_tv_boxes(plana=False):
    T = WALL_T
    if plana:
        rk = lambda k, L, A, z: ("asf", 3) if k == "top" else (("asf", 1) if int(L) in (10, 21) else ("asf", 2))
        b = [Box(1, T + 1, 2, 31, T + 10, 12, rk), Box(3, T + 2, 0, 5, T + 4, 2, ("escuro", 1)),
             Box(27, T + 2, 0, 29, T + 4, 2, ("escuro", 1)), Box(13, T + 3, 12, 19, T + 6, 13, ("asf", 1)),
             Box(15.5, T + 3.5, 13, 16.5, T + 4.5, 17, ("asf", 1))]

        def tela(k, L, A, z):
            if k == "side":
                if L < 3.6 or L >= 28.4 or z < 17.6 or z >= 34.4:
                    return ("escuro", 1)
                if (L - 4 + (34 - z)) % 13 < 1.2:
                    return ("vidro", 1)  # reflexo
                return ("vidro", 0)
            return ("escuro", 1)
        b.append(Box(3, T + 4, 17, 29, T + 5.5, 35, tela))
        return b
    w = lambda k, L, A, z: ("marrom", 3) if k == "top" else (("marrom", 1) if int(L) in (10, 21) or int(z) == 6 else ("marrom", 2))
    b = [Box(1, T + 1, 0, 31, T + 11, 14, w)]
    zc = 14

    def gab(k, L, A, z):
        if k == "side":
            if 10 <= L < 20 and zc + 2 <= z < zc + 12:
                d = ((L - 15) / 5) ** 2 + ((z - zc - 7) / 5) ** 2
                if d > 0.95:
                    return ("asf", 1)
                return ("vidro", 0) if d > 0.2 else ("vidro", 1)
            if 21 <= L < 22 and int(z) in (zc + 9, zc + 6):
                return ("conc", 3)
        if k == "top":
            return ("marrom", 3)
        return ("marrom", 2)
    b += [Box(8, T + 3, zc, 23, T + 12, zc + 14, gab), Box(10, T + 1.5, zc + 2, 21, T + 3, zc + 12, ("asf", 2))]
    for t in range(5):
        b.append(Box(14 - t * 0.9, T + 6, zc + 14 + t * 2, 15 - t * 0.9, T + 7, zc + 16 + t * 2, ("conc", 3)))
        b.append(Box(16 + t * 0.9, T + 6, zc + 14 + t * 2, 17 + t * 0.9, T + 7, zc + 16 + t * 2, ("conc", 3)))
    return b


def lareira_boxes(kind="pedra"):
    """Lareira (2 x 1) com chaminé até o teto, consolo de madeira, cinzas e lenha."""
    T = WALL_T
    face = clad_pedra(1364, 6) if kind == "pedra" else clad_tijolo(1365)

    def m(k, L, A, z):
        if k == "top":
            return ("conc", 2)
        if k == "side" and 8 <= L < 24 and 3 <= z < 22:
            if L < 9 or L >= 23 or z >= 21:
                return ("asf", 1)
            if z < 5:
                return ("conc", 1) if rnd(int(L), int(z), 1366) > 0.3 else ("asf", 3)  # cinzas
            if z < 9 and 10 <= L < 22 and abs((z - 5) - abs(L - 16) * 0.3) < 2:
                return ("marrom", 1) if int(L) % 4 else ("terra", 1)  # lenha
            return ("escuro", 0) if z > 12 else ("asf", 0)
        return face(L, z)
    b = [Box(2, 0, 0, 30, T + 7, ANDAR, m), Box(0, T + 7, 0, 32, T + 13, 3, S(("conc", 2), ("conc", 1))),
         Box(1, T + 6, 26, 31, T + 9, 28.5, lambda k, L, A, z: wood(k, L, A, z, 2))]
    b += [Box(4, T + 6.5, 28.5, 9, T + 7.5, 35, lambda k, L, A, z: ("ambar", 0) if (L < 4.8 or L >= 8.2 or z >= 34.2) else ("creme", 2)),
          Box(22, T + 6.5, 28.5, 28, T + 7.5, 33, lambda k, L, A, z: ("marrom", 1) if (L < 22.8 or L >= 27.2 or z >= 32.2) else ("azul", 2))]
    b += cyl(15, T + 7.5, 1, 28.5, 33, cyl_mat("creme", 3, 15, 1))  # vela apagada
    return b


def abajur_pe_boxes():
    b = cyl(8, 8, 3, 0, 1.5, cyl_mat("asf", 2, 8, 3))
    b.append(Box(7.5, 7.5, 1.5, 8.5, 8.5, 42, ("ambar", 0)))
    for t in range(8):
        r = 5.5 - t * 0.4
        b += cyl(8, 8, r, 40 + t, 41 + t, cyl_mat("creme", 2, 8, r, top=("creme", 3)))
    return b


def quadros_familia_boxes():
    """Três porta-retratos na parede (elevação 32)."""
    def m(k, L, A, z):
        if k != "side":
            return ("marrom", 1)
        for l0, l1, z0, z1, mold in ((1, 6, 38, 46, ("marrom", 1)), (7, 14, 34, 44, ("ambar", 0)), (3, 8, 48, 55, ("asf", 2))):
            if l0 <= L < l1 and z0 <= z < z1:
                if L < l0 + 0.8 or L >= l1 - 0.8 or z < z0 + 0.8 or z >= z1 - 0.8:
                    return mold
                cx = (l0 + l1) / 2
                if (L - cx) ** 2 + (z - (z0 + z1) / 2 - 1) ** 2 < 2.2:
                    return ("creme", 2)  # rosto
                if z < (z0 + z1) / 2 - 1:
                    return ("azul", 1) if l0 != 7 else ("verde", 3)
                return ("creme", 3)
        return None
    return [Box(1, WALL_T, 34, 14, WALL_T + 0.8, 55, m)]


def cortina_casa_boxes(cor=("creme", 2)):
    """Cortinas abertas na janela da casa (z 20..58), varão. Elevação 20."""
    def pano(k, L, A, z):
        if k == "top":
            return cor
        f = int(L * 1.5) % 3
        return (cor[0], max(0, cor[1] - 1)) if f == 0 else cor
    return [Box(0.5, WALL_T, 20, 3.5, WALL_T + 2.5, 58, pano), Box(12.5, WALL_T, 20, 15.5, WALL_T + 2.5, 58, pano),
            Box(0, WALL_T + 0.5, 58, 16, WALL_T + 1.5, 59.5, ("marrom", 1))]


# --- cozinha ---

def armario_cozinha_boxes(porta=("marrom", 2), tampo=("creme", 2), pia=False, seed=1370):
    T = WALL_T
    Z = Z_ARMARIO
    pr, pl = porta

    def corpo(k, L, A, z):
        if k == "top":
            return porta
        if z < 3:
            return ("escuro", 1)
        if k == "side":
            if 7.5 <= L < 8.5 or int(z) == 3 or z >= Z - 3:
                return (pr, max(0, pl - 1))
            if int(L) in (6, 9) and 15 <= z < 18:
                return ("conc", 4)  # puxadores
        return porta

    def tp(k, L, A, z):
        if k == "top":
            if pia and 3 <= L < 13 and T + 3 <= A < 13:
                if L < 3.8 or L >= 12.2 or A < T + 3.8 or A >= 12.2:
                    return ("conc", 3)
                if (L - 8) ** 2 + (A - 9) ** 2 < 1:
                    return ("escuro", 1)  # ralo
                return ("conc", 2) if A > 8 else ("conc", 1)
            r = rnd(int(L), int(A), seed)
            return (tampo[0], max(0, tampo[1] - 1)) if r < 0.15 else tampo
        return (tampo[0], max(0, tampo[1] - 1))
    b = [Box(0, T + 0.5, 0, 16, 14, Z - 1.5, corpo), Box(0, T + 0.5, Z - 1.5, 16, 15, Z, tp)]
    if pia:
        b += [Box(7, T + 0.8, Z, 9, T + 2.5, Z + 6, ("conc", 4)), Box(7.5, T + 2.5, Z + 4.5, 8.5, T + 6, Z + 6, ("conc", 4))]
    return b


def fogao_casa_boxes(panela=False):
    T = WALL_T
    Z = Z_ARMARIO

    def corpo(k, L, A, z):
        if k == "top":
            for cl, ca in ((5, 7.5), (11, 7.5), (5, 12), (11, 12)):
                d = math.hypot(L - cl, A - ca)
                if d < 2.4:
                    return ("escuro", 1) if d > 1.2 or d < 0.6 else ("asf", 2)
            return ("branco", 2)
        if k == "side":
            if 3 <= L < 13 and 5 <= z < 17:
                if L < 3.8 or L >= 12.2 or z < 5.8 or z >= 16.2:
                    return ("conc", 2)
                return ("vidro", 0) if (L + z) % 9 > 1 else ("vidro", 1)
            if 3 <= L < 13 and 18 <= z < 19:
                return ("conc", 4)
            if z >= Z - 3:
                return ("asf", 2) if int(L) % 3 == 1 else ("branco", 1)  # botões
        if z < 2:
            return ("asf", 2)
        return ("branco", 1)
    b = [Box(1, T + 1, 0, 15, 15, Z, corpo), Box(1, T + 0.5, Z, 15, T + 2.5, Z + 7, ("branco", 1))]
    if panela:  # panelão de água fervida
        b += cyl(8, 10, 4, Z, Z + 9, cyl_mat("conc", 3, 8, 4, top=lambda L, A: ("vidro", 2) if math.hypot(L - 8, A - 10) < 3.2 else ("conc", 3)))
        b += [Box(3, 9.5, Z + 7, 4.5, 10.5, Z + 8, ("asf", 1)), Box(11.5, 9.5, Z + 7, 13, 10.5, Z + 8, ("asf", 1))]
    return b


def geladeira_casa_boxes(desenhos=False):
    T = WALL_T
    cs = [("azul", 2), ("ambar", 2), ("verde", 4), ("laranja", 1)]

    def m(k, L, A, z):
        if k == "top":
            return ("creme", 3)
        if k == "side":
            if 35 <= z < 36:
                return ("conc", 2)
            if 12 <= L < 13 and (20 <= z < 32 or 39 <= z < 46):
                return ("conc", 4)
            if desenhos:
                for t, (l0, z0, w, h) in enumerate(((2.5, 22, 5, 6), (6, 12, 6, 7), (3, 4, 5, 6), (8.5, 24, 4, 5), (3, 39, 6, 6))):
                    if l0 <= L < l0 + w and z0 <= z < z0 + h:
                        c = cs[t % 4]
                        if z >= z0 + h - 1 and l0 + 1 <= L < l0 + 2:
                            return c  # ímã
                        if abs((z - z0) - (h / 2) - math.sin((L - l0) * 1.7 + t) * 1.6) < 0.5:
                            return cs[(t + 1) % 4]  # rabisco de giz de cera
                        if t == 1 and (L - l0 - 3) ** 2 + (z - z0 - 4.5) ** 2 < 2:
                            return ("ambar", 2)  # sol
                        return ("branco", 2)
            if z < 2:
                return ("asf", 2)
        return ("creme", 3) if rnd(int(L), int(z), 1371) > 0.04 else ("creme", 2)
    return [Box(1.5, T + 1, 0, 14.5, 15, 50, m)]


def armario_parede_boxes(porta=("marrom", 2)):
    """Armário aéreo da cozinha (elevação 40)."""
    pr, pl = porta

    def m(k, L, A, z):
        if k == "side" and (7.5 <= L < 8.5 or int(z) in (40, 59)):
            return (pr, max(0, pl - 1))
        if k == "side" and int(L) in (6, 9) and 42 <= z < 45:
            return ("conc", 4)
        return porta
    return [Box(0, WALL_T, 40, 16, WALL_T + 9, 60, m)]


def cadeira_em(l, a, encosto, w=None):
    """Cadeira de madeira com o encosto no lado indicado ('-A', '+A', '-L', '+L')."""
    w = w or (lambda k, L, A, z: wood(k, L, A, z, 2))
    b = []
    for dl, da in ((0, 0), (7, 0), (0, 7), (7, 7)):
        b.append(Box(l + dl, a + da, 0, l + dl + 1, a + da + 1, 11, w))
    b.append(Box(l, a, 11, l + 8, a + 8, 12.5, w))
    if encosto == "-A":
        b.append(Box(l, a, 12.5, l + 8, a + 1, 25, w))
    elif encosto == "+A":
        b.append(Box(l, a + 7, 12.5, l + 8, a + 8, 25, w))
    elif encosto == "-L":
        b.append(Box(l, a, 12.5, l + 1, a + 8, 25, w))
    else:
        b.append(Box(l + 7, a, 12.5, l + 8, a + 8, 25, w))
    return b


def mesa_jantar_boxes(toalha=None, seed=1372):
    """Mesa de jantar (2 x 2) com 4 cadeiras."""
    w = lambda k, L, A, z: wood(k, L, A, z, 2)
    b = []
    for l, a in ((6, 8), (25, 8), (6, 23), (25, 23)):
        b.append(Box(l, a, 0, l + 1.5, a + 1.5, 20, w))
    tp = (lambda k, L, A, z: toalha if (int(L) + int(A)) % 4 else (toalha[0], max(0, toalha[1] - 1))) if toalha else \
        (lambda k, L, A, z: wood(k, L, A, z, 2))
    b.append(Box(5, 7, 20, 27, 25, 22, tp))
    b += cadeira_em(8, 0, "-A") + cadeira_em(17, 0, "-A") + cadeira_em(8, 24, "+A") + cadeira_em(17, 24, "+A")
    b += cyl(10, 12, 2.5, 22, 22.5, cyl_mat("branco", 2, 10, 2.5))
    b += cyl(22, 19, 2.5, 22, 22.5, cyl_mat("branco", 2, 22, 2.5))
    return b


# --- banheiro e quarto ---

def banheira_boxes():
    T = WALL_T

    def m(k, L, A, z):
        if k == "top":
            if 3 <= L < 29 and T + 3 <= A < 13:
                if (L - 26) ** 2 + (A - 9) ** 2 < 1:
                    return ("conc", 1)  # ralo
                return ("branco", 1) if A > 9 else ("conc", 3)
            return ("branco", 2)
        if z < 2:
            return ("conc", 3)
        return ("branco", 2) if rnd(int(L), int(z), 1373) > 0.05 else ("branco", 1)
    b = [Box(1, T + 0.5, 0, 31, 15, 16, m)]
    b += [Box(26, T + 0.8, 16, 28, T + 2.5, 22, ("conc", 4)), Box(26.5, T + 2.5, 20, 27.5, T + 5, 21, ("conc", 4))]
    return b


def guarda_roupa_boxes(aberto=False):
    T = WALL_T

    def m(k, L, A, z):
        if k == "top":
            return ("marrom", 3)
        if k == "side":
            if z >= 58:
                return ("marrom", 3) if z < 60 else ("marrom", 1)
            if aberto and 2 <= L < 30 and 3 <= z < 57:
                if z > 50 and z < 51:
                    return ("conc", 3)  # cabideiro
                if z < 50 and z > 24:
                    u = int(L // 3)
                    return [("azul", 1), ("creme", 2), ("verde", 3), ("marrom", 2), ("azul", 0), ("branco", 1)][u % 6] \
                        if rnd(u, 1374) > 0.25 else ("marrom", 0)
                return ("marrom", 0)
            if 15.5 <= L < 16.5 or z < 3:
                return ("marrom", 1)
            if int(L) in (14, 18) and 28 <= z < 34:
                return ("ambar", 1)
        return ("marrom", 2) if rnd(int(L), int(z), 1375) > 0.08 else ("marrom", 1)
    b = [Box(1, T + 0.5, 0, 31, 14, 62, m)]
    if aberto:
        f = lambda k, L, A, z: ("marrom", 2) if k != "top" else ("marrom", 3)
        b += [Box(1, 14, 3, 2.5, 27, 57, f), Box(29.5, 14, 3, 31, 27, 57, f)]
    return b


# --- traços das famílias ---

def beliche_meninos_boxes():
    """Beliche dos meninos (3 x 2): pintado de azul, colchas azul e verde, bicho de pelúcia, escada."""
    T = WALL_T
    pint = lambda k, L, A, z: ("azul", 2) if k != "top" else ("azul", 3)
    b = []
    for l in (0, 46):
        for a in (T + 0.5, 28):
            b.append(Box(l, a, 0, l + 2, a + 2, 58, pint))
    for zf, cor in ((8, (("azul", 1), ("branco", 2))), (36, (("verde", 4), ("ambar", 1)))):
        b.append(Box(0, T + 0.5, zf, 48, 30, zf + 3, pint))
        b.append(Box(2, T + 1, zf + 3, 46, 29.5, zf + 7, lencol))
        b.append(Box(16, T + 0.5, zf + 3, 46.5, 30, zf + 8.5, colcha(cor[0], cor[1], 1376 + zf, desfeita=zf == 8)))
        b.append(Box(3, T + 3, zf + 7, 11, 26, zf + 10, lencol))
    b.append(Box(0, 28, 43, 36, 30, 49, pint))  # grade de cima
    for zs in (14, 22, 30):
        b.append(Box(38, 29.5, zs, 46, 30.5, zs + 1.5, pint))
    b += cyl(8, 18, 3, 44, 49, cyl_mat("ambar", 1, 8, 3))  # urso
    b += cyl(8, 18, 2, 49, 53, cyl_mat("ambar", 1, 8, 2))
    return b


def bau_brinquedos_boxes():
    T = WALL_T
    cx = lambda k, L, A, z: ("ambar", 2) if k == "top" else (("azul", 2) if int(z) in (2, 13) else ("ambar", 1))
    b = [Box(1, T + 2, 0, 15, 14, 14, cx), Box(1, T + 0.5, 14, 15, T + 2, 28, cx)]
    b += cyl(5, 9, 2.5, 14, 19, cyl_mat("verde", 4, 5, 2.5))  # bola
    b += [Box(9, 7, 14, 13, 11, 22, S(("conc", 3), ("conc", 2))), Box(10, 8, 22, 12, 10, 25, ("conc", 3)),
          Box(10.4, 10.5, 19, 11.6, 11.2, 20, ("ambar", 2))]  # robô
    b.append(Box(3, 11, 14, 5, 12, 26, ("laranja", 1)))  # espada de brinquedo
    return b


def poster_boxes():
    """Pôster de foguete e estrelas (elevação 30)."""
    def m(k, L, A, z):
        if k != "side":
            return ("branco", 2)
        if L < 2.6 or L >= 13.4 or z < 30.6 or z >= 49.4:
            return ("branco", 2)
        u, v = L - 8, z - 40
        if abs(u) < 1.6 and -5 < v < 4 or abs(u) < 3.2 - (v - 4) * 0.9 and 4 <= v < 7:
            return ("branco", 1) if u > 0 else ("branco", 2)  # foguete
        if -7 < v <= -5 and abs(u) < 1.2:
            return ("ambar", 2)  # fogo
        if abs(u) < 3 and -5 < v < -2:
            return ("azul", 2)  # aletas
        if rnd(int(L), int(z), 1377) < 0.05:
            return ("ambar", 2)
        return ("azul", 0)
    return [Box(2, WALL_T, 30, 14, WALL_T + 0.6, 50, m)]


def escrivaninha_boxes(kind="meninos"):
    T = WALL_T
    w = lambda k, L, A, z: wood(k, L, A, z, 2)

    def gav(k, L, A, z):
        if k == "side" and int(z) in (7, 14) or k == "side" and 23 <= L < 24 and 3 <= z < 20:
            return ("marrom", 1)
        return wood(k, L, A, z, 2)
    b = [Box(1, T + 1, 0, 3, 14, 20, w), Box(20, T + 1, 0, 31, 14, 20, gav), Box(0, T + 0.5, 20, 32, 15, 22, w)]
    if kind == "meninos":
        b += [Box(3, 6, 22, 10, 12, 22.4, ("branco", 2)), Box(11, 8, 22, 17, 13, 22.4, ("ambar", 2))]
        for t, c in enumerate((("azul", 2), ("verde", 4), ("laranja", 1), ("ambar", 2))):
            b.append(Box(5 + t * 2, 13, 22, 6 + t * 2, 14.5, 22.8, c))
        b += cyl(26, 8, 2, 22, 28, cyl_mat("azul", 2, 26, 2, top=("escuro", 1)))  # porta-lápis
    else:  # pilhas de cadernos da professora, caneta e maçã verde
        for t, (l0, n) in enumerate(((2, 8), (8.5, 6), (15, 10), (22, 5))):
            for q in range(n):
                c = [("azul", 1), ("verde", 3), ("ambar", 1), ("creme", 3), ("marrom", 2)][(q + t) % 5]
                d = (rnd(t, q, 1378) - 0.5) * 1.2
                b.append(Box(l0 + d, 6 + d, 22 + q * 1.2, l0 + 5.5 + d, 12.5 + d, 23.2 + q * 1.2, S(c, ("branco", 2))))
        b += cyl(29, 10, 1.6, 22, 25, cyl_mat("verde", 4, 29, 1.6))
        b.append(Box(27, 13, 22, 31, 13.6, 22.6, ("azul", 1)))
    b += cyl(28, 7, 2, 22, 23, cyl_mat("asf", 2, 28, 2))  # luminária
    b.append(Box(27.5, 6.5, 23, 28.5, 7.5, 34, ("asf", 2)))
    b.append(Box(22, 5, 33, 29, 10, 36, S(("ambar", 1), ("ambar", 0))))
    return b


def galoes_fileira_boxes():
    """Galões de água fervida em fileira dupla (3 x 1)."""
    b = []
    for q in range(8):
        cl, ca = 3 + q * 6, 6 + (q % 2) * 5
        cheio = 14 - (q % 4) * 3

        def m(k, L, A, z, cheio=cheio, cl=cl):
            if k == "top":
                return ("vidro", 2)
            if z < cheio:
                return ("vidro", 2) if L < cl - 1 else ("vidro", 1)
            return ("branco", 1) if L < cl else ("conc", 3)
        b += cyl(cl, ca, 2.8, 0, 16, m)
        b += cyl(cl, ca, 1.3, 16, 18, cyl_mat("azul", 2, cl, 1.3))
    return b


def mesinha_remedios_boxes():
    """Mesinha (1 x 1) com frascos de remédio, copo d'água e a agenda aberta."""
    w = lambda k, L, A, z: wood(k, L, A, z, 2)
    Z = Z_MESINHA
    b = [Box(3, 3, 0, 4.5, 4.5, Z, w), Box(11.5, 3, 0, 13, 4.5, Z, w), Box(3, 11.5, 0, 4.5, 13, Z, w),
         Box(11.5, 11.5, 0, 13, 13, Z, w), Box(2, 2, Z, 14, 14, Z + 1.5, w)]
    for t, (l, a) in enumerate(((4.5, 4.5), (7, 4), (5.5, 7))):
        b += cyl(l, a, 1.2, Z + 1.5, Z + 5 - t * 0.5, cyl_mat("ambar", 1, l, 1.2, top=("branco", 2)))
    b += cyl(11, 5, 1.4, Z + 1.5, Z + 6, cyl_mat("vidro", 2, 11, 1.4, top=("vidro", 2)))
    b += [Box(6, 9, Z + 1.5, 13, 13.5, Z + 2.2, lambda k, L, A, z: ("branco", 2) if abs(L - 9.5) > 0.3 else ("creme", 1)),
          Box(6, 9, Z + 2.2, 13, 13.5, Z + 2.4, lambda k, L, A, z: ("azul", 0) if int(A * 2) % 2 and abs(L - 9.5) > 1 else ("branco", 2))]
    return b


def cama_hospitalar_boxes():
    """Cama hospitalar (3 x 2) da avó acamada: cabeceira erguida, grades, manivela."""
    T = WALL_T
    met = lambda k, L, A, z: ("conc", 3) if k != "top" else ("conc", 4)
    b = []
    for l in (1, 45):
        for a in (T + 1.5, 26):
            b += cyl(l + 1, a + 1, 1, 0, 12, cyl_mat("conc", 2, l + 1, 1))
    b.append(Box(0, T + 1, 10, 48, 28, 13, met))
    b.append(Box(0, T + 0.5, 10, 2.5, 28.5, 34, lambda k, L, A, z: ("branco", 2) if int(z) % 6 else ("conc", 2)))  # cabeceira
    b.append(Box(45.5, T + 0.5, 10, 48, 28.5, 26, lambda k, L, A, z: ("branco", 2) if int(z) % 6 else ("conc", 2)))
    for t in range(6):  # colchão erguido na cabeceira
        b.append(Box(2.5 + t * 2.5, T + 2, 13, 5 + t * 2.5, 27, 19 + (6 - t) * 1.8, lencol))
    b.append(Box(17.5, T + 2, 13, 45.5, 27, 19, lencol))
    b.append(Box(16, T + 1.5, 13, 45.5, 27.5, 21, colcha(("creme", 2), ("azul", 1), 1380)))
    b.append(Box(4, T + 4, 26, 12, 25, 30, lencol))  # travesseiro
    for l in range(6, 42, 5):  # grade do lado +A
        b.append(Box(l, 28, 13, l + 1, 29, 26, met))
    b.append(Box(5, 28, 26, 42, 29.5, 27.5, met))
    b.append(Box(46, 18, 4, 48, 19, 9, ("asf", 2)))  # manivela
    return b


def suporte_soro_boxes():
    b = []
    for dl, da in ((-3, 0), (3, 0), (0, 3), (0, -3)):
        b.append(Box(8 + min(0, dl), 8 + min(0, da), 0, 8 + max(1, dl), 8 + max(1, da), 1, ("conc", 3)))
    b.append(Box(7.5, 7.5, 0, 8.5, 8.5, 62, ("conc", 3)))
    b.append(Box(5, 7.5, 61, 11, 8.5, 62, ("conc", 3)))
    b.append(Box(4.5, 7, 48, 7.5, 9, 58, lambda k, L, A, z: ("vidro", 2) if z > 51 else ("vidro", 1)))  # bolsa vazia
    b.append(Box(5.8, 7.8, 30, 6.4, 8.4, 48, ("vidro", 2)))  # equipo
    return b


def cyl_a(cl, a0, a1, zc, r, mat):
    """Cilindro deitado ao longo de A (roda vista de lado), fatias de 1 px em L."""
    out = []
    n = int(math.ceil(r))
    for d in range(-n, n):
        x = d + 0.5
        h = math.sqrt(max(0.0, r * r - x * x))
        if h >= 0.3:
            out.append(Box(cl + d, a0, max(0, zc - h), cl + d + 1, a1, zc + h, mat))
    return out


def cadeira_rodas_boxes():
    """Cadeira de rodas vazia (1 x 1), encosto em -L."""
    met = lambda k, L, A, z: ("conc", 2) if k != "top" else ("conc", 3)
    roda = lambda k, L, A, z: ("asf", 1) if k != "end" else ("asf", 0)
    b = cyl_a(6, 2, 3, 7, 6.5, roda) + cyl_a(6, 13, 14, 7, 6.5, roda)
    b += cyl_a(13, 4, 5, 2, 2, roda) + cyl_a(13, 11, 12, 2, 2, roda)
    b += [Box(3, 3, 11, 13, 13, 13, S(("azul", 0), ("azul", 0))), Box(2, 3, 13, 4, 13, 28, S(("azul", 0), ("azul", 0))),
          Box(2, 2.5, 11, 13, 3.5, 12, met), Box(2, 12.5, 11, 13, 13.5, 12, met),
          Box(4, 2.5, 18, 12, 3.5, 19, met), Box(4, 12.5, 18, 12, 13.5, 19, met),
          Box(12, 4, 3, 15, 12, 4, met), Box(1, 2.5, 26, 2.5, 3.5, 30, met), Box(1, 12.5, 26, 2.5, 13.5, 30, met)]
    b.append(Box(4, 5, 13, 11, 11, 14, manta(("ambar", 0), ("marrom", 1))))
    return b


def barricada_boxes():
    """Barricada contra a porta (2 x 1): guarda-roupa, cômoda, mesa virada, cadeira e tábuas."""
    T = WALL_T
    w2 = lambda k, L, A, z: wood(k, L, A, z, 2)
    w1 = lambda k, L, A, z: ("marrom", 1) if k != "top" else ("marrom", 2)
    b = [Box(1, T + 0.5, 0, 17, T + 10, 50, lambda k, L, A, z: ("marrom", 1) if k == "side" and (int(L) == 9 or z < 3)
                                                               else wood(k, L, A, z, 2)),
         Box(16, T + 1, 0, 31, T + 11, 20, lambda k, L, A, z: ("marrom", 0) if k == "side" and int(z) in (7, 14) else w2(k, L, A, z)),
         Box(17, T + 2, 20, 30, T + 11, 22, w1)]
    for l, a in ((18, T + 3), (28, T + 3), (18, T + 9), (28, T + 9)):
        b.append(Box(l, a, 22, l + 1.5, a + 1.5, 36, w1))  # pernas da mesa virada
    for t in range(4):  # tábuas encostadas
        l0 = 2 + t * 7
        b.append(Box(l0, T + 10 + (t % 2), 0, l0 + 3, T + 11.5 + (t % 2), 40 + t * 3,
                     lambda k, L, A, z, t=t: [("marrom", 2), ("creme", 1), ("marrom", 3), ("terra", 2)][t]))
    return b


def caixas_mudanca_boxes(fila=False):
    """Caixas de mudança fechadas com fita e anotações a caneta."""
    def rot(seed, rotulo=True):
        def m(k, L, A, z):
            if rotulo and k == "side" and 3 <= L < 11 and 4 <= z < 8:
                return ("asf", 2) if rnd(int(L), int(z), seed) < 0.45 else ("creme", 2)  # rabisco
            if k == "side" and abs(L - 8) < 0.7:
                return ("creme", 3)  # fita
            return papelao(seed)(k, L, A, z)
        return m
    if not fila:
        return [Box(1, 2, 0, 15, 14, 12, rot(1381)), Box(2, 3, 12, 14, 13, 22, rot(1382)), Box(3.5, 4, 22, 12, 12, 29, rot(1383, False))]
    b = [Box(1, 2, 0, 15, 14, 12, rot(1384)), Box(16, 2, 0, 31, 14, 14, rot(1385)), Box(17, 3, 14, 29, 13, 22, rot(1386))]
    return b


def berco_boxes():
    """Berço montado (2 x 1), branco, grades, colchão com manta e móbile."""
    T = WALL_T
    br = lambda k, L, A, z: ("branco", 2) if k != "end" else ("branco", 1)
    b = []
    for l in (1, 29.5):
        for a in (T + 0.5, 13):
            b.append(Box(l, a, 0, l + 1.5, a + 1.5, 34, br))
    b.append(Box(1, T + 0.5, 10, 31, 14.5, 12, br))
    b.append(Box(2.5, T + 2, 12, 29.5, 13, 16, lencol))
    b.append(Box(14, T + 2, 16, 29, 13, 17.5, manta(("azul", 2), ("branco", 2))))
    b.append(Box(4, T + 3, 16, 9, 11, 18, lencol))
    for l in range(4, 29, 3):
        b.append(Box(l, 13.5, 12, l + 1, 14.5, 30, br))  # grade da frente
    b.append(Box(1, 13, 30, 31, 15, 32, br))
    b.append(Box(1, T + 0.5, 12, 31, T + 2, 32, br))
    b.append(Box(28, 9, 32, 29, 10, 52, br))  # haste do móbile
    b.append(Box(20, 9, 51, 29, 10, 52, br))
    for t, c in enumerate((("ambar", 2), ("azul", 2), ("verde", 4))):
        b.append(Box(20.5 + t * 3, 8.5, 44, 22 + t * 3, 10.5, 46, c))
        b.append(Box(21 + t * 3, 9.3, 46, 21.4 + t * 3, 9.7, 51, ("conc", 3)))
    return b


def trocador_boxes():
    T = WALL_T
    br = lambda k, L, A, z: ("branco", 2) if not (k == "side" and int(z) in (8, 16)) else ("branco", 1)
    b = [Box(1, T + 0.5, 0, 15, 14, 24, br), Box(2, T + 1, 24, 14, 13.5, 27, S(("azul", 2), ("azul", 1)))]
    b += [Box(3, T + 1.5, 27, 7, T + 6, 31, S(("branco", 2), ("branco", 1))),  # fraldas
          Box(10, T + 2, 27, 12, T + 4, 31, S(("verde", 5), ("verde", 4)))]
    return b


def carrinho_bebe_boxes():
    roda = lambda k, L, A, z: ("asf", 1)
    b = cyl_a(4, 3, 4, 3, 3, roda) + cyl_a(12, 3, 4, 3, 3, roda) + cyl_a(4, 12, 13, 3, 3, roda) + cyl_a(12, 12, 13, 3, 3, roda)
    b += [Box(3, 4, 7, 13, 12, 17, S(("azul", 1), ("azul", 0))), Box(4, 5, 17, 12, 11, 17.5, lencol),
          Box(3, 4, 17, 6, 12, 25, S(("azul", 2), ("azul", 1))), Box(12, 7.5, 17, 16, 8.5, 26, ("conc", 3)),
          Box(15, 4, 25, 16, 12, 26, ("conc", 3))]
    return b


def colchao_chao_boxes():
    """Colchão no chão (3 x 2), lençol, travesseiros e edredom (casal recém-mudado)."""
    T = WALL_T
    b = [Box(1, T + 1, 0, 47, 30, 6, lambda k, L, A, z: ("creme", 3) if k == "top" else (("creme", 2) if int(z) % 3 else ("azul", 1))),
         Box(2, T + 1.5, 6, 46, 29.5, 6.5, lencol),
         Box(3, T + 3, 6.5, 12, 15, 10, lencol), Box(3, 17, 6.5, 12, 28, 10, lencol)]
    for t in range(6):
        l0 = 20 + rnd(1387, t, 1) * 20
        a0 = T + 2 + rnd(1387, t, 2) * 18
        b.append(Box(l0, a0, 6.5, l0 + 8, a0 + 6, 9 + rnd(1387, t, 3) * 2, colcha(("verde", 4), ("creme", 3), 1388 + t, True)))
    return b


def pilhas_cadernos_boxes():
    b = []
    for t, (l0, a0, n) in enumerate(((1.5, 2, 14), (8, 2.5, 10), (2, 9, 8), (9, 9.5, 12))):
        for q in range(n):
            c = [("azul", 1), ("verde", 3), ("ambar", 1), ("creme", 3), ("azul", 2), ("marrom", 2)][(q * 3 + t) % 6]
            d = (rnd(t, q, 1389) - 0.5) * 1.4
            b.append(Box(l0 + d, a0 + d * 0.5, q * 1.3, l0 + 5.5 + d, a0 + 5 + d * 0.5, q * 1.3 + 1.2, S(c, ("branco", 2))))
    return b


def planta_boxes(kind="costela", seed=1390):
    """Plantas da professora: costela-de-adão, fícus alto, samambaia pendurada (elevação 40)."""
    b = []
    if kind == "pendurada":
        b.append(Box(7.5, WALL_T + 3, 60, 8.5, WALL_T + 4, 76, ("conc", 2)))
        b += cyl(8, WALL_T + 4, 3.5, 52, 58, cyl_mat("terra", 2, 8, 3.5, top=("terra", 0)))
        for t in range(10):
            l = 4.5 + rnd(seed, t, 1) * 7
            a = WALL_T + 1.5 + rnd(seed, t, 2) * 5
            z1 = 58 - rnd(seed, t, 3) * 4
            z0 = 40 + rnd(seed, t, 4) * 10
            b.append(Box(l, a, z0, l + 1.2, a + 1.2, z1, ("verde", 4) if t % 3 else ("verde", 3)))
        return b
    b += cyl(8, 9, 4.5, 0, 11, cyl_mat("terra", 2, 8, 4.5, top=("terra", 0), bands=(9,), band=("terra", 3)))
    if kind == "costela":
        for t in range(7):
            ang = t / 7 * 6.28 + 0.3
            l = 8 + math.cos(ang) * 4
            a = 9 + math.sin(ang) * 3
            z = 18 + rnd(seed, t, 1) * 12
            b.append(Box(8, 8.5, 10, 9, 9.5, z, ("verde", 2)))
            leaf = lambda k, L, A, zz, t=t: ("verde", 4) if (int(L + zz) % 3 or k == "top") else ("verde", 2)
            b.append(Box(min(l, 8) - 2, a - 2, z - 1, max(l, 8) + 2, a + 2, z + 1, leaf))
    else:  # fícus: tronco e copa em tufos
        b.append(Box(7.5, 8.5, 10, 8.5, 9.5, 34, ("marrom", 1)))
        for t in range(14):
            l = 4 + rnd(seed, t, 1) * 8
            a = 5 + rnd(seed, t, 2) * 8
            z = 28 + rnd(seed, t, 3) * 22
            b.append(Box(l, a, z, l + 3, a + 3, z + 3, ("verde", 3) if t % 3 else ("verde", 4)))
    return b


def quadro_negro_boxes():
    """Quadro-negro pequeno com contas e letras a giz (elevação 26)."""
    def m(k, L, A, z, o="x"):
        if k != "side":
            return ("marrom", 2)
        if L < 1.8 or L >= 14.2 or z < 27.8 or z >= 47.2:
            return ("marrom", 2)
        if z < 29:
            return ("marrom", 3)  # aparador do giz
        if 40 <= z < 45 and text_on("ABC", L - 3, 44 - z):
            return ("branco", 2)
        if 32 <= z < 37 and text_on("2+2", L - 3, 36 - z):
            return ("branco", 1)
        return ("verde", 1) if rnd(int(L), int(z), 1391) > 0.1 else ("verde", 2)
    return [Box(1, WALL_T, 26, 15, WALL_T + 1, 48, m), Box(4, WALL_T + 1, 28.5, 6, WALL_T + 2, 29.3, ("branco", 2))]


def farda_cabide_boxes():
    """Cabideiro com a farda do policial (camisa, quepe) e coturnos."""
    b = cyl(8, 8, 3.5, 0, 1.5, cyl_mat("marrom", 1, 8, 3.5))
    b.append(Box(7.5, 7.5, 1.5, 8.5, 8.5, 58, ("marrom", 2)))
    camisa = lambda k, L, A, z: ("ambar", 1) if k == "side" and 9 <= L < 11 and 44 <= z < 47 else (
        ("azul", 0) if int(z) % 9 else ("vidro", 0))
    b += [Box(3, 6, 28, 13, 10, 52, camisa), Box(1.5, 6.5, 34, 3, 9.5, 51, ("azul", 0)), Box(13, 6.5, 34, 14.5, 9.5, 51, ("azul", 0)),
          Box(6.5, 6, 50, 9.5, 10, 53, ("creme", 3))]
    b += cyl(8, 8, 3.5, 58, 60, cyl_mat("azul", 0, 8, 3.5))
    b += cyl(8, 8, 3, 60, 63, cyl_mat("azul", 0, 8, 3, top=("azul", 0)))
    b.append(Box(7, 10.8, 60.5, 9, 11.3, 62.5, ("ambar", 2)))  # distintivo do quepe
    for l in (3, 10):  # coturnos
        b += [Box(l, 11, 0, l + 3, 15, 2.5, ("escuro", 1)), Box(l, 11, 2.5, l + 3, 13, 8, ("escuro", 1))]
    return b


def armario_armas_boxes():
    """Armário de aço do policial, porta aberta, suportes vazios."""
    T = WALL_T

    def m(k, L, A, z):
        if k == "top":
            return ("conc", 1)
        if k == "side" and 2 <= L < 14 and 3 <= z < 54:
            if int(z) in (16, 36) and 3 <= L < 13:
                return ("conc", 2)  # prateleira
            if 38 <= z < 52 and int(L) % 3 == 0:
                return ("asf", 3)  # suportes vazios
            if 18 <= z < 22 and 4 <= L < 9:
                return ("ambar", 0)  # caixa de munição vazia
            return ("asf", 0)
        return ("asf", 3) if rnd(int(L), int(z), 1392) > 0.05 else ("asf", 2)
    return [Box(1, T + 0.5, 0, 15, 14, 56, m), Box(14, 14, 3, 15.5, 27, 54, S(("asf", 3), ("asf", 3)))]


def cama_cachorro_boxes():
    b = []
    for t in range(4):
        r = 6 - t * 0.3
        b += cyl(7, 8, r, t * 1.5, t * 1.5 + 1.5, cyl_mat("ambar", 0, 7, r, top=("marrom", 2)))
    b += cyl(7, 8, 4, 0, 2.5, cyl_mat("creme", 2, 7, 4, top=("creme", 2)))
    b += cyl(13.5, 13.5, 2, 0, 2, cyl_mat("conc", 3, 13.5, 2, top=("conc", 1)))  # tigela vazia
    b.append(Box(2, 13, 0, 8, 13.6, 0.6, ("conc", 3)))  # coleira largada
    return b


def quadro_diploma_boxes():
    """Diploma da academia de polícia e foto de farda (elevação 34)."""
    def m(k, L, A, z):
        if k != "side":
            return ("marrom", 1)
        if 1 <= L < 8 and 36 <= z < 46:
            if L < 1.8 or L >= 7.2 or z < 36.8 or z >= 45.2:
                return ("ambar", 0)
            if abs(z - 43) < 0.5 or (int(z) in (39, 41) and 2.5 <= L < 6.5):
                return ("asf", 3)
            if (L - 4.5) ** 2 + (z - 38) ** 2 < 1:
                return ("ambar", 2)  # selo
            return ("creme", 3)
        if 9 <= L < 15 and 34 <= z < 44:
            if L < 9.8 or L >= 14.2 or z < 34.8 or z >= 43.2:
                return ("asf", 2)
            if (L - 12) ** 2 + (z - 40.5) ** 2 < 2:
                return ("creme", 2)
            if z < 39:
                return ("azul", 0)
            return ("vidro", 2)
        return None
    return [Box(1, WALL_T, 34, 15, WALL_T + 0.8, 46, m)]


def filtro_caseiro_boxes():
    """Filtro caseiro sobre a bancada: garrafa cortada invertida com areia, carvão e pedras pingando no
    pote (elevação Z_ARMARIO)."""
    Z = Z_ARMARIO

    def camadas(k, L, A, z):
        if k == "top":
            return ("vidro", 2)
        u = z - Z
        if u < 10:
            return ("vidro", 1) if L > 8 else ("vidro", 2)
        if u < 13:
            return ("conc", 2) if rnd(int(L), int(z), 1393) > 0.3 else ("conc", 1)  # pedras
        if u < 16:
            return ("escuro", 1)  # carvão
        if u < 21:
            return ("creme", 2) if int(L + z) % 3 else ("creme", 1)  # areia
        if u < 22:
            return ("conc", 3)
        return ("vidro", 2)
    b = cyl(8, 9, 3.6, Z, Z + 9, cyl_mat("vidro", 2, 8, 3.6, top=("vidro", 1)))
    b += cyl(8, 9, 3, Z + 9, Z + 26, camadas)
    b += cyl(8, 9, 1, Z + 8, Z + 10, cyl_mat("azul", 2, 8, 1))
    b.append(Box(10, 6, Z + 24, 11, 7, Z + 28, ("conc", 3)))  # pano amarrado
    return b


def garrafa(cl, ca, z0, h=11, cheia=0.8, tampa=("azul", 2), r=1.6):
    m = lambda k, L, A, z: ("vidro", 2) if k == "top" else (("vidro", 2) if z < z0 + h * cheia and L < cl else
                                                             ("vidro", 1) if z < z0 + h * cheia else ("branco", 1))
    b = cyl(cl, ca, r, z0, z0 + h, m)
    b += cyl(cl, ca, r * 0.5, z0 + h, z0 + h + 2, cyl_mat(tampa[0], tampa[1], cl, r * 0.5))
    return b


def mesa_cartas_boxes():
    """Mesa (2 x 2) com garrafas de água, cartas e envelopes, 2 cadeiras."""
    w = lambda k, L, A, z: wood(k, L, A, z, 2)
    b = []
    for l, a in ((6, 6), (25, 6), (6, 24), (25, 24)):
        b.append(Box(l, a, 0, l + 1.5, a + 1.5, 20, w))
    b.append(Box(5, 5, 20, 27, 26, 22, w))
    b += cadeira_em(8, 26, "+A") + cadeira_em(19, 26, "+A")
    for t, (l, a, h) in enumerate(((8, 9, 11), (11, 8, 11), (9.5, 12, 9), (24, 9, 11))):
        b += garrafa(l, a, 22, h, 0.9 - t * 0.2)
    for t in range(5):
        l0 = 13 + rnd(1394, t, 1) * 8
        a0 = 11 + rnd(1394, t, 2) * 10
        env = t % 2 == 0
        b.append(Box(l0, a0, 22 + t * 0.3, l0 + 5, a0 + (3.5 if env else 4.5), 22.3 + t * 0.3,
                     lambda k, L, A, z, env=env: ("creme", 3) if env else (("azul", 0) if int(A * 2) % 2 and int(L) % 4 else ("branco", 2))))
    b.append(Box(7, 18, 22, 8.2, 22, 22.6, ("azul", 1)))  # caneta
    return b


def garrafas_chao_boxes():
    b = []
    for t, (l, a) in enumerate(((3, 4), (6.5, 3.5), (10, 4.5), (4.5, 8), (8, 8.5), (12, 8))):
        b += garrafa(l, a, 0, 11, 0.85 - (t % 3) * 0.25)
    b += cyl_h(3, 13, 12.5, 1.6, 1.6, lambda k, L, A, z: ("vidro", 2) if k == "top" else ("vidro", 1))  # deitada
    return b


# --- igreja ---

def banco_igreja_boxes(cobertor=False):
    """Banco da nave (4 x 1), encosto em +A (olha para o altar no fundo), genuflexório."""
    w = lambda k, L, A, z: wood(k, L, A, z, 1)
    w2 = lambda k, L, A, z: wood(k, L, A, z, 2)
    b = []
    for l in (0.5, 61.5):
        b.append(Box(l, 2, 0, l + 2, 15, 15, w))
        b.append(Box(l, 10, 15, l + 2, 14, 32, w))
        b.append(Box(l, 10.5, 32, l + 2, 13.5, 33.5, w2))
    b.append(Box(2.5, 3, 12, 61.5, 11, 14, w2))  # assento
    b.append(Box(2.5, 11, 14, 61.5, 13, 30, lambda k, L, A, z: ("marrom", 1) if k == "side" and int(z) in (14, 29) else w(k, L, A, z)))
    b.append(Box(2.5, 11, 30, 61.5, 13.5, 31.5, w2))
    b.append(Box(4, 13.5, 3, 60, 15.5, 5, w))  # genuflexório (da fileira de trás)
    if cobertor:
        mt = manta(("verde", 3), ("ambar", 0))
        b += [Box(8, 3.5, 14, 30, 11, 15.5, mt), Box(8, 2.5, 6, 30, 3.5, 15.5, mt),
              Box(32, 4, 14, 38, 10, 17, lencol),  # travesseiro
              Box(44, 4, 14, 52, 9.5, 22, S(("verde", 2), ("verde", 1))), Box(45, 3.5, 17, 51, 4, 21, ("verde", 1))]  # mochila
        b += garrafa(56, 7, 14, 10, 0.6)
    return b


def altar_boxes():
    """Altar de pedra (3 x 1) com toalha branca de barra âmbar e cruz bordada."""
    pedra = clad_pedra(1395, 6)

    def m(k, L, A, z):
        if k == "top":
            return ("branco", 2) if rnd(int(L), int(A), 1396) > 0.05 else ("branco", 1)
        if z >= 14:
            if z < 16:
                return ("ambar", 1) if int(L) % 2 else ("ambar", 0)  # barra
            if k == "side" and (23 <= L < 25 and 17 <= z < 27 or 20 <= L < 28 and 23 <= z < 25):
                return ("ambar", 1)  # cruz
            return ("branco", 2) if int(L) % 6 else ("branco", 1)
        return pedra(L if k == "side" else A, z)
    return [Box(1, 2, 0, 47, 14, Z_ALTAR, m), Box(0, 1, Z_ALTAR - 1, 48, 15, Z_ALTAR, S(("branco", 2), ("branco", 1)))]


def chama(cl, ca, z0, h=3):
    return [Box(cl - 0.6, ca - 0.6, z0, cl + 0.6, ca + 0.6, z0 + h * 0.6, ("ambar", 2)),
            Box(cl - 0.3, ca - 0.3, z0 + h * 0.6, cl + 0.3, ca + 0.3, z0 + h, ("branco", 2))]


def vela(cl, ca, z0, h, r=1.1, acesa=True):
    b = cyl(cl, ca, r, z0, z0 + h, cyl_mat("creme", 3, cl, r, top=("branco", 2)))
    if acesa:
        b += chama(cl, ca, z0 + h)
    return b


def velas_altar_boxes():
    """Sobre o altar (3 x 1): dois castiçais, velas acesas e o livro aberto (elevação Z_ALTAR)."""
    Z = Z_ALTAR
    lat = lambda cl: cyl_mat("ambar", 1, cl, 2, top=("ambar", 2))
    b = []
    for cl in (6, 42):
        b += cyl(cl, 8, 2.5, Z, Z + 1.5, lat(cl))
        b.append(Box(cl - 0.5, 7.5, Z + 1.5, cl + 0.5, 8.5, Z + 10, ("ambar", 1)))
        b += cyl(cl, 8, 1.8, Z + 10, Z + 11, lat(cl))
        b += vela(cl, 8, Z + 11, 8)
    for t, (l, a, h) in enumerate(((13, 6, 4), (15, 10, 6), (33, 7, 5), (35, 11, 3))):
        b += vela(l, a, Z, h, 1)
    b += [Box(19, 5, Z, 29, 12, Z + 1.5, S(("marrom", 1), ("marrom", 0))),
          Box(19.5, 5.5, Z + 1.5, 24, 11.5, Z + 2.2, ("creme", 3)), Box(24, 5.5, Z + 1.5, 28.5, 11.5, Z + 2.2, ("branco", 2)),
          Box(23.5, 11, Z + 0.5, 24.5, 12.6, Z + 2.4, ("ambar", 1))]  # fitinha
    return b


def castical_boxes():
    lat = cyl_mat("ambar", 0, 8, 3, top=("ambar", 1))
    b = cyl(8, 8, 3.5, 0, 2, lat)
    b.append(Box(7.4, 7.4, 2, 8.6, 8.6, 34, ("ambar", 0)))
    b += cyl(8, 8, 2.5, 34, 35.5, cyl_mat("ambar", 1, 8, 2.5, top=("ambar", 2)))
    b += vela(8, 8, 35.5, 10, 1.3)
    return b


def velas_chao_boxes():
    b = cyl(8, 8, 5, 0, 0.5, lambda k, L, A, z: ("creme", 3) if k == "top" else ("creme", 2))  # cera derretida
    for t, (l, a, h) in enumerate(((5, 5, 9), (9, 4.5, 6), (11.5, 8, 11), (6.5, 10, 5), (10, 11.5, 7), (3.5, 8, 4))):
        b += vela(l, a, 0.5, h, 1.1 + (t % 2) * 0.3)
    return b


def cruz_parede_boxes():
    """Cruz grande de madeira na parede do fundo (elevação 46)."""
    w = lambda k, L, A, z: wood(k, L, A, z, 2)
    return [Box(6.5, WALL_T, 46, 9.5, WALL_T + 2, 92, w), Box(1, WALL_T, 76, 15, WALL_T + 2, 79, w),
            Box(7, WALL_T + 2, 50, 9, WALL_T + 2.5, 52, ("ambar", 0))]


def pulpito_boxes():
    w = lambda k, L, A, z: wood(k, L, A, z, 2)
    b = [Box(3, 3, 0, 13, 12, 3, w), Box(5, 5, 3, 11, 10, 30, lambda k, L, A, z: ("marrom", 1) if k == "side" and
                                                                     (int(z) in (8, 26) or int(L) in (6, 9)) else wood(k, L, A, z, 2))]
    for t in range(4):  # tampo inclinado (sobe para -A)
        b.append(Box(3, 2 + t * 3, 30, 13, 5 + t * 3, 34 - t, w))
    b += [Box(4.5, 4, 34, 11.5, 11, 34.6, ("branco", 2))]
    return b


def pia_batismal_boxes():
    pedra = lambda k, L, A, z: ("conc", 4) if k == "top" else (("conc", 3) if L < 8 else ("conc", 2))
    b = cyl(8, 8, 4.5, 0, 3, pedra) + cyl(8, 8, 2.2, 3, 18, pedra)
    b += cyl(8, 8, 6, 18, 25, cyl_mat("conc", 3, 8, 6, top=lambda L, A: ("vidro", 1) if math.hypot(L - 8, A - 8) < 4.5 else ("conc", 4)))
    return b


def estrado_boxes():
    def m(k, L, A, z):
        if k == "top":
            return wood("top", L, A, z, 2) if int(A) % 4 else ("marrom", 1)
        return ("marrom", 1)
    return [Box(0, 0, 0, CELL, CELL, 5, m)]


def colchonete_boxes(cor=("azul", 1), seed=1397):
    """Colchonete (2 x 1) com cobertor e travesseiro (quem dormiu na igreja)."""
    b = [Box(1, 2, 0, 31, 14, 3, S(cor, (cor[0], max(0, cor[1] - 1)))),
         Box(2, 4, 3, 8, 12, 5.5, lencol)]
    for t in range(4):
        l0 = 10 + rnd(seed, t, 1) * 14
        b.append(Box(l0, 2.5, 3, l0 + 8, 13.5, 4.5 + rnd(seed, t, 2) * 2, colcha(("ambar", 0), ("marrom", 1), seed + t, True)))
    return b


def garrafas_lacradas_boxes():
    """Fardos de água lacrada (tampa azul) empilhados."""
    def fardo(seed):
        def m(k, L, A, z):
            if k == "top":
                return ("azul", 2) if (int(L) % 4 in (1, 2) and int(A) % 4 in (1, 2)) else ("vidro", 2)
            u = L if k == "side" else A
            zz = z % 10
            if 4 <= zz < 6.5:
                return ("branco", 2) if int(u) % 4 else ("azul", 1)  # rótulo
            if int(u) % 4 == 0:
                return ("vidro", 1)
            return ("vidro", 2)
        return m
    return [Box(1, 1, 0, 15, 15, 10, fardo(1)), Box(1.5, 1.5, 10, 14.5, 14.5, 20, fardo(2)), Box(2, 2, 20, 10, 14, 30, fardo(3))]


def caixas_doacao_boxes():
    def m(k, L, A, z):
        if k == "top" and 2 <= L < 14 and 3 <= A < 13:
            q = (int(L) // 3, int(A) // 3)
            if (L % 3 - 1.5) ** 2 + (A % 3 - 1.5) ** 2 < 1.4:
                return [("conc", 3), ("ambar", 1), ("verde", 4)][(q[0] + q[1]) % 3]  # latas
            return ("marrom", 0)
        return papelao(1398, fita=False)(k, L, A, z)
    b = [Box(1, 2, 0, 15, 14, 11, m)]
    b.append(Box(3, 3, 11, 13, 9, 13, manta(("azul", 1), ("creme", 2))))
    return b


def armario_sacristia_boxes():
    T = WALL_T

    def m(k, L, A, z):
        if k == "top":
            return ("marrom", 2)
        if k == "side":
            if z >= 58 and (int(L) % 4 == 0 or z >= 62):
                return ("marrom", 2)
            if 15.5 <= L < 16.5 or z < 3:
                return ("marrom", 0)
            if (int(L) in (4, 12, 20, 28) or int(z) in (10, 32, 54)) and 3 <= z < 56:
                return ("marrom", 0)
            if int(L) in (14, 18) and 30 <= z < 34:
                return ("ambar", 1)
        return ("marrom", 1) if rnd(int(L), int(z), 1399) > 0.08 else ("marrom", 0)
    b = [Box(1, T + 0.5, 0, 31, 15, 64, m)]
    b.append(Box(2, 15, 10, 6, 15.6, 40, lambda k, L, A, z: ("branco", 2) if int(z) % 6 else ("ambar", 1)))  # estola pendurada
    return b


def mesa_sacristia_boxes():
    w = lambda k, L, A, z: wood(k, L, A, z, 1)
    b = [Box(2, WALL_T + 2, 0, 4, WALL_T + 4, 24, w), Box(28, WALL_T + 2, 0, 30, WALL_T + 4, 24, w),
         Box(2, 12, 0, 4, 14, 24, w), Box(28, 12, 0, 30, 14, 24, w), Box(1, WALL_T + 1, 24, 31, 15, 26, w)]
    b += cyl(8, 9, 1.8, 26, 27, cyl_mat("ambar", 1, 8, 1.8)) + [Box(7.5, 8.5, 27, 8.5, 9.5, 30, ("ambar", 1))]
    b += cyl(8, 9, 2, 30, 33, cyl_mat("ambar", 1, 8, 2, top=("ambar", 0)))  # cálice
    b += [Box(13, 6, 26, 21, 13, 28, S(("marrom", 0), ("marrom", 0))), Box(13.5, 6.5, 28, 20.5, 12.5, 28.5, ("creme", 3))]
    b += vela(25, 8, 26, 6, 1, acesa=False) + vela(27.5, 11, 26, 5, 1, acesa=False)
    b += cyl(25, 12, 1.8, 26, 32, cyl_mat("conc", 3, 25, 1.8, top=("vidro", 1)))  # jarra
    return b


def bau_boxes(aberto=False):
    """Baú de madeira com cintas de ferro (2 x 1) — o baú da igreja (T-101)."""
    T = WALL_T

    def m(k, L, A, z):
        u = L if k != "end" else A
        if int(u) in (3, 4, 27, 28) or (k != "top" and int(z) in (1, 12)):
            return ("asf", 1)  # cintas
        if k == "side" and 14 <= L < 18 and 8 <= z < 12:
            return ("conc", 3) if not aberto else ("asf", 2)  # fechadura
        if k == "top":
            return ("marrom", 3) if int(A) % 4 else ("marrom", 2)
        return ("marrom", 2) if int(z) % 5 else ("marrom", 1)
    b = [Box(1, T + 2, 0, 31, 15, 13, m)]
    if aberto:
        b[0] = Box(1, T + 2, 0, 31, 15, 13, lambda k, L, A, z: ("marrom", 0) if k == "top" and 2.5 <= L < 29.5 and T + 3 <= A < 14
                   else m(k, L, A, z))
        b.append(Box(4, T + 4, 9, 18, 12, 12, manta(("azul", 1), ("creme", 2))))
        b.append(Box(1, T + 0.5, 13, 31, T + 2, 26, lambda k, L, A, z: ("asf", 1) if int(L) in (3, 4, 27, 28) else ("marrom", 2)))
    else:
        b.append(Box(0.5, T + 1.5, 13, 31.5, 15.5, 15.5, lambda k, L, A, z: ("asf", 1) if int(L) in (3, 4, 27, 28) else
                     (("marrom", 3) if k == "top" else ("marrom", 1))))
    return b


def catalog_casas(P, floor, obj):
    """Peças da T-095 (no fim do catálogo; nenhuma peça existente muda)."""
    def parede(nome, h, boxes, solido, desc, orients=("x", "y"), prio=1):
        P.append(dict(nome=nome, grupo="parede", camada="parede", prioridade=prio, nl=1, na=1, altura=h,
                      orients=orients, boxes=boxes, contorno=False, solido=solido, descricao=desc))

    def decal(nome, nl, na, mat, desc, prio=1):
        obj(nome, prio, nl, na, 0, [Box(0, 0, 0, nl * CELL, na * CELL, 0, mat)], desc, contorno=False,
            camada="decoracao", solido=False, grupo="decoracao")

    desc_t = {"lisa": "lisa", "porta": "porta interna fechada", "porta_aberta": "porta interna aberta (folha para dentro, +A)",
              "janela_noite": "janela com luz de fora à noite (chuva)", "janela_dia": "janela com luz de fora de dia (nublado)",
              "tabuas": "janela tapada por dentro com tábuas (frestas de luz)"}
    for estilo, cfg in CASA_INT.items():
        if estilo not in CASAS:
            continue  # T-133: lojas do centro (catalog_centro)
        nome_c = estilo.replace("casa_", "casa ")
        for acab, tipo in CASA_INT_TIPOS:
            nome_t = tipo if not acab else (acab if tipo == "lisa" else f"{acab}_{tipo}")
            parede(f"parede_{estilo}_int_{nome_t}", ANDAR,
                   lambda o, e=estilo, a=acab, t=tipo: casa_int_boxes(e, a, t, o), not tipo.startswith("porta"),
                   f"{nome_c} por dentro ({cfg['desc']}){', azulejo até 52 px' if acab else ''}: {desc_t[tipo]}",
                   prio=1 if tipo in ("lisa", "porta", "porta_aberta", "janela_noite", "janela_dia") else 2)
        for corte, h in CORTE_H.items():
            alt = "meia altura" if corte == "meia" else "só o rodapé"
            parede(f"parede_{estilo}_corte_{corte}", h, lambda o, e=estilo, c=corte: casa_corte_boxes(e, c), True,
                   f"{nome_c} por dentro, parede cortada ({alt}, {h} px): frente do mapa ou divisória")
            parede(f"parede_{estilo}_corte_{corte}_porta", h, lambda o, e=estilo, c=corte: casa_corte_boxes(e, c, True), False,
                   f"{nome_c} por dentro, parede cortada ({alt}) com vão de porta e soleira")
            parede(f"canto_{estilo}_corte_{corte}", h, casa_corte_boxes(estilo, corte, canto=True), True,
                   f"{nome_c}: pilar que fecha o encontro de duas paredes cortadas ({alt})", orients=("-",))
    desc_i = {"lisa": "lisa", "porta": "porta ogival de madeira (sacristia)", "porta_aberta": "porta ogival aberta (escuro além)",
              "janela_noite": "vitral ogival à noite (cores apagadas)", "janela_dia": "vitral ogival de dia (luz colorida)",
              "janela_quebrada": "vitral quebrado", "tabuas": "vitral tapado com tábuas por dentro",
              "coluna": "pilastra de pedra com capitel", "via_sacra": "quadrinho da via-sacra com cruz"}
    for tipo in IGREJA_INT_TIPOS:
        parede(f"parede_igreja_int_{tipo}", IGREJA_INT_H, lambda o, t=tipo: igreja_int_boxes(t, o), not tipo.startswith("porta"),
               f"Igreja por dentro (reboco creme, barrado de pedra, cornija; {IGREJA_INT_H} px): {desc_i[tipo]}")
    for corte, h in CORTE_H.items():
        alt = "meia altura" if corte == "meia" else "só o rodapé"
        parede(f"parede_igreja_corte_{corte}", h, lambda o, c=corte: igreja_corte_boxes(c), True,
               f"Igreja por dentro, parede cortada ({alt}, {h} px)")
        parede(f"parede_igreja_corte_{corte}_porta", h, lambda o, c=corte: igreja_corte_boxes(c, True), False,
               f"Igreja por dentro, parede cortada ({alt}) com vão de porta")
        parede(f"canto_igreja_corte_{corte}", h, igreja_corte_boxes(corte, canto=True), True,
               f"Igreja: pilar das paredes cortadas ({alt})", orients=("-",))

    # pisos
    floor("chao_assoalho", 1, floor_assoalho(1401), "Assoalho de tábuas (ao longo de x)")
    floor("chao_assoalho_escuro", 1, floor_assoalho(1402, ("marrom", 1), ("marrom", 2), ("marrom", 0), gasto=0.25),
          "Assoalho escuro e gasto (casa velha)")
    floor("chao_assoalho_claro", 1, floor_assoalho(1403, ("creme", 1), ("creme", 2), ("creme", 0), larg=5),
          "Assoalho claro de pinho (chalé, casa verde)")
    floor("chao_carpete_bege", 1, floor_carpete_v(1404, ("creme", 2), ("creme", 1), 0.1), "Carpete bege (quartos e salas)")
    floor("chao_carpete_azul", 1, floor_carpete_v(1405, ("azul", 1), ("azul", 0)), "Carpete azul (quarto dos meninos)")
    floor("chao_linoleo", 1, floor_xadrez_casa(1406, ("creme", 3), ("verde", 4)), "Linóleo xadrez creme e verde (cozinha)")
    floor("chao_terracota", 1, floor_terracota(1407), "Lajota de barro (cozinha, área)")
    floor("chao_hidraulico", 1, floor_hidraulico(1408), "Ladrilho hidráulico (cozinha e banheiro antigos)")
    floor("chao_porcelanato", 1, floor_porcelanato(1409), "Porcelanato cinza grande (casa de reboco)")
    floor("chao_igreja", 1, floor_igreja(1410), "Lajotas de pedra em xadrez da nave")
    floor("chao_igreja_b", 1, floor_igreja(1411, barro=0.3), "Lajotas da nave sujas de barro (pegadas)")
    floor("chao_igreja_tapete", 1, floor_tapete_igreja, "Passadeira azul do corredor central (ao longo de L)",
          orients=("x", "y"))

    # decalques
    decal("decal_tapete_oval", 3, 2, decal_casa(1, 48, 32, "tapete_oval"), "Tapete oval trançado (sala)")
    decal("decal_tapete", 3, 3, decal_casa(1412, 48, 48, "tapete"), "Tapete retangular com barra e franja")
    decal("decal_tapete_b", 3, 3, decal_casa(1413, 48, 48, "tapete"), "Tapete retangular azul", prio=2)
    decal("decal_tapete_estrada", 3, 2, decal_casa(1414, 48, 32, "tapete_estrada"), "Tapete de brincar com ruas (meninos)")
    decal("decal_brinquedos_quarto", 2, 2, decal_casa(1415, 32, 32, "brinquedos"), "Carrinhos, blocos, lápis e desenhos no chão")
    decal("decal_cartas", 2, 2, decal_casa(1416, 32, 32, "cartas"), "Cartas e envelopes espalhados")
    decal("decal_cobertores", 3, 3, decal_casa(1417, 48, 48, "cobertores"), "Cobertores e travesseiros no chão (dormiram aqui)")
    decal("decal_cera", 2, 2, decal_casa(1418, 32, 32, "cera"), "Pingos de cera e fósforos queimados")

    # escada dos sobrados
    obj("escada_casa", 1, 6, 2, ANDAR + 24, escada_casa_boxes(),
        "Escada interna dos sobrados (6 x 2): sobe um andar para -L (pé na ponta +L); corrimão em +A", ("x", "y"),
        contorno=False)
    P.append(dict(nome="escada_casa_descida", grupo="objeto", camada="objeto", prioridade=1, nl=6, na=2, altura=30,
                  orients=("x", "y"), render=escada_descida_render, contorno=False, solido=True,
                  descricao="Vão da escada no andar de cima (mesma posição da escada_casa de baixo): entra-se pela "
                            "ponta -L e os degraus descem para +L; guarda-corpo em +A e na ponta +L"))

    # sala
    obj("sofa", 1, 3, 2, 30, sofa_boxes(("verde", 3), 1420), "Sofá de 3 lugares verde", ("x", "y"))
    obj("sofa_b", 1, 3, 2, 30, sofa_boxes(("azul", 1), 1421), "Sofá de 3 lugares azul", ("x", "y"))
    obj("sofa_c", 2, 3, 2, 30, sofa_boxes(("marrom", 2), 1422), "Sofá de 3 lugares marrom (couro gasto)", ("x", "y"))
    obj("poltrona_casa", 1, 1, 1, 28, poltrona_casa_boxes(("azul", 1)), "Poltrona de sala", ("x", "y"))
    obj("poltrona_manta", 1, 1, 1, 29, poltrona_casa_boxes(("verde", 2), True), "Poltrona do idoso com manta xadrez e chinelos",
        ("x", "y"))
    obj("mesa_centro", 1, 2, 1, 14, mesa_centro_boxes(), "Mesa de centro com revistas e caneca", ("x", "y"))
    obj("estante_livros", 1, 2, 1, 59, estante_livros_boxes(1423), "Estante de livros cheia", ("x", "y"))
    obj("estante_livros_b", 2, 2, 1, 59, estante_livros_boxes(1424, 0.35), "Estante de livros com falhas", ("x", "y"))
    obj("rack_tv", 1, 2, 1, 38, rack_tv_boxes(), "Rack com TV de tubo", ("x", "y"))
    obj("rack_tv_plana", 1, 2, 1, 35, rack_tv_boxes(True), "Rack baixo com TV de tela plana (casa nova)", ("x", "y"))
    obj("lareira_pedra", 1, 2, 1, ANDAR, lareira_boxes("pedra"), "Lareira de pedra com chaminé até o teto, consolo e lenha",
        ("x", "y"))
    obj("lareira_tijolo", 1, 2, 1, ANDAR, lareira_boxes("tijolo"), "Lareira de tijolo com chaminé até o teto", ("x", "y"))
    obj("abajur_pe", 1, 1, 1, 48, abajur_pe_boxes(), "Abajur de pé (apagado)", solido=False)
    obj("quadros_familia", 1, 1, 1, 55, quadros_familia_boxes(), "Porta-retratos de família na parede", ("x", "y"),
        solido=False, elevacao=34)
    obj("cortina_casa", 1, 1, 1, 60, cortina_casa_boxes(("creme", 2)), "Cortinas creme abertas (janela das casas)",
        ("x", "y"), solido=False, elevacao=20)
    obj("cortina_casa_b", 2, 1, 1, 60, cortina_casa_boxes(("azul", 1)), "Cortinas azuis abertas", ("x", "y"),
        solido=False, elevacao=20)

    # cozinha
    obj("armario_cozinha", 1, 1, 1, Z_ARMARIO, armario_cozinha_boxes(), "Armário de cozinha de madeira com tampo (módulo)",
        ("x", "y"))
    obj("armario_cozinha_b", 1, 1, 1, Z_ARMARIO, armario_cozinha_boxes(("verde", 4), ("creme", 3), seed=1425),
        "Armário de cozinha de fórmica verde (módulo)", ("x", "y"))
    obj("pia_casa", 1, 1, 1, Z_ARMARIO + 6, armario_cozinha_boxes(pia=True), "Pia da cozinha sobre o armário de madeira",
        ("x", "y"))
    obj("pia_casa_b", 1, 1, 1, Z_ARMARIO + 6, armario_cozinha_boxes(("verde", 4), ("creme", 3), True, 1426),
        "Pia da cozinha sobre o armário de fórmica", ("x", "y"))
    obj("fogao_casa", 1, 1, 1, Z_ARMARIO + 7, fogao_casa_boxes(), "Fogão de 4 bocas com forno", ("x", "y"))
    obj("fogao_casa_panela", 1, 1, 1, Z_ARMARIO + 9, fogao_casa_boxes(True), "Fogão com panelão de água fervida (Holm)",
        ("x", "y"))
    obj("geladeira_casa", 1, 1, 1, 50, geladeira_casa_boxes(), "Geladeira de casa", ("x", "y"))
    obj("geladeira_desenhos", 1, 1, 1, 50, geladeira_casa_boxes(True), "Geladeira com desenhos das crianças e ímãs (Aldin)",
        ("x", "y"))
    obj("armario_parede", 1, 1, 1, 60, armario_parede_boxes(), "Armário aéreo de madeira", ("x", "y"), solido=False,
        elevacao=40)
    obj("armario_parede_b", 2, 1, 1, 60, armario_parede_boxes(("verde", 4)), "Armário aéreo de fórmica verde", ("x", "y"),
        solido=False, elevacao=40)
    obj("mesa_jantar", 1, 2, 2, 25, mesa_jantar_boxes(), "Mesa de jantar com 4 cadeiras e pratos")
    obj("mesa_jantar_toalha", 2, 2, 2, 25, mesa_jantar_boxes(("creme", 3)), "Mesa de jantar com toalha")

    # banheiro e quarto
    obj("banheira", 1, 2, 1, 22, banheira_boxes(), "Banheira esmaltada com torneira", ("x", "y"))
    obj("guarda_roupa", 1, 2, 1, 62, guarda_roupa_boxes(), "Guarda-roupa de 2 portas", ("x", "y"))
    obj("guarda_roupa_aberto", 1, 2, 2, 62, guarda_roupa_boxes(True), "Guarda-roupa aberto, roupas penduradas e falhas",
        ("x", "y"))
    obj("cama_casal_b", 1, 3, 3, 28, cama_v_boxes(3, ("azul", 2), ("branco", 2), seed=1427), "Cama de casal (colcha azul)",
        ("x", "y"))
    obj("cama_solteiro_b", 1, 3, 2, 26, cama_v_boxes(2, ("verde", 4), ("creme", 3), seed=1428), "Cama de solteiro (colcha verde)",
        ("x", "y"))

    # famílias (docs/narrativa.md, "Casas das primeiras ruas")
    obj("beliche_meninos", 1, 3, 2, 58, beliche_meninos_boxes(), "Aldin: beliche dos meninos (azul), colchas e urso", ("x", "y"))
    obj("bau_brinquedos", 1, 1, 1, 28, bau_brinquedos_boxes(), "Aldin: baú de brinquedos aberto (bola, robô, espada)",
        ("x", "y"))
    obj("poster_foguete", 1, 1, 1, 50, poster_boxes(), "Aldin: pôster de foguete na parede", ("x", "y"), solido=False,
        elevacao=30)
    obj("escrivaninha", 1, 2, 1, 36, escrivaninha_boxes("meninos"), "Escrivaninha com desenhos, lápis de cor e luminária",
        ("x", "y"))
    obj("escrivaninha_cadernos", 1, 2, 1, 36, escrivaninha_boxes("cadernos"), "Quill: escrivaninha com pilhas de cadernos",
        ("x", "y"))
    obj("galoes_fileira", 1, 3, 1, 18, galoes_fileira_boxes(), "Holm: galões de água fervida em fileira dupla", ("x", "y"))
    obj("mesinha_remedios", 1, 1, 1, Z_MESINHA + 6, mesinha_remedios_boxes(), "Holm: mesinha com remédios, copo e agenda")
    obj("cama_hospitalar", 1, 3, 2, 34, cama_hospitalar_boxes(), "Varga: cama hospitalar da avó acamada", ("x", "y"))
    obj("suporte_soro", 1, 1, 1, 62, suporte_soro_boxes(), "Varga: suporte de soro (bolsa vazia)", solido=False)
    obj("cadeira_rodas", 1, 1, 1, 30, cadeira_rodas_boxes(), "Varga: cadeira de rodas vazia com manta", ("x", "y"))
    obj("barricada", 1, 2, 1, 52, barricada_boxes(), "Varga: móveis contra a porta (guarda-roupa, cômoda, mesa virada, tábuas)",
        ("x", "y"))
    obj("caixas_mudanca", 1, 1, 1, 29, caixas_mudanca_boxes(), "Fenwick: pilha de caixas de mudança fechadas")
    obj("caixas_mudanca_fila", 1, 2, 1, 22, caixas_mudanca_boxes(True), "Fenwick: caixas de mudança em fila", ("x", "y"))
    obj("berco", 1, 2, 1, 52, berco_boxes(), "Fenwick: berço montado com manta e móbile", ("x", "y"))
    obj("trocador", 1, 1, 1, 31, trocador_boxes(), "Fenwick: trocador com fraldas", ("x", "y"))
    obj("carrinho_bebe", 1, 1, 1, 26, carrinho_bebe_boxes(), "Fenwick: carrinho de bebê", ("x", "y"))
    obj("colchao_chao", 1, 3, 2, 11, colchao_chao_boxes(), "Fenwick: colchão no chão (cama ainda não montada)", ("x", "y"),
        solido=False)
    obj("pilhas_cadernos", 1, 1, 1, 18, pilhas_cadernos_boxes(), "Quill: pilhas de cadernos dos alunos", solido=False)
    obj("planta_costela", 1, 1, 1, 32, planta_boxes("costela", 1429), "Quill: costela-de-adão em vaso de barro")
    obj("planta_ficus", 1, 1, 1, 52, planta_boxes("ficus", 1430), "Quill: fícus alto em vaso de barro")
    obj("samambaia_pendurada", 1, 1, 1, 76, planta_boxes("pendurada", 1431), "Quill: samambaia pendurada no teto (perto da parede)",
        ("x", "y"), solido=False, elevacao=40)
    obj("quadro_negro", 1, 1, 1, 48, quadro_negro_boxes(), "Quill: quadro-negro pequeno com ABC e 2+2", ("x", "y"),
        solido=False, elevacao=26)
    obj("farda_cabide", 1, 1, 1, 63, farda_cabide_boxes(), "Dunn: cabideiro com a farda, o quepe e os coturnos")
    obj("armario_armas", 1, 1, 1, 56, armario_armas_boxes(), "Dunn: armário de aço aberto, suportes vazios", ("x", "y"))
    obj("cama_cachorro", 1, 1, 1, 6, cama_cachorro_boxes(), "Dunn: caminha de cachorro vazia, tigela e coleira", solido=False)
    obj("quadro_diploma", 1, 1, 1, 46, quadro_diploma_boxes(), "Dunn: diploma da academia e foto de farda", ("x", "y"),
        solido=False, elevacao=34)
    obj("filtro_caseiro", 1, 1, 1, Z_ARMARIO + 28, filtro_caseiro_boxes(),
        "Strand: filtro caseiro (garrafa com areia, carvão e pedras pingando no pote), sobre o armário",
        elevacao=Z_ARMARIO, sobre="armario_cozinha", solido=False)
    obj("mesa_cartas", 1, 2, 2, 34, mesa_cartas_boxes(), "Strand: mesa com garrafas de água, cartas e 2 cadeiras")
    obj("garrafas_chao", 1, 1, 1, 13, garrafas_chao_boxes(), "Strand: garrafas de água no chão", solido=False)

    # igreja
    obj("banco_igreja", 1, 4, 1, 34, banco_igreja_boxes(), "Banco da nave (encosto em +A: olha para o altar no fundo)",
        ("x", "y"))
    obj("banco_igreja_cobertor", 1, 4, 1, 34, banco_igreja_boxes(True), "Banco da nave com cobertor, travesseiro, mochila e garrafa",
        ("x", "y"))
    obj("altar", 1, 3, 1, Z_ALTAR, altar_boxes(), "Altar de pedra com toalha (cruz bordada)", ("x", "y"))
    obj("velas_altar", 1, 3, 1, Z_ALTAR + 22, velas_altar_boxes(), "Castiçais, velas acesas e livro aberto sobre o altar",
        ("x", "y"), elevacao=Z_ALTAR, sobre="altar", solido=False)
    obj("castical", 1, 1, 1, 49, castical_boxes(), "Castiçal alto de latão com vela acesa")
    obj("velas_chao", 1, 1, 1, 15, velas_chao_boxes(), "Velas acesas no chão sobre cera derretida", solido=False)
    obj("cruz_parede", 1, 1, 1, 92, cruz_parede_boxes(), "Cruz grande de madeira na parede do fundo", ("x", "y"), solido=False,
        elevacao=46)
    obj("pulpito", 1, 1, 1, 35, pulpito_boxes(), "Púlpito de madeira com a bíblia", ("x", "y"))
    obj("pia_batismal", 1, 1, 1, 25, pia_batismal_boxes(), "Pia batismal de pedra com água")
    obj("estrado", 1, 1, 1, 5, estrado_boxes(), "Estrado de madeira do presbitério (módulo de 1 célula, 5 px)", solido=False)
    obj("colchonete", 1, 2, 1, 7, colchonete_boxes(), "Colchonete com cobertor e travesseiro", ("x", "y"), solido=False)
    obj("colchonete_b", 2, 2, 1, 7, colchonete_boxes(("verde", 3), 1432), "Colchonete verde", ("x", "y"), solido=False)
    obj("garrafas_lacradas", 1, 1, 1, 30, garrafas_lacradas_boxes(), "Fardos de água lacrada (tampa azul) empilhados")
    obj("caixas_doacao", 1, 1, 1, 13, caixas_doacao_boxes(), "Caixa de doação com latas e cobertor dobrado")
    obj("armario_sacristia", 1, 2, 1, 64, armario_sacristia_boxes(), "Sacristia: armário de vestes com estola", ("x", "y"))
    obj("mesa_sacristia", 1, 2, 1, 34, mesa_sacristia_boxes(), "Sacristia: mesa com cálice, livro, velas e jarra", ("x", "y"))
    obj("bau_igreja", 1, 2, 1, 16, bau_boxes(), "Baú de madeira com cintas de ferro (baú da T-101), fechado", ("x", "y"))
    obj("bau_igreja_aberto", 1, 2, 1, 26, bau_boxes(True), "Baú da igreja aberto (tampa erguida, manta dentro)", ("x", "y"))


# --- prévias dos interiores do M6 (T-095) ---

def _int_casa(s, estilo, ox, oy, W, H, pisos, fundo=None, esquerda=None, divs=(), frente_portas=()):
    """Casa por dentro na prévia: fundo e esquerda cheios, frente e direita só o rodapé, divisórias meia
    altura. pisos: [(nomes, i0, j0, i1, j1)]; divs: [(eixo, linha, a, b, portas)] (coordenadas locais)."""
    for k, (nomes, i0, j0, i1, j1) in enumerate(pisos):
        s.ground(nomes, ox + i0, oy + j0, ox + i1, oy + j1, 1450 + k)
    _paredes(s, estilo, "x", oy, ox, ox + W, {ox + i: t for i, t in (fundo or {}).items()})
    _paredes(s, estilo, "y", ox, oy, oy + H, {oy + j: t for j, t in (esquerda or {}).items()})
    for eixo, linha, a, b, portas in divs:
        o0, o1 = (ox, oy) if eixo == "x" else (oy, ox)
        _paredes(s, estilo, eixo, linha + o1, a + o0, b + o0, {p + o0: "porta" for p in portas}, corte="meia")
    _paredes(s, estilo, "x", oy + H, ox, ox + W, {ox + p: "porta" for p in frente_portas}, corte="rodape")
    _paredes(s, estilo, "y", ox + W, oy, oy + H, corte="rodape")
    s.put(f"canto_{estilo}_corte_rodape", ox + W, oy + H)

    def p(nome, i, j):
        s.put(nome, ox + i, oy + j)
    return p


def scene_int_casas_a(manifest, imgs, repo):
    """Casa branca (sugestão: Aldin): térreo com escada, sala e cozinha; andar de cima com o vão da
    escada, quarto dos meninos, banheiro e quarto do casal."""
    s = Scene(manifest, imgs, repo)
    p = _int_casa(s, "casa_branca", 0, 0, 13, 10,
                  [("chao_assoalho", 0, 0, 7, 10), ("chao_linoleo", 7, 0, 13, 5), ("chao_assoalho", 7, 5, 13, 10)],
                  {9: "azulejo_janela_dia", 7: "azulejo", 8: "azulejo", 10: "azulejo", 11: "azulejo", 12: "azulejo"},
                  {4: "janela_dia", 7: "janela_dia"}, [("y", 7, 0, 10, (7,)), ("x", 5, 7, 13, (10,))], (3,))
    p("escada_casa_x", 1, 0)
    p("sofa_y", 0, 4)
    p("cortina_casa_y", 0, 7)
    p("abajur_pe", 0, 8)
    p("mesa_centro_y", 2, 5)
    p("decal_tapete", 2, 4)
    p("decal_brinquedos_quarto", 4, 7)
    p("poltrona_casa_y", 0, 3)
    for i, n in ((7, "armario_cozinha_x"), (8, "armario_cozinha_x"), (9, "pia_casa_x"), (10, "fogao_casa_x"),
                 (11, "armario_cozinha_x"), (12, "geladeira_desenhos_x")):
        p(n, 0 + i, 0)
    p("armario_parede_x", 7, 0)
    p("armario_parede_x", 8, 0)
    p("armario_parede_x", 11, 0)
    p("mesa_jantar", 8, 2)
    p("decal_bicicleta_infantil", 9, 7)
    s.actor(5.5, 8.5)
    q = _int_casa(s, "casa_branca", 16, 0, 13, 10,
                  [("chao_assoalho", 0, 0, 7, 4), ("chao_carpete_azul", 0, 4, 7, 10), ("chao_banheiro", 7, 0, 13, 4),
                   ("chao_carpete_bege", 7, 4, 13, 10)],
                  {7: "azulejo", 8: "azulejo", 9: "azulejo", 10: "azulejo_janela_dia", 11: "azulejo", 12: "azulejo"},
                  {6: "janela_dia", 9: "janela_dia"}, [("x", 4, 0, 13, (3, 10)), ("y", 7, 0, 10, (2,))])
    q("escada_casa_descida_x", 1, 0)
    q("beliche_meninos_y", 0, 6)
    q("poster_foguete_y", 0, 5)
    q("escrivaninha_y", 0, 4)
    q("decal_tapete_estrada", 2, 6)
    q("bau_brinquedos_y", 3, 9)
    q("decal_brinquedos_quarto", 4, 7)
    q("banheira_x", 7, 0)
    q("vaso_x", 9, 0)
    q("pia_banheiro_x", 11, 0)
    q("espelho_x", 11, 0)
    q("toalha_x", 12, 0)
    q("cama_casal_b_x", 8, 4)
    q("criado_mudo_abajur_x", 7, 4)
    q("guarda_roupa_x", 11, 4)
    q("decal_roupas", 10, 8)
    s.actor(16 + 5.5, 7.5)
    return s


def scene_int_casas_b(manifest, imgs, repo):
    """Casa azul (sugestão: Holm, o viúvo) e casa velha (sugestão: Varga, barricada e avó acamada)."""
    s = Scene(manifest, imgs, repo)
    p = _int_casa(s, "casa_azul", 0, 0, 11, 9,
                  [("chao_carpete_bege", 0, 0, 6, 9), ("chao_linoleo", 6, 0, 11, 5), ("chao_assoalho", 6, 5, 11, 9)],
                  {1: "janela_dia", 6: "azulejo", 7: "azulejo", 8: "azulejo_janela_dia", 9: "azulejo", 10: "azulejo"},
                  {3: "janela_dia"}, [("y", 6, 0, 9, (3, 7)), ("x", 5, 6, 11, (9,))], (2,))
    p("poltrona_manta_x", 1, 0)
    p("cortina_casa_x", 1, 0)
    p("abajur_pe", 0, 0)
    p("galoes_fileira_x", 2, 0)
    p("quadros_familia_x", 3, 0)
    p("mesinha_remedios", 2, 2)
    p("rack_tv_y", 0, 4)
    p("decal_tapete_oval", 1, 3)
    p("galoes_agua_y", 0, 7)
    for i, n in ((6, "armario_cozinha_x"), (7, "pia_casa_x"), (8, "armario_cozinha_x"), (9, "fogao_casa_panela_x"),
                 (10, "geladeira_casa_x")):
        p(n, i, 0)
    p("galoes_agua_x", 6, 3)
    p("cama_solteiro_b_x", 7, 5)
    p("criado_mudo_abajur_x", 10, 5)
    s.actor(4.5, 6.5)
    q = _int_casa(s, "casa_velha", 14, 0, 12, 10,
                  [("chao_assoalho_escuro", 0, 0, 12, 5), ("chao_assoalho_escuro", 0, 5, 6, 10), ("chao_hidraulico", 6, 5, 12, 10)],
                  {8: "tabuas", 10: "tabuas"}, {3: "tabuas", 5: "tabuas", 8: "porta"},
                  [("y", 6, 0, 10, (3, 8)), ("x", 5, 6, 12, (11,))], (2,))
    q("escada_casa_x", 0, 0)
    q("barricada_y", 0, 7)
    q("sofa_c_y", 0, 3)
    q("decal_sujeira", 2, 6)
    q("lampiao", 3, 4)
    q("cama_hospitalar_x", 7, 0)
    q("mesinha_remedios", 6, 0)
    q("suporte_soro", 10, 0)
    q("cadeira_rodas_x", 7, 3)
    for i, n in ((7, "armario_cozinha_x"), (8, "pia_casa_x"), (9, "fogao_casa_x"), (10, "geladeira_casa_x")):
        q(n, i, 5)
    q("decal_papeis", 8, 7)
    s.actor(14 + 4.5, 8.5)
    return s


def scene_int_casas_c(manifest, imgs, repo):
    """Casa de reboco (sugestão: Fenwick, casal jovem com bebê) e casa verde (sugestão: Quill, a professora)."""
    s = Scene(manifest, imgs, repo)
    p = _int_casa(s, "casa_reboco", 0, 0, 12, 9,
                  [("chao_porcelanato", 0, 0, 12, 5), ("chao_carpete_bege", 0, 5, 6, 9), ("chao_assoalho_claro", 6, 5, 12, 9)],
                  {5: "janela_dia", 6: "janela_dia", 8: "azulejo", 9: "azulejo", 10: "azulejo_janela_dia", 11: "azulejo"},
                  {2: "janela_dia", 7: "janela_dia"}, [("x", 5, 0, 12, (3, 9)), ("y", 6, 5, 9, ())], (1,))
    p("caixas_mudanca", 0, 0)
    p("caixas_mudanca", 1, 0)
    p("caixas_mudanca_fila_x", 2, 0)
    p("sofa_b_y", 0, 2)
    p("rack_tv_plana_x", 5, 0)
    p("caixas_mudanca", 4, 3)
    for i, n in ((8, "armario_cozinha_b_x"), (9, "pia_casa_b_x"), (10, "fogao_casa_x"), (11, "geladeira_casa_x")):
        p(n, i, 0)
    p("berco_x", 1, 5)
    p("trocador_x", 3, 5)
    p("carrinho_bebe_x", 4, 7)
    p("colchao_chao_x", 7, 5)
    p("caixas_mudanca", 10, 5)
    p("caixas_mudanca", 11, 5)
    p("mala_aberta_x", 9, 8)
    s.actor(6.5, 3.5)
    q = _int_casa(s, "casa_verde", 15, 0, 11, 9,
                  [("chao_assoalho_claro", 0, 0, 6, 9), ("chao_linoleo", 6, 0, 11, 4), ("chao_carpete_bege", 6, 4, 11, 9)],
                  {1: "janela_dia", 4: "janela_dia", 6: "azulejo", 7: "azulejo", 8: "azulejo_janela_dia", 9: "azulejo",
                   10: "azulejo"}, {2: "janela_dia"}, [("y", 6, 0, 9, (2, 6)), ("x", 4, 6, 11, (10,))], (3,))
    q("planta_costela", 0, 0)
    q("estante_livros_x", 2, 0)
    q("samambaia_pendurada_x", 4, 0)
    q("planta_ficus", 5, 0)
    q("escrivaninha_cadernos_y", 0, 4)
    q("quadro_negro_y", 0, 6)
    q("pilhas_cadernos", 0, 7)
    q("planta_costela", 0, 8)
    q("pilhas_cadernos", 3, 5)
    q("poltrona_casa_x", 1, 0)
    q("decal_tapete_b", 2, 3)
    q("decal_papeis", 3, 6)
    for i, n in ((6, "armario_cozinha_b_x"), (7, "armario_cozinha_b_x"), (8, "pia_casa_b_x"), (9, "fogao_casa_x"),
                 (10, "geladeira_casa_x")):
        q(n, i, 0)
    q("planta_costela", 9, 2)
    q("cama_casal_x", 7, 4)
    q("pilhas_cadernos", 10, 4)
    q("planta_ficus", 10, 7)
    s.actor(15 + 4.5, 7.5)
    return s


def scene_int_casas_d(manifest, imgs, repo):
    """Casa de tijolo (sugestão: Dunn, o policial) e chalé (sugestão: Strand, filtro e cartas)."""
    s = Scene(manifest, imgs, repo)
    p = _int_casa(s, "casa_tijolo", 0, 0, 12, 9,
                  [("chao_assoalho", 0, 0, 7, 9), ("chao_terracota", 7, 0, 12, 9)],
                  {4: "janela_dia", 7: "azulejo", 8: "azulejo", 9: "azulejo_janela_dia", 10: "azulejo", 11: "azulejo"},
                  {}, [("y", 7, 0, 9, (3, 7)), ("x", 5, 7, 12, (9,))], (3,))
    p("armario_armas_x", 0, 0)
    p("quadro_diploma_x", 1, 0)
    p("lareira_tijolo_x", 2, 0)
    p("poltrona_casa_x", 4, 0)
    p("sofa_c_x", 4, 3)
    p("escada_casa_y", 0, 2)
    p("cama_cachorro", 5, 6)
    p("decal_tapete_oval", 3, 5)
    for i, n in ((7, "armario_cozinha_x"), (8, "armario_cozinha_x"), (9, "pia_casa_x"), (10, "fogao_casa_x"),
                 (11, "geladeira_casa_x")):
        p(n, i, 0)
    p("mesa_jantar_toalha", 8, 2)
    p("farda_cabide", 8, 6)
    p("guarda_roupa_aberto_x", 10, 5)
    s.actor(6.5, 7.5)
    q = _int_casa(s, "casa_chale", 15, 0, 10, 8,
                  [("chao_assoalho", 0, 0, 10, 5), ("chao_assoalho", 0, 5, 5, 8), ("chao_hidraulico", 5, 5, 10, 8)],
                  {1: "janela_dia", 6: "azulejo", 7: "azulejo_janela_dia", 8: "azulejo", 9: "azulejo"},
                  {3: "janela_dia"}, [("x", 5, 0, 10, (2, 7)), ("y", 5, 5, 8, ())], (4,))
    q("lareira_pedra_x", 2, 0)
    q("poltrona_casa_x", 1, 0)
    q("mesa_cartas", 2, 2)
    q("decal_cartas", 1, 3)
    q("garrafas_chao", 0, 1)
    q("garrafas_chao", 4, 0)
    q("armario_cozinha_x", 6, 0)
    q("filtro_caseiro", 6, 0)
    q("pia_casa_x", 7, 0)
    q("fogao_casa_x", 8, 0)
    q("geladeira_casa_x", 9, 0)
    q("garrafas_chao", 8, 2)
    q("cama_solteiro_x", 0, 5)
    q("escrivaninha_x", 3, 5)
    q("box_chuveiro_x", 5, 5)
    q("vaso_x", 7, 5)
    q("pia_banheiro_x", 8, 5)
    q("espelho_x", 8, 5)
    s.actor(15 + 6.5, 3.5)
    return s


def scene_int_igreja(manifest, imgs, repo):
    """Igreja por dentro: nave com bancos, corredor, altar com velas e cruz, gente que dormiu ali
    (cobertores, colchonetes, água lacrada, doações) e a sacristia com o baú (T-101)."""
    s = Scene(manifest, imgs, repo)
    W, H = 17, 20
    s.ground(["chao_igreja", "chao_igreja", "chao_igreja_b"], 0, 0, W, H, 1460)
    s.ground("chao_assoalho_escuro", 12, 0, W, 6)
    for j in range(4, H):
        s.floor[(6, j)] = "chao_igreja_tapete_y"
    _paredes(s, "igreja", "x", 0, 0, W, {1: "janela_dia", 3: "coluna", 9: "coluna", 11: "janela_dia", 14: "janela_noite"})
    _paredes(s, "igreja", "y", 0, 0, H, {2: "coluna", 4: "janela_dia", 6: "coluna", 8: "janela_quebrada", 10: "coluna",
                                         12: "janela_dia", 14: "coluna", 16: "tabuas", 18: "via_sacra"})
    _paredes(s, "igreja", "y", 12, 0, 6, {3: "porta"}, corte="meia")
    _paredes(s, "igreja", "x", 6, 12, W, corte="meia")
    _paredes(s, "igreja", "x", H, 0, W, {6: "porta"}, corte="rodape")
    _paredes(s, "igreja", "y", W, 0, H, corte="rodape")
    s.put("canto_igreja_corte_rodape", W, H)
    for i in range(2, 11):
        for j in (0, 1, 2):
            if not (4 <= i < 9 and j == 0):
                s.put("estrado", i, j)
    s.put("altar_x", 5, 0)
    s.put("velas_altar_x", 5, 0)
    s.put("cruz_parede_x", 6, 0)
    s.put("castical", 2, 1)
    s.put("castical", 10, 1)
    s.put("pulpito_y", 9, 3)
    for j in (5, 7, 9, 11, 13, 15):
        s.put("banco_igreja_cobertor_x" if j in (7, 13) else "banco_igreja_x", 2, j)
        s.put("banco_igreja_x" if j != 9 else "banco_igreja_cobertor_x", 7, j)
    s.put("velas_chao", 1, 4)
    s.put("velas_chao", 11, 4)
    s.put("decal_cera", 1, 3)
    s.put("colchonete_y", 13, 8)
    s.put("colchonete_b_y", 15, 8)
    s.put("colchonete_y", 13, 12)
    s.put("decal_cobertores", 14, 15)
    s.put("garrafas_lacradas", 16, 7)
    s.put("garrafas_lacradas", 16, 9)
    s.put("garrafas_lacradas", 15, 11)
    s.put("caixas_doacao", 16, 13)
    s.put("caixas_doacao", 16, 18)
    s.put("pia_batismal", 2, 18)
    s.put("castical", 4, 18)
    s.put("decal_sujeira", 6, 17)
    s.put("armario_sacristia_x", 13, 0)
    s.put("mesa_sacristia_x", 15, 0)
    s.put("bau_igreja_y", 12, 3)
    s.put("lampiao", 16, 3)
    s.actor(6.5, 16.5)
    return s


def folha_casas(manifest, imgs):
    """Folha da T-095 sem as paredes (são 300+); as paredes vão nas prévias e na folha_paredes."""
    m = dict(manifest)
    m["pecas"] = [p for p in manifest["pecas"] if p.get("tarefa") == "T-095" and p["grupo"] != "parede"]
    return sheet(m, imgs)


def folha_paredes_casas(manifest, imgs):
    """Uma parede de cada tipo por casa (orientação x) e as da igreja."""
    m = dict(manifest)
    m["pecas"] = [p for p in manifest["pecas"] if p.get("tarefa") == "T-095" and p["grupo"] == "parede"
                  and p["orientacao"] != "y" and "_corte_" not in p["nome"]]
    return sheet(m, imgs)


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
            prio = 1 if tipo in ("lisa", "porta", "janela", "porta_cadeado", "ferramentas") else 2
            extra = {"tarefa": "T-070"} if style.startswith("manutencao") else {}
            P.append(dict(nome=f"parede_{style}_{tipo}", grupo="parede", camada="parede", prioridade=prio, **extra,
                          nl=1, na=1, altura=h, orients=("x", "y"), boxes=wall_boxes(style, tipo),
                          contorno=False, solido=tipo != "porta",
                          descricao=f"Parede {style.split('_')[0]} {tipo.replace('_', ' ')}, face {lado}"))
        if style.endswith("ext"):
            P.append(dict(nome=f"canto_{style}", grupo="parede", camada="parede", prioridade=1, nl=1, na=1, **extra,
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
    n0 = len(P)
    catalog_floresta(P, floor, obj, nat)
    for p in P[n0:]:
        p["tarefa"] = "T-070"
    n1 = len(P)
    catalog_interiores(P, floor, obj)
    for p in P[n1:]:
        p["tarefa"] = "T-078"
    n2 = len(P)
    catalog_posto(P, floor, obj, nat)
    for p in P[n2:]:
        p["tarefa"] = "T-084"
    n3 = len(P)
    catalog_bairro(P, floor, obj, nat)
    for p in P[n3:]:
        p["tarefa"] = "T-094"
    n4 = len(P)
    catalog_casas(P, floor, obj)
    for p in P[n4:]:
        p["tarefa"] = "T-095"
    n5 = len(P)
    catalog_centro(P, floor, obj)
    for p in P[n5:]:
        p["tarefa"] = "T-133"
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
            elif "render" in p:  # T-095: render próprio (ex.: vão da escada recortado no piso)
                arr, anchor, boxes = p["render"](oo)
                box = bounds(boxes, oo)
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
            for k in ("elevacao", "sobre", "tarefa"):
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

    def actor(self, ci, cj, img=None):
        """Personagem para a escala (padrão: protagonista; img: outro quadro 48 x 48, T-084)."""
        wx, wy = ci * CELL, cj * CELL
        self.items.append(dict(nome=None, wx=wx, wy=wy, aabb=(wx - 5, wy - 5, 0, wx + 5, wy + 5, 46), img=img))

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
                im = it.get("img") or self.prota
                if im:
                    blits.append((im, int(sx) - 24, int(sy) - 46))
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


def _mata_densa(s, W, H, seed, livre, n_arv=0.07):
    """Pinheiros, árvores, sub-bosque, samambaias e arbustos onde o chão é de mata e a célula está livre."""
    ocup = set()
    arv = ("pinheiro_a", "pinheiro_b", "pinheiro_c", "pinheiro_d", "pinheiro_e", "pinheiro_d", "pinheiro_b",
           "pinheiro_seco", "arvore_a")
    for j in range(H):
        for i in range(W):
            if not s.floor.get((i, j), "").startswith("chao_mata") or livre(i, j) or (i, j) in ocup:
                continue
            r = rnd(i, j, seed, 1)
            k = int(rnd(i, j, seed, 2) * 1000)
            if r < n_arv:
                s.put(arv[k % len(arv)], i, j)
                ocup.update((i + a, j + b) for a in (-1, 0, 1) for b in (-1, 0, 1))
            elif r < n_arv + 0.025 and not any((i + a, j + b) in ocup for a in (0, 1) for b in (0, 1)) \
                    and not livre(i + 1, j + 1):
                s.put(("sub_bosque_a", "sub_bosque_b", "sub_bosque_a")[k % 3], i, j)
                ocup.update((i + a, j + b) for a in (0, 1) for b in (0, 1))
            elif r < n_arv + 0.09:
                s.put(("samambaia_a", "samambaia_b", "samambaia_a", "arbusto_c", "arbusto_d", "arbusto_seco",
                       "tufo_grama_a", "toco")[k % 8], i, j)
                ocup.add((i, j))
            elif r < n_arv + 0.1:
                s.put(("decal_agulhas", "decal_folhas_mata")[k % 2], i, j)


def scene_floresta(manifest, imgs, repo):
    """Mata densa, trilha com bordas e raízes, lama com marcas de máquina, madeireira, cervo e cerca (T-070)."""
    s = Scene(manifest, imgs, repo)
    W, H = 60, 46
    s.ground(["chao_mata", "chao_mata_b", "chao_mata_c"], 0, 0, W, H, 31, (0.5, 0.3, 0.2))
    tr = {}
    for i in range(W):
        c = 26 + int(round(3 * math.sin(i / 8.0)))
        tr[i] = c
        for j in range(c - 1, c + 2):
            r = rnd(i, j, 32)
            s.floor[(i, j)] = "chao_trilha_raizes_x" if r < 0.1 else ("chao_trilha_lama" if r < 0.22 else "chao_trilha")
        s.floor[(i, c - 2)] = "chao_trilha_borda_n_x"
        s.floor[(i, c + 2)] = "chao_trilha_borda_s_x"
    # madeireira: clareira de terra e lama, marcas de pneu até a trilha
    s.ground(["chao_terra", "chao_lama", "chao_terra_b"], 32, 3, 57, 18, 34, (0.5, 0.3, 0.2))
    for i in (40, 44):
        for j in range(15, tr[i] - 1):
            s.floor[(i, j)] = "chao_lama_pneu_y"
    s.ground("chao_lama", 38, 18, 47, 21, 35)
    for nome, i, j in (("decal_marcas_pneu_x", 47, 13), ("decal_serragem", 40, 10), ("decal_serragem", 51, 12),
                       ("decal_serragem", 33, 13), ("decal_lama_b", 41, 20), ("decal_raizes_x", 22, 23),
                       ("decal_raizes_y", 6, 21), ("decal_terra_revirada", 11, 31), ("decal_galhos", 30, 30)):
        s.put(nome, i, j)
    s.put("pilha_toras_x", 34, 4)
    s.put("pilha_toras_y", 52, 4)
    s.put("maquina_florestal_x", 41, 5)
    s.put("lona_x", 35, 9)
    s.put("motosserra_x", 37, 13)
    s.put("galao", 50, 11)
    s.put("galao_tombado_x", 48, 12)
    for i, j in ((54, 14), (33, 16), (49, 16), (36, 2)):
        s.put("toco_serrado", i, j)
    s.put("tronco_x", 33, 1)
    # cervo fora da trilha, terra revirada em volta
    s.put("cervo_morto_x", 12, 32)
    # cerca da Halden
    linhas, n = placa_halden_layout()
    i = 0
    while i < W:
        if i == 20:
            s.put("cerca_placa_x", i, 40)
            i += n
            continue
        s.put("cerca_arame_caida_x" if i in (46, 48) else "cerca_arame_x", i, 40)
        i += 2
    s.put("arvore_caida_x", 2, 35)

    def livre(i, j):
        if 31 <= i < 58 and 2 <= j < 19:
            return True
        if i in tr and tr[i] - 3 <= j <= tr[i] + 5:
            return True
        if 37 <= i < 48 and j < tr.get(i, 0):
            return True
        if 8 <= i < 21 and 29 <= j < 40:
            return True
        if 38 <= j <= 41 or (0 <= i < 10 and 34 <= j < 38):
            return True
        return False
    _mata_densa(s, W, H, 36, livre)
    s.actor(24.5, tr[24] + 0.5)
    return s


def scene_manutencao(manifest, imgs, repo):
    """Casa de manutenção (tábuas, porta com cadeado, bancada, pé de cabra) e portões de tela (T-070)."""
    s = Scene(manifest, imgs, repo)
    W, H = 32, 26
    s.ground(["chao_mata", "chao_mata_b", "chao_mata_c"], 0, 0, W, H, 41, (0.5, 0.3, 0.2))
    s.ground(["chao_terra", "chao_terra_b", "chao_mata_c"], 3, 2, 17, 13, 42, (0.5, 0.2, 0.3))
    s.ground(["chao_madeira", "chao_madeira_b"], 6, 4, 13, 9, 43, (0.7, 0.3))
    for j in range(10, H):
        for i in (8, 9, 10):
            s.floor[(i, j)] = "chao_trilha"
        s.floor[(7, j)] = "chao_trilha_borda_n_y"
        s.floor[(11, j)] = "chao_trilha_borda_s_y"
    s.wall("manutencao_int", "x", 4, 6, 13, windows=(11,), special={8: "ferramentas", 9: "ferramentas"})
    s.wall("manutencao_int", "y", 6, 4, 9, windows=(6,))
    s.wall("manutencao_ext", "x", 9, 6, 13, windows=(7, 11), special={9: "porta_cadeado"})
    s.wall("manutencao_ext", "y", 13, 4, 9, windows=(5,), special={7: "janela_quebrada"})
    s.put("canto_manutencao_ext", 13, 9)
    for i in range(6, 13):
        for j in range(4, 9):
            s.put("telhado_manutencao_b" if rnd(i, j, 44) < 0.2 else "telhado_manutencao", i, j)
    s.put("bancada_x", 8, 4)
    s.put("pe_de_cabra_bancada_x", 9, 4)
    s.put("bancada_y", 6, 6)
    s.put("galao", 12, 4)
    s.put("pe_de_cabra_x", 9, 7)
    s.put("caixa_papelao", 7, 8)
    # cerca com portão de tela fechado e aberto
    i = 0
    while i < W:
        if i == 8:
            s.put("portao_tela_x", i, 15)
            i += 3
            continue
        if i == 20:
            s.put("portao_tela_aberto_x", i, 15)
            i += 3
            continue
        s.put("cerca_arame_x", i, 15)
        i += 2
    for j in range(16, H):
        for i in (20, 21, 22):
            s.floor[(i, j)] = "chao_trilha"
    s.put("pe_de_cabra_y", 15, 11)
    s.put("motosserra_y", 3, 10)
    s.put("toco_serrado", 15, 3)
    s.put("decal_folhas_mata", 14, 10)

    def livre(i, j):
        return (2 <= i < 18 and 1 <= j < 14) or 14 <= j <= 17 or (7 <= i <= 11) or (19 <= i <= 23 and j > 14)
    _mata_densa(s, W, H, 45, livre, 0.09)
    s.actor(9.5, 10.5)
    return s


def scene_estrada_servico(manifest, imgs, repo):
    """Estrada de serviço de cascalho com os portões da Halden abertos e a trilha soterrada (T-070)."""
    s = Scene(manifest, imgs, repo)
    W, H = 52, 36
    s.ground(["chao_mata", "chao_mata_b", "chao_mata_c"], 0, 0, W, H, 51, (0.5, 0.3, 0.2))
    s.ground(["chao_cascalho", "chao_cascalho", "chao_cascalho_b"], 0, 17, W, 23, 52)
    s.ground("chao_cascalho_sulco_x", 0, 18, W, 19)
    s.ground("chao_cascalho_sulco_x", 0, 21, W, 22)
    s.ground("chao_cascalho_borda_n_x", 0, 16, W, 17)
    s.ground("chao_cascalho_borda_s_x", 0, 23, W, 24)
    # trilha que desce até a estrada, soterrada no meio
    for j in range(0, 16):
        for i in (5, 6, 7):
            s.floor[(i, j)] = "chao_trilha"
        s.floor[(4, j)] = "chao_trilha_borda_n_y"
        s.floor[(8, j)] = "chao_trilha_borda_s_y"
    s.ground("chao_soterrado", 1, 2, 12, 13, 53)
    s.put("soterramento", 2, 3)
    s.put("soterramento_b", 7, 8)
    s.put("arvore_caida_y", 9, 1)
    s.put("arvore_caida_x", 0, 12)
    s.put("pedra_b", 1, 10)
    s.put("decal_galhos", 4, 13)
    # portões da Halden abertos, cerca dos dois lados
    for gi in (14, 36):
        s.put("portao_halden_aberto_y", gi, 17)
        for j in range(1, 17, 2):
            s.put("cerca_arame_y", gi, j)
        s.put("cerca_placa_y" if gi == 14 else "cerca_arame_y", gi, 23)
        j = 23 + (placa_halden_layout()[1] if gi == 14 else 2)
        while j < H:
            s.put("cerca_arame_y", gi, j)
            j += 2
    for nome, i, j in (("decal_poca_b", 24, 19), ("decal_lama_b", 30, 20), ("decal_marcas_pneu_x", 40, 17)):
        s.put(nome, i, j)

    def livre(i, j):
        return 15 <= j <= 24 or (0 <= i < 13 and j < 16) or i in (13, 14, 15, 35, 36, 37)
    _mata_densa(s, W, H, 54, livre)
    s.actor(24.5, 20.5)
    return s


# --- prévias dos interiores (T-078) ---

def _paredes(s, style, axis, line, a, b, tipos=None, corte=None):
    """tipos: {célula: tipo}; corte: 'meia'/'rodape' usa a parede cortada (tipo 'porta' -> vão)."""
    tipos = tipos or {}
    for i in range(a, b):
        t = tipos.get(i, "lisa")
        if corte:
            nome = f"parede_{style}_corte_{corte}" + ("_porta" if t.startswith("porta") else "")
        else:
            nome = f"parede_{style}_int_{t}"
        nome += f"_{axis}"
        if axis == "x":
            s.put(nome, i, line)
        else:
            s.put(nome, line, i)


def scene_int_lanchonete(manifest, imgs, repo, cheia=True):
    """Lanchonete por dentro: salão, balcão, cozinha, 2 banheiros e depósito. cheia: divisória do fundo
    do salão em altura total (vista do salão); senão cortada (meia altura) para ver os cômodos."""
    s = Scene(manifest, imgs, repo)
    W, H, J = 26, 18, 7  # divisória dos fundos em j = 7
    s.ground(["chao_lanchonete", "chao_lanchonete", "chao_lanchonete_b"], 0, J, W, H, 61)
    s.ground(["chao_cozinha", "chao_cozinha", "chao_cozinha_ralo"], 0, 0, 12, J, 62, (0.6, 0.3, 0.1))
    s.ground("chao_banheiro", 12, 0, 18, J)
    s.ground("chao_concreto", 18, 0, W, J)
    # paredes de fundo
    _paredes(s, "lanchonete", "x", 0, 0, 18, {i: "azulejo" for i in range(0, 18)} | {4: "azulejo_janela_noite"})
    _paredes(s, "lanchonete", "x", 0, 18, W, {22: "janela_noite"})
    _paredes(s, "lanchonete", "y", 0, 0, J, {j: "azulejo" for j in range(J)})
    _paredes(s, "lanchonete", "y", 0, J, H, {9: "lisa", 12: "janela_noite", 15: "janela_noite"})
    # divisória salão | fundos (porta da cozinha, banheiros, depósito)
    _paredes(s, "lanchonete", "x", J, 0, W, {6: "porta", 13: "porta_banheiro", 16: "porta_banheiro", 21: "porta_aberta"},
             None if cheia else "meia")
    for i in (12, 15, 18):
        _paredes(s, "lanchonete", "y", i, 0, J, corte="meia")
    # frente e lateral direita cortadas
    _paredes(s, "lanchonete", "x", H, 0, W, {8: "porta"}, corte="rodape")
    _paredes(s, "lanchonete", "y", W, 0, H, corte="rodape")
    s.put("canto_lanchonete_corte_rodape", W, H)
    # cozinha
    s.put("geladeira_x", 0, 0)
    s.put("prateleira_cozinha_x", 2, 0)
    s.put("fogao_x", 5, 0)
    s.put("chapa_x", 6, 0)
    s.put("fritadeira_x", 8, 0)
    s.put("pia_cozinha_x", 9, 0)
    for j in (2, 3, 4):
        s.put("bancada_inox_y", 0, j)
    s.put("pratos_sujos", 0, 3)
    for i in (4, 5, 6):
        s.put("bancada_inox_x", i, 3)
    s.put("pratos_sujos", 5, 3)
    s.put("decal_manchas", 7, 4)
    # banheiros
    for i0, esp in ((12, "espelho_x"), (15, "espelho_quebrado_x")):
        s.put("vaso_x", i0, 0)
        s.put("pia_banheiro_x", i0 + 2, 0)
        s.put(esp, i0 + 2, 0)
    s.put("decal_cacos", 16, 1)
    # depósito
    s.put("freezer_deposito_x", 18, 0)
    s.put("caixas_pilha", 20, 0)
    s.put("caixas_pilha", 21, 0)
    s.put("caixas_pilha", 20, 1)
    s.put("sacos", 24, 0)
    s.put("sacos", 25, 1)
    s.put("vassoura_x", 23, 0)
    s.put("prateleira_cozinha_y", 18, 2)
    s.put("esfregao_balde", 19, 4)
    s.put("caixa_papelao", 23, 4)
    # salão
    s.put("menu_parede_y", 0, 8)
    for i in range(2, 11):
        s.put("balcao_x", i, 10)
    s.put("balcao_ponta_x", 11, 10)
    s.put("caixa_registradora", 3, 10)
    s.put("maquina_cafe", 5, 10)
    s.put("vitrine_tortas", 7, 10)
    s.put("prato", 9, 10)
    s.put("radio", 10, 10)
    for i in (3, 5, 7, 9):
        s.put("banquinho", i, 11)
    s.put("cabine_y", 0, 11)
    s.put("cabine_rasgada_y", 0, 14)
    s.put("mesa_cadeiras_x", 14, 10)
    s.put("mesa_cadeiras_x", 19, 10)
    s.put("mesa_cadeiras_x", 15, 14)
    s.put("cadeira_tombada_x", 20, 15)
    s.put("cadeira_lanchonete", 22, 13)
    s.put("jukebox", 24, 8)
    s.put("telefone_parede_x", 18, J)
    s.put("decal_sujeira", 7, 14)
    s.put("decal_papeis", 12, 12)
    s.put("decal_manchas", 4, 15)
    s.put("bilhete", 17, 12)
    s.actor(8.5, 13.5)
    return s


def scene_int_motel(manifest, imgs, repo, cheia=True):
    """Motel por dentro: 3 quartos com banheiro (o do meio com a bagunça de fuga), corredor e recepção.
    cheia: parede dos quartos em altura total (vista do corredor, portas numeradas); senão cortada."""
    s = Scene(manifest, imgs, repo)
    W, J = 36, 10  # quartos em j 0..10, corredor j 10..14, recepção i 0..16, j 14..20
    s.ground(["chao_motel_carpete", "chao_motel_carpete", "chao_motel_carpete_b"], 0, 0, W, J, 71)
    s.ground("chao_motel_corredor", 0, J, W, 14)
    s.ground("chao_motel_recepcao", 0, 14, 16, 20)
    for q in range(3):
        s.ground("chao_motel_banheiro", q * 12, 0, q * 12 + 5, 5)
    # fundo
    for q in range(3):
        i0 = q * 12
        _paredes(s, "motel", "x", 0, i0, i0 + 5, {i: "azulejo" for i in range(i0, i0 + 5)})
        _paredes(s, "motel", "x", 0, i0 + 5, i0 + 12, {i0 + 8: "janela_noite"})
        s.put("cortina_x", i0 + 8, 0)
        if q:
            _paredes(s, "motel", "y", i0, 0, J, corte="meia")
        _paredes(s, "motel", "y", i0 + 5, 0, 5, {2: "porta"}, corte="meia")
        _paredes(s, "motel", "x", 5, i0, i0 + 5, {i0 + 3: "porta"}, corte="meia")
    _paredes(s, "motel", "y", 0, 0, J, {j: "azulejo" for j in range(5)})
    _paredes(s, "motel", "y", 0, J, 20, {16: "janela_noite"})
    # parede dos quartos (portas numeradas) e frente
    _paredes(s, "motel", "x", J, 0, W, {6: "porta_quarto_1", 18: "porta_quarto_2", 30: "porta_quarto_3"},
             None if cheia else "meia")
    _paredes(s, "motel", "x", 14, 16, W, corte="rodape")
    _paredes(s, "motel", "x", 14, 3, 16, {8: "porta", 9: "porta", 10: "porta"}, corte="meia")
    _paredes(s, "motel", "y", 16, 14, 20, corte="rodape")
    _paredes(s, "motel", "x", 20, 0, 16, {7: "porta"}, corte="rodape")
    _paredes(s, "motel", "y", W, 0, 14, corte="rodape")
    s.put("canto_motel_corte_rodape", W, 14)
    s.put("canto_motel_corte_rodape", 16, 20)
    # corredor
    for i in (3, 12, 24, 33):
        s.put("luminaria_parede_x", i, J)
    s.put("extintor_x", 14, J)
    s.put("maquina_gelo_x", 33, 10)
    s.put("decal_sujeira", 20, 11)
    # quartos
    # 1: arrumado, casal
    s.put("cama_casal_y", 7, 1)
    s.put("criado_mudo_abajur_x", 10, 1)
    s.put("comoda_y", 11, 5)
    s.put("tv_tubo_y", 11, 6)
    s.put("quadro_x", 6, 0)
    s.put("mala", 6, 8)
    # 2: bagunça de fuga
    s.put("cama_casal_desfeita_y", 19, 1)
    s.put("criado_mudo_abajur_x", 22, 1)
    s.put("comoda_aberta_y", 23, 5)
    s.put("tv_tubo_y", 23, 5)
    s.put("mala_aberta_x", 18, 6)
    s.put("decal_roupas", 20, 6)
    s.put("decal_lencol", 16, 6)
    s.put("cadeira", 21, 8)
    s.put("quadro_x", 18, 0)
    # 3: duas de solteiro
    s.put("cama_solteiro_y", 29, 1)
    s.put("cama_solteiro_desfeita_y", 32, 1)
    s.put("criado_mudo_abajur_x", 31, 1)
    s.put("cadeira", 34, 6)
    s.put("decal_papeis", 29, 6)
    # banheiros
    for q in range(3):
        i0 = q * 12
        s.put("box_chuveiro_y", i0, 0)
        s.put("vaso_x", i0 + 3, 0)
        s.put("pia_banheiro_y", i0, 3)
        s.put("espelho_y", i0, 3)
        s.put("toalha_x", i0 + 4, 0)
    # recepção
    for i in range(3, 9):
        s.put("balcao_recepcao_x", i, 17)
    s.put("livro_hospedes", 5, 17)
    s.put("campainha", 7, 17)
    s.put("folhetos", 3, 17)
    s.put("quadro_chaves_y", 0, 15)
    s.put("cadeira", 5, 15)
    s.put("poltrona_y", 0, 17)
    s.put("vaso_planta", 0, 19)
    s.put("vaso_planta", 15, 15)
    s.put("bilhete", 11, 18)
    s.actor(9.5, 12.5)
    return s


def scene_int_manutencao(manifest, imgs, repo):
    """Casa de manutenção por dentro: madeira e concreto, bancada, prateleira, painel, gerador, tambores,
    armário, mesa com mapa e lampião, beliche."""
    s = Scene(manifest, imgs, repo)
    W, H = 12, 9
    s.ground(["chao_madeira", "chao_madeira_b"], 0, 0, 7, H, 91, (0.7, 0.3))
    s.ground(["chao_concreto", "chao_concreto_b"], 7, 0, W, H, 92, (0.8, 0.2))
    _paredes(s, "manutencao", "x", 0, 0, W, {2: "ferramentas", 3: "ferramentas", 7: "janela_noite"})
    _paredes(s, "manutencao", "y", 0, 0, H, {2: "janela_dia"})
    _paredes(s, "manutencao", "x", H, 0, W, {5: "porta"}, corte="rodape")
    _paredes(s, "manutencao", "y", W, 0, H, corte="rodape")
    s.put("canto_manutencao_corte_rodape", W, H)
    s.put("bancada_x", 1, 0)
    s.put("prateleira_latas_x", 4, 0)
    s.put("quadro_ferramentas_x", 8, 0)
    s.put("gerador_x", 8, 0)
    s.put("tambor", 10, 0)
    s.put("tambor_b", 11, 0)
    s.put("tambor_tombado_y", 10, 2)
    s.put("armario_metal_y", 0, 3)
    s.put("beliche_y", 0, 5)
    s.put("mesa_mapa_x", 3, 4)
    s.put("lampiao_mesa", 4, 4)
    s.put("cadeira", 3, 6)
    s.put("lampiao", 7, 7)
    s.put("galao", 11, 5)
    s.put("decal_sujeira", 6, 5)
    s.put("decal_papeis", 2, 6)
    s.actor(6.5, 7.5)
    return s


# --- prévias do posto e da entrada de Ashford (T-084) ---

def _ferido_img(repo, k=0):
    path = os.path.join(repo, "assets", "sprites", "iso", "homem_ferido_iso_48x48.png")
    if not os.path.exists(path):
        return None
    return Image.open(path).convert("RGBA").crop((k * 48, 0, k * 48 + 48, 48))


def scene_entrada(manifest, imgs, repo):
    """Entrada de Ashford: rua de duas faixas, calçadas, casas com gramado e cerca, carros
    abandonados com portas abertas e malas, barreiras tombadas, cavaletes, placa de boas-vindas."""
    s = Scene(manifest, imgs, repo)
    W, H = 60, 44
    s.ground(["chao_gramado", "chao_gramado", "chao_gramado_b"], 0, 0, W, 12, 101)
    s.ground(["chao_gramado_b", "chao_gramado", "chao_grama_b"], 0, 30, W, H, 102)
    s.ground(["chao_calcada", "chao_calcada_b"], 0, 12, W, 14, 103, (0.75, 0.25))
    s.ground("chao_calcada_meiofio_x", 0, 14, W, 15)
    asf = ["chao_asfalto_a", "chao_asfalto_b", "chao_asfalto_c", "chao_asfalto_e", "chao_asfalto_bueiro"]
    s.ground(asf, 0, 15, W, 27, 104, (0.84, 0.06, 0.05, 0.03, 0.02))
    s.ground("chao_asfalto_borda_x", 0, 15, W, 16)
    s.ground("chao_asfalto_borda_x", 0, 26, W, 27)
    s.ground("chao_asfalto_faixa_x", 0, 21, W, 22)
    s.ground(["chao_calcada", "chao_calcada_b"], 0, 27, W, 30, 105, (0.7, 0.3))
    for i0 in (22, 42):  # entradas de garagem
        s.ground("chao_calcada", i0, 0, i0 + 4, 12)
    s.ground("chao_calcada", 14, 30, 18, H)
    # cercas e correio
    for i in range(10, W - 1, 2):
        if 22 <= i < 26 or 42 <= i < 46:
            continue
        s.put("cerca_madeira_quebrada_x" if i in (30, 52) else "cerca_madeira_x", i, 10)
    s.put("cerca_madeira_fim_x", 22, 10)
    s.put("cerca_madeira_fim_x", 42, 10)
    for i in range(0, W - 1, 2):
        if 14 <= i < 18:
            continue
        s.put("cerca_madeira_quebrada_x" if i in (8, 36) else "cerca_madeira_x", i, 31)
    s.put("caixa_correio_x", 21, 11)
    s.put("caixa_correio_aberta_x", 40, 11)
    s.put("caixa_correio_x", 13, 30)
    # postes, hidrante, placa
    for i in (10, 24, 38, 52):
        s.put("poste_rua_x", i, 12)
    s.put("hidrante", 31, 13)
    s.put("placa_bem_vindo_x", 1, 8)
    # carros abandonados, portas abertas
    s.put("carro_h_x", 4, 16)
    s.put("carro_g_x", 22, 22)
    s.put("carro_i_y", 44, 15)
    s.put("carro_d_x", 51, 22)
    # barreiras e cavaletes tombados
    s.put("barreira_concreto_tombada_x", 31, 16)
    s.put("barreira_concreto_x", 34, 23)
    s.put("barreira_plastico_x", 17, 16)
    s.put("barreira_plastico_tombada_x", 15, 23)
    s.put("cavalete_policia_x", 37, 19)
    s.put("cavalete_policia_tombado_y", 54, 16)
    s.put("cone", 40, 22)
    s.put("cone", 13, 20)
    # malas, roupas e lixo
    for nome, i, j in (("decal_roupas", 12, 21), ("decal_roupas", 29, 24), ("decal_papeis", 39, 19),
                       ("decal_lixo_a", 46, 27), ("decal_rachadura_a", 8, 23), ("decal_poca_b", 26, 18),
                       ("decal_folhas", 4, 28), ("decal_lixo_b", 55, 13)):
        s.put(nome, i, j)
    s.put("mala_tombada", 14, 21)
    s.put("mala_tombada_b", 13, 25)
    s.put("bolsa_viagem", 28, 20)
    s.put("mala_aberta_x", 31, 26)
    s.put("mala", 19, 27)
    s.put("mala_tombada", 47, 24)
    # árvores e arbustos dos quintais
    for k, (i, j) in enumerate(((6, 2), (16, 4), (30, 1), (36, 5), (50, 2), (57, 6), (5, 37), (24, 36), (44, 39), (54, 35))):
        s.put(("arvore_a", "arvore_b", "pinheiro_b")[k % 3], i, j)
    for k, (i, j) in enumerate(((12, 8), (19, 7), (28, 8), (34, 3), (48, 8), (2, 34), (20, 33), (32, 34), (48, 33))):
        s.put(("arbusto_a", "arbusto_b", "tufo_grama_b")[k % 3], i, j)
    s.actor(19.5, 21.5)
    return s


def scene_posto(manifest, imgs, repo):
    """Posto: pátio, cobertura com pilares e luminárias, 2 ilhas com bombas, carro na bomba com a
    mangueira no chão, placa de preços, loja de conveniência com vitrine, letreiro e baú de gelo."""
    s = Scene(manifest, imgs, repo)
    W, H = 48, 42
    s.ground(["chao_grama", "chao_grama_b", "chao_grama_c"], 0, 0, W, H, 111, (0.55, 0.3, 0.15))
    s.ground(["chao_posto", "chao_posto_b", "chao_posto_c"], 2, 2, 44, 29, 112, (0.8, 0.06, 0.14))
    s.ground(["chao_calcada", "chao_calcada_b"], 0, 29, W, 31, 113, (0.75, 0.25))
    asf = ["chao_asfalto_a", "chao_asfalto_b", "chao_asfalto_c", "chao_asfalto_e"]
    s.ground(asf, 0, 31, W, 42, 114, (0.86, 0.06, 0.05, 0.03))
    s.ground(asf, 4, 29, 14, 31, 115, (0.86, 0.06, 0.05, 0.03))  # entrada
    s.ground(asf, 30, 29, 38, 31, 116, (0.86, 0.06, 0.05, 0.03))
    s.ground("chao_asfalto_borda_x", 0, 31, W, 32)
    s.ground("chao_asfalto_faixa_trac_x", 0, 36, W, 37)
    # loja: i 26..40, j 2..10
    s.ground("chao_loja", 26, 2, 40, 10)
    _paredes(s, "loja", "x", 2, 26, 40)
    _paredes(s, "loja", "y", 26, 2, 10)
    for i in range(26, 40):
        t = {30: "porta", 33: "vitrine_quebrada", 28: "vitrine_cartaz", 35: "vitrine_cartaz"}.get(i, "vitrine" if i < 36 else "lisa")
        s.put(f"parede_loja_ext_{t}_x", i, 10)
    for j in range(2, 10):
        s.put("parede_loja_ext_porta_fundos_y" if j == 4 else "parede_loja_ext_lisa_y", 40, j)
    s.put("canto_loja_ext", 40, 10)
    for i in range(26, 40):
        for j in range(2, 10):
            s.put("telhado_loja_b" if rnd(i, j, 117) < 0.15 else "telhado_loja", i, j)
    s.put("letreiro_loja_x", 28, 10)
    s.put("bau_gelo_x", 37, 10)
    s.put("lixeira_posto", 26, 11)
    s.put("compressor_ar", 41, 12)
    s.put("decal_lixo_a", 34, 12)
    # cobertura i 4..18, j 11..24, pilares e ilhas
    for i, j in ((6, 13), (15, 13), (6, 21), (15, 21)):
        s.put("pilar_cobertura", i, j)
    s.put("ilha_bombas_x", 8, 13)
    s.put("ilha_bombas_x", 8, 19)
    s.put("bomba_x", 9, 13)
    s.put("bomba_x", 11, 13)
    s.put("bomba_x", 9, 19)
    s.put("bomba_mangueira_x", 11, 19)
    s.put("lixeira_posto", 13, 14)
    s.put("balde_rodo", 13, 20)
    s.put("mangueira_chao_x", 11, 21)
    s.put("decal_combustivel", 12, 21)
    s.put("carro_posto_x", 4, 23)
    s.put("carro_a_y", 17, 13)
    for i in range(4, 18):
        for j in range(11, 25):
            if j == 24:
                nome = "cobertura_posto_luz_x"
            elif i == 17:
                nome = "cobertura_posto_luz_y"
            else:
                nome = "cobertura_posto_b" if rnd(i, j, 118) < 0.06 else "cobertura_posto"
            s.put(nome, i, j)
    s.put("placa_precos_x", 0, 27)
    for i in (22, 42):
        s.put("poste_rua_x", i, 29)
    for nome, i, j in (("decal_oleo", 20, 20), ("decal_rachadura_b", 24, 26), ("decal_lixo_b", 2, 24),
                       ("decal_poca_b", 28, 22), ("decal_rachadura_a", 10, 37), ("decal_folhas", 42, 3)):
        s.put(nome, i, j)
    s.put("cone", 22, 24)
    for k, (i, j) in enumerate(((1, 1), (20, 0), (44, 1), (46, 8), (45, 22), (0, 12))):
        s.put(("pinheiro_a", "arvore_a", "pinheiro_b")[k % 3], i, j)
    for k, (i, j) in enumerate(((3, 8), (23, 4), (42, 18), (1, 20), (46, 27))):
        s.put(("arbusto_a", "tufo_grama_b", "arbusto_b")[k % 3], i, j)
    s.actor(21.5, 18.5)
    return s


def scene_int_posto(manifest, imgs, repo, cheia=True):
    """Loja do posto por dentro: salão (gôndolas, geladeiras, balcão com caixa, cigarros, revistas,
    café), banheiro, estoque com a porta dos fundos e sala do gerente (mesa, rádio, arquivo, cofre,
    quadro de avisos, janela para a loja). Bagunça de saque, rastro de sangue e o homem ferido."""
    s = Scene(manifest, imgs, repo)
    W, H, J = 22, 16, 6
    s.ground(["chao_loja", "chao_loja", "chao_loja_b"], 0, J, W, H, 121)
    s.ground("chao_banheiro", 0, 0, 5, J)
    s.ground(["chao_concreto", "chao_concreto_b"], 5, 0, 13, J, 122, (0.7, 0.3))
    s.ground("chao_escritorio", 13, 0, W, J)
    # fundo e esquerda (vitrine de dia, porta de vidro)
    _paredes(s, "loja", "x", 0, 0, 5, {i: "azulejo" for i in range(5)})
    _paredes(s, "loja", "x", 0, 5, 13, {9: "porta_fundos", 6: "cartazes"})
    _paredes(s, "loja", "x", 0, 13, W, {18: "janela_dia"})
    _paredes(s, "loja", "y", 0, 0, J, {j: "azulejo" for j in range(J)})
    _paredes(s, "loja", "y", 0, J, H, {j: ("porta_vidro" if j == 12 else "vitrine_dia") for j in range(J, H)})
    # divisória salão | fundos
    _paredes(s, "loja", "x", J, 0, W, {2: "porta_banheiro", 7: "porta_aberta", 17: "janela_interna",
                                        18: "janela_interna", 20: "porta", 15: "cartazes"},
             None if cheia else "meia")
    for i in (5, 13):
        _paredes(s, "loja", "y", i, 0, J, {2: "porta"} if i == 13 else None, corte="meia")
    _paredes(s, "loja", "x", H, 0, W, corte="rodape")
    _paredes(s, "loja", "y", W, 0, H, corte="rodape")
    s.put("canto_loja_corte_rodape", W, H)
    # banheiro
    s.put("vaso_x", 1, 0)
    s.put("pia_banheiro_x", 3, 0)
    s.put("espelho_quebrado_x", 3, 0)
    s.put("decal_cacos", 2, 2)
    # estoque
    s.put("prateleira_cozinha_x", 5, 0)
    s.put("caixas_pilha", 7, 0)
    s.put("caixas_pilha", 8, 0)
    s.put("caixas_pilha", 7, 1)
    s.put("fardos_agua", 11, 0)
    s.put("fardos_agua", 12, 0)
    s.put("fardos_agua", 11, 1)
    s.put("caixa_papelao", 10, 3)
    s.put("decal_papeis", 6, 3)
    # sala do gerente
    s.put("quadro_avisos_x", 14, 0)
    s.put("arquivo_aberto_x", 19, 0)
    s.put("arquivo_x", 20, 0)
    s.put("cofre_x", 21, 0)
    s.put("cadeira_escritorio_x", 15, 1)
    s.put("mesa_escritorio_x", 15, 2)
    s.put("radio_comunicacao_x", 16, 2)
    s.put("decal_papeis", 18, 3)
    # salão: geladeiras, cigarros e balcão no fundo; café e revistas na vitrine; gôndolas
    s.put("geladeira_bebidas_x", 9, J)
    s.put("geladeira_bebidas_aberta_x", 11, J)
    s.put("prateleira_cigarros_x", 13, J)
    for i in range(13, 17):
        s.put("balcao_loja_x", i, 9)
    s.put("balcao_loja_ponta_x", 17, 9)
    s.put("caixa_loja", 14, 9)
    s.put("expositor_balas", 16, 9)
    s.put("estacao_cafe_y", 0, 7)
    s.put("revisteiro_y", 0, 14)
    s.put("gondola_x", 3, 11)
    s.put("gondola_saqueada_x", 3, 14)
    s.put("gondola_saqueada_x", 9, 11)
    s.put("gondola_tombada_x", 13, 12)
    s.put("gondola_y", 19, 11)
    s.put("cesta_compras", 7, 9)
    for nome, i, j in (("decal_mercadoria", 7, 12), ("decal_mercadoria_b", 16, 14), ("decal_mercadoria_b", 2, 9),
                       ("decal_sangue", 8, 7), ("decal_sujeira", 4, 12), ("decal_cacos", 1, 8),
                       ("decal_papeis", 18, 10)):
        s.put(nome, i, j)
    s.actor(9.5, 14.0)
    s.actor(10.6, 7.9, _ferido_img(repo))  # homem ferido sentado no fundo, diante das geladeiras (idle_s)
    return s


# --- prévias do bairro (T-094) ---

def _casa(s, estilo, i0, j0, w, d, frente=None, lado=None, fundos=None, oitao_frente=False, chamine=True):
    """Casa na prévia: paredes de fora nas 4 bordas (frente = linha j0 + d, lado = coluna i0 + w),
    canto, telhado (ou laje) e chaminé. frente/lado/fundos: {célula: tipo}."""
    cfg = CASAS[estilo]
    frente, lado, fundos = frente or {}, lado or {}, fundos or {}
    s.ground("chao_entrada", i0, j0, i0 + w, j0 + d)
    for i in range(i0, i0 + w):
        s.put(f"parede_{estilo}_ext_{fundos.get(i, 'lisa')}_x", i, j0)
        s.put(f"parede_{estilo}_ext_{frente.get(i, 'lisa')}_x", i, j0 + d)
    for j in range(j0, j0 + d):
        s.put(f"parede_{estilo}_ext_lisa_y", i0, j)
        s.put(f"parede_{estilo}_ext_{lado.get(j, 'lisa')}_y", i0 + w, j)
    s.put(f"canto_{estilo}_ext", i0 + w, j0 + d)
    if cfg["telha"] == "laje":
        for i in range(i0, i0 + w):
            for j in range(j0, j0 + d):
                s.put(f"telhado_{estilo}_b" if rnd(i, j, 1200) < 0.12 else f"telhado_{estilo}", i, j)
    elif oitao_frente:
        assert w == cfg["fundo"], (estilo, w)
        for j in range(j0, j0 + d):
            s.put(f"telhado_{estilo}{'_b' if rnd(i0, j, 1201) < 0.4 else ''}_y", i0, j)
    else:
        assert d == cfg["fundo"], (estilo, d)
        for i in range(i0, i0 + w):
            s.put(f"telhado_{estilo}{'_b' if rnd(i, j0, 1201) < 0.4 else ''}_x", i, j0)
        if chamine and cfg.get("chamine"):
            s.put(f"chamine_{estilo}", i0 + w, j0 + d // 2)


def _varanda(s, i0, i1, j, colunas=(), madeira=False, metal=False, guarda=()):
    s.ground("chao_deck_x", i0, j, i1, j + 3)
    cob = "varanda_cobertura_metal_x" if metal else "varanda_cobertura_x"
    for i in range(i0, i1):
        s.put(cob, i, j)
    for i in colunas:
        s.put("varanda_coluna_madeira" if madeira else "varanda_coluna", i, j + 2)
    for i in guarda:
        s.put("varanda_guarda_corpo_madeira_x" if madeira else "varanda_guarda_corpo_x", i, j + 2)


def _rua_x(s, W, j0, seed):
    """Rua ao longo de x: calçada (j0..j0+2, meio-fio), pista (j0+3..j0+11), calçada de baixo."""
    s.ground(["chao_calcada", "chao_calcada_b"], 0, j0, W, j0 + 2, seed, (0.75, 0.25))
    s.ground("chao_calcada_meiofio_x", 0, j0 + 2, W, j0 + 3)
    asf = ["chao_asfalto_a", "chao_asfalto_b", "chao_asfalto_c", "chao_asfalto_e", "chao_asfalto_bueiro"]
    s.ground(asf, 0, j0 + 3, W, j0 + 11, seed + 1, (0.84, 0.06, 0.05, 0.03, 0.02))
    s.ground("chao_asfalto_faixa_trac_x", 0, j0 + 7, W, j0 + 8)
    s.ground(["chao_calcada", "chao_calcada_b"], 0, j0 + 11, W, j0 + 13, seed + 2, (0.75, 0.25))


def scene_bairro(manifest, imgs, repo):
    """Rua do bairro: casa azul (varanda), sobrado de tijolo (garagem, mureta), sobrado branco
    (oitão na frente, cerca viva), chalé (chaminé de pedra); cercas, correio, viatura aberta."""
    s = Scene(manifest, imgs, repo)
    W, H = 66, 44
    s.ground(["chao_gramado", "chao_gramado", "chao_gramado_b"], 0, 0, W, 28, 1201)
    _rua_x(s, W, 28, 1202)
    s.ground(["chao_gramado", "chao_gramado_b", "chao_grama_b"], 0, 41, W, H, 1203)
    s.ground("chao_faixa_pedestre_x", 60, 31, 64, 39)
    # casa azul: i 2..12, j 10..18, varanda na frente
    _casa(s, "casa_azul", 2, 10, 10, 8, frente={4: "janela", 6: "porta", 9: "janela", 10: "janela"},
          lado={12: "janela", 15: "janela_quebrada"})
    _varanda(s, 3, 11, 18, colunas=(3, 7, 10), guarda=(3, 4, 8, 9, 10))
    s.put("cadeira_balanco_x", 8, 18)
    s.ground("chao_caminho", 6, 21, 7, 26)
    for i in range(0, 14, 2):
        if i == 6:
            s.put("cerca_madeira_portao_aberto_x", 6, 26)
            continue
        s.put("cerca_madeira_x", i, 26)
    s.put("cerca_madeira_fim_x", 14, 26)
    s.put("caixa_correio_x", 9, 27)
    s.put("decal_brinquedos", 9, 21)
    s.put("decal_bicicleta_infantil", 3, 23)
    # sobrado de tijolo: i 18..30, j 10..18, garagem i 25..28
    _casa(s, "casa_tijolo", 18, 10, 12, 8, frente={19: "janela", 21: "porta", 23: "janela", 25: "garagem", 26: "garagem",
                                                     27: "garagem", 28: "janela"}, lado={12: "janela", 15: "janela"})
    s.ground(["chao_entrada", "chao_entrada_b"], 25, 18, 29, 28, 1204, (0.7, 0.3))
    s.ground("chao_caminho", 21, 19, 22, 26)
    s.put("carro_d_y", 25, 19)
    for i in (16, 23):
        s.put("muro_baixo_x", i, 26)
    s.put("portao_ferro_aberto_x", 20, 26)
    s.put("muro_baixo_x", 18, 26)
    for i in (16, 20, 25):
        s.put("muro_pilar", i, 26)
    s.put("caixa_correio_tijolo_x", 30, 26)
    s.put("lixeira_rodas_verde", 29, 21)
    s.put("lixeira_rodas_azul", 29, 23)
    s.put("canteiro_x", 18, 20)
    # sobrado branco: i 36..45 (oitão na frente), j 9..18
    _casa(s, "casa_branca", 36, 9, 9, 9, frente={37: "janela", 39: "porta", 41: "janela", 43: "janela"},
          lado={11: "janela", 14: "janela", 16: "porta_fundos"}, oitao_frente=True)
    _varanda(s, 38, 41, 18, colunas=(38, 40))
    s.ground("chao_caminho", 39, 21, 40, 26)
    for i in range(34, 47, 2):
        if i in (38,):
            continue
        s.put("cerca_viva_falha_x" if i == 44 else "cerca_viva_x", i, 26)
    s.put("caixa_correio_casinha_x", 41, 27)
    s.put("vasos_flores_x", 41, 19)
    s.put("vaso_planta_ext", 37, 20)
    # chalé: i 52..60, j 10..18
    _casa(s, "casa_chale", 52, 10, 8, 8, frente={53: "janela", 55: "porta", 58: "tabuas"}, lado={13: "janela"})
    s.ground("chao_caminho", 55, 19, 56, 26)
    for j in range(8, 26, 2):
        s.put("cerca_ripas_y", 33, j)
        s.put("cerca_ripas_y", 49, j)
        s.put("cerca_ripas_y", 15, j)
    s.put("cerca_ripas_fim_y", 15, 26)
    s.put("cerca_ripas_fim_y", 33, 26)
    s.put("cerca_ripas_fim_y", 49, 26)
    s.put("churrasqueira", 63, 20)
    s.put("cadeira_jardim_x", 61, 22)
    s.put("cadeira_jardim_tombada_x", 63, 23)
    s.put("caixa_correio_aberta_x", 57, 27)
    # rua: árvores, postes, hidrante, placas, viatura, carros, barricada
    for i in (4, 30, 48):
        s.put("arvore_c" if i != 30 else "arvore_d", i, 28)
    for i in (12, 36, 58):
        s.put("poste_rua_x", i, 28)
    s.put("hidrante", 33, 29)
    s.put("placa_rua_moinho_x", 62, 28)
    s.put("placa_evacuacao_x", 44, 39)
    s.put("carro_policia_aberto_x", 22, 30)
    s.put("carro_h_x", 4, 34)
    s.put("carro_a_y", 50, 31)
    s.put("barreira_plastico_tombada_x", 38, 34)
    s.put("cavalete_policia_x", 40, 31)
    s.put("cone", 33, 34)
    for nome, i, j in (("decal_roupas", 14, 35), ("decal_papeis", 31, 32), ("decal_lixo_a", 54, 39),
                       ("decal_folhas", 45, 29), ("decal_rachadura_a", 8, 31)):
        s.put(nome, i, j)
    s.put("mala_tombada", 16, 36)
    for k, (i, j) in enumerate(((1, 2), (14, 3), (32, 2), (48, 1), (63, 4), (6, 42), (30, 42), (54, 42))):
        s.put(("arvore_a", "pinheiro_b", "arvore_c")[k % 3], i, j)
    for k, (i, j) in enumerate(((1, 20), (13, 19), (31, 19), (35, 20), (47, 19), (51, 21), (61, 18))):
        s.put(("arbusto_jardim", "arbusto_a", "arbusto_b")[k % 3], i, j)
    s.actor(29.5, 34.5)
    return s


def scene_quintais(manifest, imgs, repo):
    """Fundos de três casas (reboco, bangalô verde com oitão, sobrado velho barricado) vistos
    da câmera, com a rua atrás: varal, balanço, escorregador, piscina, galpões, casinha de
    cachorro, churrasqueira de tijolo, mesa de jardim, galões, mudança."""
    s = Scene(manifest, imgs, repo)
    W, H = 62, 40
    _rua_x(s, W, 0, 1210)
    s.ground(["chao_gramado", "chao_gramado_b", "chao_grama_b", "chao_grama_c"], 0, 13, W, H, 1211, (0.45, 0.3, 0.15, 0.1))
    # casa de reboco: i 2..14, j 14..22 (fundos para a câmera)
    _casa(s, "casa_reboco", 2, 14, 12, 8, fundos={4: "porta", 7: "garagem", 8: "garagem", 9: "garagem"},
          frente={3: "janela", 5: "porta_fundos", 10: "janela", 12: "janela"}, lado={16: "janela", 19: "janela"})
    s.put("mesa_jardim", 4, 25)
    s.put("cadeira_jardim_x", 3, 28)
    s.put("cadeira_jardim_y", 7, 26)
    s.put("piscina_inflavel", 8, 26)
    s.put("churrasqueira_tijolo_x", 11, 23)
    s.put("galpao_metal_x", 2, 31)
    s.put("decal_brinquedos", 11, 31)
    # bangalô verde: i 22..29 (oitão para a câmera), j 14..23
    _casa(s, "casa_verde", 22, 14, 7, 9, frente={23: "janela", 25: "porta_fundos", 27: "janela"}, lado={17: "janela"},
          oitao_frente=True)
    s.put("varal_uniforme_x", 21, 28)
    s.put("casinha_cachorro_x", 27, 26)
    s.put("galpao_x", 24, 32)
    s.put("lixeira_rodas_cinza", 29, 24)
    s.put("lixeira_rodas_tombada_x", 30, 26)
    s.put("cortador_grama_x", 21, 35)
    s.put("canteiro_y", 20, 24)
    # sobrado velho (barricado): i 38..48, j 14..22
    _casa(s, "casa_velha", 38, 14, 10, 8, frente={39: "tabuas", 41: "porta_tabuas", 44: "tabuas", 46: "janela_quebrada"},
          lado={16: "tabuas", 19: "tabuas"}, fundos={42: "porta_aberta"})
    s.put("varal_x", 39, 27)
    s.put("balanco_x", 41, 31)
    s.put("escorregador_x", 50, 25)
    s.put("caixa_areia", 50, 31)
    s.put("decal_bicicleta", 46, 25)
    s.put("galoes_agua_x", 48, 23)
    s.put("caixas_pilha", 36, 24)
    s.put("caixa_papelao", 37, 26)
    # cercas entre os quintais
    for j in range(13, 38, 2):
        s.put("cerca_ripas_y", 17, j)
        s.put("cerca_madeira_y", 34, j) if j != 29 else s.put("cerca_madeira_quebrada_y", 34, j)
    for i in range(0, 17, 2):
        s.put("cerca_ripas_portao_x" if i == 8 else "cerca_ripas_x", i, 38)
    for i in range(18, 34, 2):
        s.put("cerca_viva_x" if i != 26 else "cerca_viva_falha_x", i, 38)
    for i in range(35, 58, 2):
        s.put("cerca_madeira_portao_x" if i == 45 else "cerca_madeira_x", i, 38)
    s.put("cerca_madeira_fim_x", 57, 38)
    for k, (i, j) in enumerate(((15, 25), (32, 34), (56, 20), (58, 33), (1, 36))):
        s.put(("arvore_c", "arvore_a", "pinheiro_b")[k % 3], i, j)
    for k, (i, j) in enumerate(((14, 33), (31, 22), (55, 27), (36, 34))):
        s.put(("arbusto_jardim", "arbusto_b")[k % 2], i, j)
    s.actor(44.5, 27.5)
    return s


def scene_igreja(manifest, imgs, repo):
    """Igreja por fora: nave de pedra com oitão na frente, porta dupla aberta com rosácea e luz de
    velas, vitrais e contrafortes na lateral, torre sineira, adro, gradil, quadro, bancos, lampiões."""
    s = Scene(manifest, imgs, repo)
    W, H = 50, 50
    i0, w, j0, d = 16, IGREJA_FUNDO, 4, 18
    s.ground(["chao_grama", "chao_grama_b", "chao_grama_c"], 0, 0, W, H, 1220, (0.55, 0.3, 0.15))
    s.ground(["chao_adro", "chao_adro_b"], 8, j0 + d, 34, j0 + d + 7, 1221, (0.7, 0.3))
    s.ground(["chao_adro", "chao_adro_b"], 19, j0 + d + 7, 24, j0 + d + 9, 1222, (0.7, 0.3))
    _rua_x(s, W, j0 + d + 9, 1223)
    s.ground("chao_calcada", i0, j0, i0 + w, j0 + d)
    for i in range(i0, i0 + w):
        s.put("parede_igreja_ext_lisa_x", i, j0)
        t = {i0 + 4: "porta_dupla_aberta_esq", i0 + 5: "porta_dupla_aberta_dir", i0 + 1: "janela", i0 + 8: "janela"}.get(i, "lisa")
        s.put(f"parede_igreja_ext_{t}_x", i, j0 + d)
    for j in range(j0, j0 + d):
        s.put("parede_igreja_ext_lisa_y", i0, j)
        k = j - j0
        t = "contraforte" if k % 3 == 0 else ("janela" if k % 3 == 1 else "lisa")
        if j == j0 + 7:
            t = "janela_quebrada"
        if j == j0 + 13:
            t = "tabuas"
        if j == j0 + 5:
            t = "porta"
        s.put(f"parede_igreja_ext_{t}_y", i0 + w, j)
    s.put("canto_igreja_ext", i0 + w, j0 + d)
    for j in range(j0, j0 + d):
        s.put("telhado_igreja_y", i0, j)
    s.put("torre_igreja", i0 - 3, j0 + d - 3)
    s.put("placa_igreja_x", 9, j0 + d + 5)
    for i in (11, 27):
        s.put("banco_adro_x", i, j0 + d + 2)
    for i in (12, 30):
        s.put("poste_lampiao", i, j0 + d + 6)
    for i in range(8, 34, 2):
        if 19 <= i < 23:
            continue
        s.put("grade_ferro_x", i, j0 + d + 7)
    s.put("portao_ferro_aberto_x", 19, j0 + d + 7)
    s.put("grade_ferro_x", 34, j0 + d + 7)
    s.put("placa_rua_igreja_x", 36, j0 + d + 8)
    s.put("placa_agua_x", 3, j0 + d + 6)
    s.put("bilhete", 21, j0 + d + 1)
    for nome, i, j in (("decal_folhas", 24, j0 + d + 3), ("decal_galhos", 30, j0 + d + 9), ("decal_lixo_a", 6, j0 + d + 13)):
        s.put(nome, i, j)
    s.put("carro_e_x", 26, j0 + d + 13)
    for k, (i, j) in enumerate(((4, 3), (8, 12), (33, 4), (38, 14), (42, 6), (5, 18), (40, 22))):
        s.put(("pinheiro_a", "arvore_c", "pinheiro_b", "arvore_d")[k % 4], i, j)
    for k, (i, j) in enumerate(((13, 21), (29, 21), (35, 25), (7, 25))):
        s.put(("arbusto_jardim", "arbusto_a")[k % 2], i, j)
    s.actor(21.5, j0 + d + 3.5)
    return s


def folha_bairro(manifest, imgs):
    m = dict(manifest)
    m["pecas"] = [p for p in manifest["pecas"] if p.get("tarefa") == "T-094"]
    return sheet(m, imgs)


def folha_posto(manifest, imgs):
    m = dict(manifest)
    m["pecas"] = [p for p in manifest["pecas"] if p.get("tarefa") == "T-084"]
    return sheet(m, imgs)


def folha_interiores(manifest, imgs):
    m = dict(manifest)
    m["pecas"] = [p for p in manifest["pecas"] if p.get("tarefa") == "T-078"]
    return sheet(m, imgs)


def folha_floresta(manifest, imgs):
    m = dict(manifest)
    m["pecas"] = [p for p in manifest["pecas"] if p.get("tarefa") == "T-070"]
    return sheet(m, imgs)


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


# --------------------------------------------------------------------------------------
# Centro (T-133; decisões 67, 72, 73, 74). Praça do Relógio (relógio parado às 4h10, chafariz,
# canteiros, bancos, ponto e ônibus de evacuação), fachadas dos 5 estabelecimentos (Restaurante
# Lareira, Lanchonete do Relógio, Padaria Aurora, Mercearia da Praça, Ferragens Kell), rua do
# centro (calçada larga, paralelepípedo, semáforo apagado, banca, sacos de lixo, vitrines
# quebradas), interiores das lojas e a faca de cozinha (item). Só de dia (decisão 72). Mesmo
# gerador, formato e escala; paleta sem cores novas; sem vermelho.
# --------------------------------------------------------------------------------------

CENTRO_FAIXA = (60, 78)  # faixa do letreiro (z), acima das vitrines e da porta
CENTRO_PISO2 = 80  # piso do 2º andar dos sobrados comerciais
CENTRO_H1 = 96  # loja térrea (platibanda)
CENTRO_H2 = 160  # sobrado comercial
Z_VIT = (9, 53)  # vidro das vitrines (z)
Z_VITRINE_PAD = 30  # tampo da vitrine da padaria
RELOGIO_HORA = (4, 10)  # relógio parado às 4h10 (decisão 73)
TEXTO_EMBARQUE = "PONTO DE EMBARQUE|ÔNIBUS"  # placas.embarque (centro_pt_BR.json)
TEXTO_DELEGACIA = "DELEGACIA|AVENIDA CENTRAL"  # placas.delegacia_rota
PLACAS_CENTRO = (("rua_mercado", "RUA DO MERCADO"), ("avenida_central", "AVENIDA CENTRAL"),
                 ("rua_pedras", "RUA DAS PEDRAS"), ("travessa_correio", "TRAVESSA DO CORREIO"),
                 ("praca_relogio", "PRAÇA DO RELÓGIO"))


def label_sc(s, L, z, cl, ztop, orient, scale=1):
    """Texto (com acentos) centrado em L = cl, topo das letras em z = ztop, na escala dada."""
    w = text_width(s, scale)
    u = (L - (cl - w / 2)) if orient == "x" else ((cl + w / 2) - L)
    return text_on_pt(s, u, ztop - z, scale)


def linhas_layout(linhas, z0, z1, gap=1):
    """Topos (z) das linhas [(texto, escala)] centradas na faixa z0..z1 (acentos acima, cedilha abaixo)."""
    alt = []
    for t, sc in linhas:
        up = 2 * sc if any(c in ACENTOS and c != "Ç" for c in t) else 0
        dn = 2 * sc if "Ç" in t else 0
        alt.append((up, 5 * sc, dn))
    total = sum(a + b + c for a, b, c in alt) + gap * (len(linhas) - 1)
    z = z1 - (z1 - z0 - total) / 2
    tops = []
    for up, h, dn in alt:
        z -= up
        tops.append(z)
        z -= h + dn + gap
    return tops, total


# --- as 5 fachadas ---

LOJAS = {
    "lareira": dict(altura=CENTRO_H2, clad=clad_tijolo(1501), trim=("creme", 3), caixilho=("marrom", 1),
                    porta=("marrom", 2), porta_madeira=True, placa=("verde", 1), letra=("creme", 3),
                    linhas=(("RESTAURANTE", 1), ("LAREIRA", 2)), n_letreiro=5, toldo=(("verde", 3), ("creme", 3)),
                    vitrine="mesas", nome="Restaurante Lareira",
                    desc="sobrado de tijolo, caixilhos de madeira escura, porta de madeira e vidro"),
    "lanchonete_relogio": dict(altura=CENTRO_H1, clad=tinta(("creme", 3), ("creme", 2), 1502), base=("azul", 1),
                               trim=("azul", 1), caixilho=("conc", 3), porta=("conc", 3), cromo=True,
                               placa=("azul", 0), letra=("ambar", 2), linhas=(("LANCHONETE", 2), ("DO RELÓGIO", 1)),
                               n_letreiro=6, toldo=(("azul", 1), ("branco", 2)), vitrine="balcao",
                               nome="Lanchonete do Relógio",
                               desc="térrea creme, barrado azul e friso cromado, platibanda; letreiro aceso em âmbar"),
    "padaria": dict(altura=CENTRO_H2, clad=tinta(("ambar", 2), ("ambar", 1), 1503, 0.04), trim=("branco", 2),
                    caixilho=("verde", 2), porta=("verde", 2), placa=("creme", 3), letra=("marrom", 1),
                    linhas=(("PADARIA", 2), ("AURORA", 1)), n_letreiro=4, toldo=(("ambar", 1), ("creme", 3)),
                    vitrine="pao", veneziana=("verde", 2), nome="Padaria Aurora",
                    desc="sobrado de reboco amarelo, janelas brancas com venezianas verdes, caixilhos verdes"),
    "mercearia": dict(altura=CENTRO_H1, clad=clad_siding("verde", 2, 3, 4, 1504), trim=("creme", 3),
                      caixilho=("creme", 2), porta=("creme", 2), placa=("creme", 3), letra=("verde", 1),
                      linhas=(("MERCEARIA", 2), ("DA PRAÇA", 1)), n_letreiro=5, toldo=(("marrom", 2), ("creme", 2)),
                      vitrine="latas", nome="Mercearia da Praça",
                      desc="térrea de tábuas verdes, platibanda creme, grade de enrolar"),
    "ferragens": dict(altura=CENTRO_H2, clad=clad_reboco(1505), base=("asf", 2), trim=("asf", 2), caixilho=("asf", 1),
                      porta=("asf", 1), placa=("ambar", 1), letra=("asf", 0), linhas=(("FERRAGENS", 1), ("KELL", 2)),
                      n_letreiro=4, toldo=None, vitrine="ferramentas", verga=True, nome="Ferragens Kell",
                      desc="sobrado de reboco cinza, caixilhos grafite, letreiro âmbar de letras pretas"),
}
LOJA_EXT_TIPOS = ("lisa", "vitrine", "vitrine_quebrada", "vitrine_cartaz", "porta", "porta_aberta", "porta_arrombada",
                  "porta_fundos", "janela", "janela_quebrada", "tabuas", "grade", "grade_fechada")
LOJA_EXT_DESC = {
    "lisa": "lisa", "vitrine": "vitrine (contínua de célula em célula)", "vitrine_quebrada": "vitrine quebrada (buraco, cacos)",
    "vitrine_cartaz": "vitrine com aviso colado por dentro (AVISO)", "porta": "porta da loja (vidro, bandeira em cima)",
    "porta_aberta": "porta aberta (folha para dentro)", "porta_arrombada": "porta arrombada (vidro estourado, batente lascado)",
    "porta_fundos": "porta de serviço (chapa)", "janela": "janela", "janela_quebrada": "janela quebrada",
    "tabuas": "vitrine tapada com tábuas", "grade": "grade de enrolar meio baixada sobre a vitrine",
    "grade_fechada": "grade de enrolar fechada"}


def _cx(cfg, d=0):
    r, l = cfg["caixilho"]
    return (r, max(0, min(l + d, len(RAMPS[r]) - 1)))


def vitrine_fundo(kind, L, z, seed):
    """O que se vê pela vitrine de dia, de fora (interior escuro): silhuetas e mercadoria."""
    i, zi = int(L), int(z)
    if kind == "mesas":
        if 17 <= z < 20 and 2 <= L < 14:
            return ("creme", 1) if z >= 19 else ("creme", 0)  # toalha
        if 9 <= z < 17 and (3 <= L < 4 or 12 <= L < 13):
            return ("creme", 0)
        if 20 <= z < 27 and 6 <= L < 7:
            return ("marrom", 0)  # encosto
    elif kind == "balcao":
        if z < 22 and L >= 5:
            return ("conc", 2) if 20 <= z else (("azul", 0) if z < 18 else ("conc", 3))
        if 22 <= z < 27 and 7 <= L < 10:
            return ("vidro", 2) if z >= 25 else ("conc", 1)  # cúpula de tortas
    elif kind == "pao":
        for zs in (14, 26, 38):
            if zs <= z < zs + 1:
                return ("marrom", 2)  # prateleira vazia
            if zs + 1 <= z < zs + 3 and rnd(i // 4, zs, seed) < 0.15 and i % 4 != 0:
                return ("ambar", 0)  # resto de pão
        if z < 14 and 2 <= L < 14:
            return ("marrom", 1) if zi % 3 else ("marrom", 0)  # cesto
    elif kind == "latas":
        for zs in (13, 25, 37):
            if zs <= z < zs + 1:
                return ("conc", 2)
            if zs + 1 <= z < zs + 6 and rnd(i // 2, zs, seed) < 0.22:
                return [("ambar", 1), ("azul", 1), ("verde", 3), ("creme", 2)][int(rnd(i // 2, zs, seed + 1) * 4)]
    elif kind == "ferramentas":
        if 30 <= z < 46 and (i % 4 == 1) and rnd(i // 4, seed) < 0.4:
            return ("conc", 1) if z > 38 else ("ambar", 0)  # ferramentas penduradas
        if z < 18 and 3 <= L < 13 and (i // 3) % 2 == 0:
            return ("azul", 1) if z >= 16 else ("conc", 1)  # latas de tinta
    return None


def vitrine_vidro(L, z, kind, seed, quebrada=False):
    """Vidro da vitrine visto de fora, de dia: reflexo do céu nublado em faixas e o interior escuro."""
    z0, z1 = Z_VIT
    if quebrada:
        cx, cz = 8 + (seed % 3) - 1, 30
        d = math.hypot((L - cx) * 1.6, z - cz) + (rnd(int(L), int(z), seed + 41) - 0.5) * 8
        if d < 12:
            c = vitrine_fundo(kind, L, z, seed)
            return c or (("escuro", 0) if rnd(int(L), int(z), seed + 42) > 0.1 else ("asf", 0))
        if d < 13.5:
            return ("vidro", 2)
        ang = math.atan2(z - cz, L - cx)
        if abs((ang * 6) % 1.0 - 0.5) < 0.07 and d < 26:
            return ("vidro", 2)  # trincas radiais
    v = z1 - z
    if (L * 2 + v) % 17 < 2.2:
        return ("vidro", 2)  # reflexo
    if v < 6 and rnd(int(L), int(z), seed + 43) < 0.5:
        return ("vidro", 2) if v < 3 else ("vidro", 1)  # céu refletido no alto
    c = vitrine_fundo(kind, L, z, seed)
    if c:
        return (c[0], max(0, c[1] - 1)) if c[0] != "escuro" else c
    return ("vidro", 1) if z > z0 + 30 else ("vidro", 0)


def loja_porta(L, z, cfg, tipo, orient):
    """Porta da loja (L 2..14): batente no caixilho; vidro; bandeira acima; aberta/arrombada."""
    H = DOOR_H
    if not (2 <= L < 14 and z < CENTRO_FAIXA[0]):
        return None
    if L < 3 or L >= 13 or H <= z < H + 1 or z >= CENTRO_FAIXA[0] - 1:
        if tipo == "porta_arrombada" and L >= 12.4 and 24 <= z < 36:
            return ("creme", 2) if int(z) % 3 else ("marrom", 3)  # batente lascado (madeira crua)
        return _cx(cfg)
    if z >= H + 1:  # bandeira de vidro
        return ("vidro", 2) if (L + z) % 6 < 1.4 else ("vidro", 1)
    if tipo == "porta_aberta":
        if L < 4.6:
            return _cx(cfg, -1) if z < 8 or L < 3.6 else ("vidro", 1)  # folha aberta para dentro
        return ("escuro", 0) if rnd(int(L), int(z), 1510) > 0.05 else ("asf", 0)
    if tipo == "porta_fundos":
        if 26 <= z < 28 and 9 <= L < 12:
            return ("conc", 4)
        return ("conc", 2) if rnd(int(L), int(z), 1511) > 0.08 else ("conc", 1)
    madeira = cfg.get("porta_madeira")
    if madeira and z < 26:  # meia porta de madeira almofadada
        if int(z) in (4, 24) or int(L) in (4, 11):
            return (cfg["porta"][0], max(0, cfg["porta"][1] - 1))
        return cfg["porta"]
    if z < 5:
        return _cx(cfg)  # chapa de baixo
    if 9 <= L < 12 and 27 <= z < 29:
        return ("conc", 4) if not madeira else ("ambar", 2)  # barra / maçaneta
    if tipo == "porta_arrombada":
        cx, cz = 8, 34
        d = math.hypot(L - cx, (z - cz) * 0.7) + (rnd(int(L), int(z), 1512) - 0.5) * 5
        if d < 7.5:
            return ("escuro", 0)
        if abs((math.atan2(z - cz, L - cx) * 5) % 1.0 - 0.5) < 0.09 and d < 16:
            return ("vidro", 2)
    if 5 <= L < 11 and 40 <= z < 45 and tipo == "porta":  # plaquinha pendurada (sem texto)
        if L < 5.5 or L >= 10.5 or z < 40.5 or z >= 44.5:
            return ("asf", 1)
        return ("asf", 2) if int(z) == 42 and 6 <= L < 10 else ("branco", 2)
    v = H - z
    if (L * 2 + v) % 15 < 1.8:
        return ("vidro", 2)
    return ("vidro", 1) if z > 34 else ("vidro", 0)


def loja_cartaz(L, z, orient):
    """Aviso de papel colado na vitrine (texto AVISO legível, linhas de texto miúdo)."""
    if not (3 <= L < 13 and 22 <= z < 46):
        return None
    if L < 3.5 or L >= 12.5 or z < 22.5 or z >= 45.5:
        return ("creme", 2)
    if label_sc("AVISO", L, z, 8, 43, orient):
        return ("asf", 0)
    if 25 <= z < 36 and int(z) % 2 == 0 and 4 <= L < 12 and rnd(int(L), int(z), 1513) < 0.7:
        return ("asf", 3)
    if 23 <= z < 25 and 8 <= L < 12:
        return ("asf", 2)  # assinatura
    return ("branco", 2) if rnd(int(L), int(z), 1514) > 0.05 else ("creme", 3)


def grade_enrolar(L, z, z_baixo):
    """Grade de enrolar (chapa ondulada) de cima até z_baixo, caixa em cima."""
    if z >= CENTRO_FAIXA[0] - 4:
        return ("asf", 2) if z >= CENTRO_FAIXA[0] - 1 else ("asf", 3)  # caixa da grade
    if z >= z_baixo:
        if z < z_baixo + 2:
            return ("conc", 1)  # barra de baixo
        if int(z) % 2 == 0:
            return ("conc", 1)
        return ("conc", 2) if rnd(int(L), int(z), 1515) > 0.12 else ("terra", 2)  # ferrugem
    return None


def wall_centro_ext(loja, tipo, o="x"):
    cfg = LOJAS[loja]
    H = cfg["altura"]
    clad = cfg["clad"]
    dois = H > CENTRO_H1
    f0, f1 = CENTRO_FAIXA
    win_cfg = dict(trim=cfg["trim"], veneziana=cfg.get("veneziana"), verga=cfg.get("verga"))

    def m(k, L, A, z):
        if k != "side":
            return _trim(cfg, 1) if k == "top" else _trim(cfg)
        i, zi = int(L), int(z)
        # cornija do topo
        if z >= H - 6:
            if z >= H - 2:
                return _trim(cfg, 1) if cfg["trim"][1] < 2 else _trim(cfg)
            if H - 5 <= z < H - 3 and i % 4 == 1:
                return _trim(cfg, -1)  # dentículos
            return _trim(cfg)
        # faixa do letreiro e frisos
        if f0 - 1 <= z < f1 + 2:
            if z < f0 or z >= f1:
                return _trim(cfg, -1) if (z < f0 - 0.5 or z >= f1 + 1) else _trim(cfg)
            return _trim(cfg) if rnd(i, zi, 1516) > 0.04 else _trim(cfg, -1)
        if z >= f1 + 2:  # andar de cima ou platibanda
            if dois:
                t = {"lisa": "lisa", "tabuas": "tabuas", "janela_quebrada": "janela_quebrada"}.get(tipo, "janela")
                if t != "lisa":
                    c = house_window(L, z, CENTRO_PISO2 + 22, CENTRO_PISO2 + 54, win_cfg, t, seed=len(loja))
                    if c:
                        return c
            elif cfg.get("cromo") and f1 + 6 <= z < f1 + 8:
                return ("conc", 4) if z >= f1 + 7 else ("conc", 3)
            return clad(L, z)
        # térreo
        base = cfg.get("base", ("conc", 1))
        c = None
        if tipo in ("vitrine", "vitrine_quebrada", "vitrine_cartaz", "grade", "grade_fechada", "tabuas"):
            if tipo == "grade_fechada" or tipo == "grade":
                c = grade_enrolar(L, z, 6 if tipo == "grade_fechada" else 34)
            if c is None and tipo == "tabuas" and 1 <= L and 6 <= z < Z_VIT[1] + 2:
                c = house_window(L, z, Z_VIT[0], Z_VIT[1], dict(trim=cfg["caixilho"]), "tabuas", seed=i)
                if c is None:
                    c = _cx(cfg)
            if c is None:
                if z < Z_VIT[0] - 1:
                    c = base if rnd(i, zi, 1517) > 0.1 else (base[0], max(0, base[1] - 1))  # rodapé da vitrine
                elif L < 1 or z < Z_VIT[0] or Z_VIT[1] <= z < Z_VIT[1] + 1.5 or z >= f0 - 2:
                    c = _cx(cfg)  # caixilho (montante em L 0, contínuo)
                elif z >= Z_VIT[1] + 1.5:
                    c = ("vidro", 2) if (L + z) % 7 < 1.5 else ("vidro", 1)  # bandeira
                else:
                    if tipo == "vitrine_cartaz":
                        c = loja_cartaz(L, z, o)
                    if c is None:
                        c = vitrine_vidro(L, z, cfg["vitrine"], len(loja) * 7 + i, tipo == "vitrine_quebrada")
        elif tipo.startswith("porta"):
            c = loja_porta(L, z, cfg, tipo, o)
            if c is None and (L < 2 or L >= 14):
                c = _trim(cfg) if (L < 1 or L >= 15) else _trim(cfg, -1)  # pilastras
        elif tipo in ("janela", "janela_quebrada"):
            c = house_window(L, z, 22, 52, win_cfg, tipo, seed=i + 3)
        if c:
            return c
        if z < 6:
            return base if rnd(i, zi, 1518) > 0.15 else (base[0], max(0, base[1] - 1))
        if z < 14 and rnd(i, zi, 1519) < (14 - z) / 30:
            return ("asf", 3) if rnd(i, zi, 1520) < 0.5 else ("creme", 1)  # respingo
        return clad(L, z)
    return m


def centro_wall_boxes(loja, tipo, o):
    # sem degrau para fora (+A): a caixa fica na espessura da parede e não briga com toldo e letreiro na ordem
    return [Box(0, 0, 0, CELL, WALL_T, LOJAS[loja]["altura"], wall_centro_ext(loja, tipo, o))]


def centro_corner_boxes(loja):
    cfg = LOJAS[loja]
    face = wall_centro_ext(loja, "lisa")

    def m(k, L, A, z):
        if k == "top":
            return face("top", L, A, z)
        u = (L if k == "side" else A)
        c = face("side", u + 6, A, z)
        if z >= cfg["altura"] - 6 or CENTRO_FAIXA[0] - 1 <= z < CENTRO_FAIXA[1] + 2 or z < 6:
            return c
        if loja in ("lareira",):
            return c  # tijolo nos cunhais
        return _trim(cfg, 1) if u < 1.5 else _trim(cfg)  # cunhal
    return [Box(0, 0, 0, WALL_T, WALL_T, cfg["altura"], m)]


def letreiro_centro_boxes(loja, orient):
    """Letreiro de placa na faixa (n células, na frente da parede): nome em pt-BR, 2 linhas."""
    cfg = LOJAS[loja]
    n = cfg["n_letreiro"] * CELL
    f0, f1 = CENTRO_FAIXA
    tops, _ = linhas_layout(cfg["linhas"], f0, f1)
    aceso = loja == "lanchonete_relogio"
    relogio_l = 7  # mostrador à esquerda (só a lanchonete)

    def board(k, L, A, z):
        u = L if orient == "x" else n - L
        if k != "side":
            return (cfg["placa"][0], max(0, cfg["placa"][1] - 1)) if k == "end" else cfg["placa"]
        if u < 2 or u >= n - 2 or z < f0 + 0.6 or z >= f1 - 0.6:
            return _cx(cfg, 1) if not aceso else ("conc", 4)  # moldura
        cl = n / 2 + (5 if aceso else 0)
        for (t, sc), zt in zip(cfg["linhas"], tops):
            if label_sc(t, L, z, cl if orient == "x" else n - cl, zt, orient, sc):
                return cfg["letra"] if (not aceso or rnd(int(L), int(z), 1521) > 0.08) else ("ambar", 1)
        if aceso:
            d = math.hypot(u - relogio_l, z - (f0 + f1) / 2)
            if d < 6.5:
                return relogio_face(u - relogio_l, z - (f0 + f1) / 2, 6.5)
        return cfg["placa"] if rnd(int(L), int(z), 1522) > 0.05 else (cfg["placa"][0], max(0, cfg["placa"][1] - 1))
    return [Box(1, WALL_T, f0, n - 1, WALL_T + 1.5, f1, board)]


def relogio_face(u, v, R):
    """Mostrador (u à direita, v para cima, raio R) com os ponteiros parados às 4h10."""
    d = math.hypot(u, v)
    if d >= R - 1:
        return ("asf", 1) if d < R - 0.4 else ("conc", 4)  # aro
    h, mi = RELOGIO_HORA
    for ang, ln in ((math.radians((h + mi / 60) * 30), R * 0.5), (math.radians(mi * 6), R * 0.78)):
        tx, ty = math.sin(ang) * ln, math.cos(ang) * ln
        if seg_dist(u, v, 0, 0, tx, ty) < 0.62:
            return ("escuro", 0)
    if d < 0.9:
        return ("escuro", 0)
    for q in range(12):  # marcas das horas
        a = math.radians(q * 30)
        if math.hypot(u - math.sin(a) * (R - 2), v - math.cos(a) * (R - 2)) < (0.7 if q % 3 else 0.9):
            return ("asf", 2)
    return ("branco", 2) if d < R * 0.7 else ("creme", 3)


def toldo_boxes(loja, rasgado=False):
    """Toldo listrado (1 célula, sai da parede para +A até a célula da frente), sanefa recortada."""
    c1, c2 = LOJAS[loja]["toldo"]
    zt, zf, prof = 58, 48, 22  # alto junto da parede (abaixo do letreiro), baixo na frente, quanto sai (px)
    b = []

    def lona(k, L, A, z):
        if rasgado:
            if (L - 10) ** 2 + ((A - 16) * 0.8) ** 2 < 10 + 6 * rnd(int(L), int(A), 1523):
                return None  # rasgo
        c = c1 if int(L) % 8 < 4 else c2
        if k == "top":
            return (c[0], min(c[1], len(RAMPS[c[0]]) - 1)) if rnd(int(L), int(A), 1524) > 0.06 else (c[0], max(0, c[1] - 1))
        return (c[0], max(0, c[1] - 1))
    steps = 11
    for s in range(steps):
        a0 = WALL_T + prof * s / steps
        a1 = WALL_T + prof * (s + 1) / steps
        z = zt - (zt - zf) * (s + 0.5) / steps
        b.append(Box(0, a0, z - 1, CELL, a1, z, lona))

    def sanefa(k, L, A, z):
        c = c1 if int(L) % 8 < 4 else c2
        rec = 2.5 - abs((L % 4) - 2)  # recorte em ondas
        if z < zf - 6 + rec * 0.8:
            return None
        if rasgado and 9 <= L < 12 and z < zf - 1:
            return None
        return (c[0], max(0, c[1] - 1)) if z < zf - 4 else c
    b.append(Box(0, WALL_T + prof - 0.8, zf - 6, CELL, WALL_T + prof, zf, sanefa))
    if rasgado:  # pedaço pendurado
        b.append(Box(10, WALL_T + 12, zf - 6, 12, WALL_T + 13, zf + 4, lambda k, L, A, z: (c1[0], max(0, c1[1] - 1))))
    b.append(Box(0, WALL_T, zt - 1, CELL, WALL_T + 1, zt + 1, ("asf", 1)))  # varão
    return b


def telhado_centro_boxes(H, seed, dirty=False):
    mat = roof_flat_boxes(seed, dirty)[0].mat
    return [Box(0, 0, H - 12, CELL, CELL, H - 8, mat)]


# --- chão ---

def floor_calcada_centro(seed, gasta=0.0):
    """Calçada larga de blocos de concreto 8 x 4 em fiadas desencontradas (sem emenda)."""
    def m(k, L, A, z):
        i, j = int(L), int(A)
        row = j // 4
        u = (i + (4 if row % 2 else 0)) % 16
        if j % 4 == 0 or u % 8 == 0:
            return ("conc", 1)
        r = rnd((i + (4 if row % 2 else 0)) // 8, row, seed)
        if gasta and r < gasta * 0.25:
            return ("terra", 2) if rnd(i, j, seed + 1) < 0.6 else ("verde", 3)  # bloco solto, mato
        c = ("conc", 2) if r < 0.55 else (("conc", 3) if r < 0.85 else ("creme", 2))
        if gasta and vnoise(L / 6, A / 6, seed + 2) < gasta:
            c = (c[0], max(0, c[1] - 1))
        return c if rnd(i, j, seed + 3) > 0.06 else (c[0], max(0, c[1] - 1))
    return m


def floor_praca(seed, sujo=0.0):
    """Mosaico de pedrinhas da praça (ondas creme e grafite), período 16: sem emenda."""
    def m(k, L, A, z):
        i, j = int(L), int(A)
        if i % 2 == 0 and j % 2 == 0 and rnd(i, j, seed) < 0.5:
            return ("asf", 2)  # junta entre as pedrinhas
        w = (A + 3 * math.sin(2 * math.pi * L / 16)) % 16
        escuro = w < 4
        c = ("asf", 3) if escuro else ("creme", 2)
        r = rnd(i, j, seed + 1)
        if r < 0.12:
            c = ("asf", 2) if escuro else ("creme", 1)
        if sujo and vnoise(L / 4, A / 4, seed + 2) < sujo:
            return ("terra", 2) if rnd(i, j, seed + 3) < 0.5 else ("marrom", 3)  # terra, folhas
        return c
    return m


def floor_paralelepipedo(seed, mato=0.0):
    """Paralelepípedo de granito 4 x 3 em fiadas desencontradas; mato nas juntas."""
    def m(k, L, A, z):
        i, j = int(L), int(A)
        row = j // 3
        u = i + (2 if row % 2 else 0)
        if j % 3 == 0 or u % 4 == 0:
            if mato and rnd(i, j, seed) < mato:
                return ("verde", 3) if rnd(i, j, seed + 1) < 0.6 else ("verde", 4)
            return ("asf", 1)
        r = rnd(u // 4, row, seed + 2)
        c = [("conc", 1), ("conc", 2), ("asf", 4), ("conc", 1), ("asf", 3)][int(r * 5)]
        if (u % 4 == 1 or j % 3 == 1) and rnd(i, j, seed + 3) < 0.5:
            c = (c[0], min(c[1] + 1, len(RAMPS[c[0]]) - 1))  # quina gasta (brilho)
        return c
    return m


# --- decalques ---

def decal_centro(seed, lx, ly, kind):
    """farinha (com pegadas), cacos (vitrine na calçada), jornais (espalhados)."""
    def m(k, L, A, z):
        i, j = int(L), int(A)
        bx, by = (L / lx - 0.5) * 2, (A / ly - 0.5) * 2
        borda = bx * bx + by * by
        if kind == "farinha":
            n = vnoise(L / 5, A / 5, seed)
            if borda + (0.5 - n) * 0.9 > 0.75:
                return None
            for q in range(5):  # pegadas atravessando
                cx, cy = lx * (0.15 + 0.18 * q), ly * (0.3 + 0.2 * (q % 2))
                if ((L - cx) / 2.2) ** 2 + ((A - cy) / 1.3) ** 2 < 1:
                    return ("creme", 1) if rnd(i, j, seed + q) < 0.7 else ("conc", 2)
            return ("branco", 2) if rnd(i, j, seed + 9) > 0.15 else ("creme", 3)
        if kind == "cacos":
            if borda > 0.9:
                return None
            r = rnd(i // 2, j // 2, seed)
            if r < 0.2 * (1 - borda):
                return ("vidro", 2) if rnd(i, j, seed + 1) < 0.6 else ("branco", 2)
            if r < 0.24 * (1 - borda) and rnd(i, j, seed + 2) < 0.5:
                return ("vidro", 1)
            return None
        if kind == "jornais":
            for q in range(6):
                cx, cy = lx * rnd(q, seed, 1), ly * rnd(q, seed, 2)
                ang = rnd(q, seed, 3) * math.pi
                ca, sa = math.cos(ang), math.sin(ang)
                u = (L - cx) * ca + (A - cy) * sa
                v = -(L - cx) * sa + (A - cy) * ca
                if abs(u) < 5 and abs(v) < 3.5:
                    if abs(v) < 2.5 and int(u + 10) % 2 == 0 and abs(u) < 4:
                        return ("asf", 3)  # colunas de texto
                    return ("creme", 3) if q % 2 else ("branco", 1)
            return None
        return None
    return m


# --- praça ---

def relogio_praca_boxes():
    """Relógio de rua (2 x 2): base de granito, coluna de ferro, cabeça com 2 mostradores (4h10)."""
    cl = ca = 16
    pedra = clad_pedra(1530, 5)
    b = [Box(4, 4, 0, 28, 28, 4, lambda k, L, A, z: ("conc", 3) if k == "top" else pedra(L if k == "side" else A, z)),
         Box(8, 8, 4, 24, 24, 14, lambda k, L, A, z: ("conc", 3) if k == "top" else pedra(L if k == "side" else A, z + 7))]
    ferro = cyl_mat("verde", 1, cl, 3, top=("verde", 2), bands=(30, 31, 60, 61))
    b += cyl(cl, ca, 3.2, 14, 20, cyl_mat("verde", 1, cl, 3.2))
    b += cyl(cl, ca, 2.2, 20, 92, ferro)
    b += cyl(cl, ca, 3.5, 90, 94, cyl_mat("verde", 1, cl, 3.5))
    R = 6.5
    z0, z1 = 94, 110
    zc = (z0 + z1) / 2

    def cab(k, L, A, z):
        if k == "top":
            return ("verde", 2)
        if k == "side":
            c = relogio_face(L - cl, z - zc, R) if math.hypot(L - cl, z - zc) < R else None
        else:
            c = relogio_face(-(A - ca), z - zc, R) if math.hypot(A - ca, z - zc) < R else None
        if c:
            return c
        return ("verde", 1) if rnd(int(L + A), int(z), 1531) > 0.08 else ("verde", 0)
    b.append(Box(cl - 8, ca - 8, z0, cl + 8, ca + 8, z1, cab))
    b.append(Box(cl - 9, ca - 9, z1, cl + 9, ca + 9, z1 + 2, S(("verde", 2), ("verde", 1))))
    b += cyl(cl, ca, 4, z1 + 2, z1 + 5, cyl_mat("verde", 1, cl, 4))
    b += cyl(cl, ca, 1.2, z1 + 5, z1 + 12, cyl_mat("ambar", 1, cl, 1.2))  # pináculo de latão
    return b


def ring_boxes(cl, ca, R, r, z0, z1, mat):
    """Anel (cilindro com furo) em fatias de 1 px ao longo de L."""
    out = []
    n = int(math.ceil(R))
    for d in range(-n, n):
        x = d + 0.5
        h = math.sqrt(max(0.0, R * R - x * x))
        if h < 0.3:
            continue
        hi = math.sqrt(r * r - x * x) if abs(x) < r else 0
        if hi < 0.3:
            out.append(Box(cl + d, ca - h, z0, cl + d + 1, ca + h, z1, mat))
        else:
            out.append(Box(cl + d, ca - h, z0, cl + d + 1, ca - hi, z1, mat))
            out.append(Box(cl + d, ca + hi, z0, cl + d + 1, ca + h, z1, mat))
    return out


def chafariz_boxes():
    """Chafariz seco de pedra (4 x 4): bacia com água parada e folhas, coluna e taça."""
    c = 32
    pedra = lambda k, L, A, z: ("conc", 3) if k == "top" else (("conc", 2) if rnd(int(L + A), int(z), 1532) > 0.12 else ("conc", 1))

    def agua(k, L, A, z):
        if rnd(int(L), int(A), 1533) < 0.06:
            return ("terra", 3) if rnd(int(L), int(A), 1534) < 0.5 else ("ambar", 0)  # folhas
        if ((L - c) * 0.7 + (A - c)) % 9 < 1.2:
            return ("vidro", 2)
        return ("verde", 1) if vnoise(L / 6, A / 6, 1535) < 0.4 else ("vidro", 1)
    b = ring_boxes(c, c, 29, 25, 0, 12, pedra)
    b += cyl(c, c, 25.5, 0, 7, agua)
    b += cyl(c, c, 4, 7, 30, cyl_mat("conc", 2, c, 4, bands=(16,)))
    b += ring_boxes(c, c, 11, 8.5, 28, 33, pedra)
    b += cyl(c, c, 9, 28, 31, cyl_mat("conc", 1, c, 9, top=("verde", 2)))
    b += cyl(c, c, 2, 31, 40, cyl_mat("conc", 2, c, 2))
    b += cyl(c, c, 3, 40, 42, cyl_mat("conc", 3, c, 3))
    return b


def folhagem(seed, flores=0.0, seca=0.0):
    def m(k, L, A, z):
        r = rnd(int(L), int(A), int(z), seed)
        if flores and r < flores:
            return ("ambar", 2) if rnd(int(L), int(z), seed + 1) < 0.5 else ("branco", 2)
        if seca and vnoise(L / 4, z / 4 + A / 4, seed + 2) < seca:
            return ("creme", 1) if r < 0.5 else ("terra", 3)
        if k == "top":
            return ("verde", 4) if r > 0.3 else ("verde", 5)
        n = vnoise(L / 3, z / 3, seed + 3)
        return ("verde", 3) if n > 0.45 else ("verde", 2)
    return m


def canteiro_praca_boxes(flores=False, seed=1536):
    """Canteiro de granito (3 x 3) com arbusto podado (ou flores secas)."""
    pedra = lambda k, L, A, z: ("conc", 3) if k == "top" else ("conc", 2) if rnd(int(L + A), int(z), seed) > 0.1 else ("conc", 1)
    terra = lambda k, L, A, z: ("terra", 1) if rnd(int(L), int(A), seed + 1) > 0.15 else ("terra", 2)
    b = [Box(2, 2, 0, 46, 5, 9, pedra), Box(2, 43, 0, 46, 46, 9, pedra), Box(2, 5, 0, 5, 43, 9, pedra),
         Box(43, 5, 0, 46, 43, 9, pedra), Box(5, 5, 0, 43, 43, 7, terra)]
    if flores:
        for q in range(14):
            cl, ca = 9 + rnd(q, seed, 2) * 30, 9 + rnd(q, seed, 3) * 30
            b += cyl(cl, ca, 2.5, 7, 7 + 4 + rnd(q, seed, 4) * 4, folhagem(seed + q, flores=0.18, seca=0.5))
    else:
        b += cyl(24, 24, 15, 7, 20, folhagem(seed))
        b += cyl(24, 24, 11, 20, 27, folhagem(seed + 1))
        b += cyl(24, 24, 6, 27, 31, folhagem(seed + 2))
    return b


def banco_praca_boxes(jornal=False):
    """Banco de praça (3 x 1) de ripas com pés de ferro verde; encosto em A baixo."""
    w = lambda k, L, A, z: wood(k, L, A, z, 3)
    ferro = S(("verde", 2), ("verde", 1))
    b = []
    for l in (4, 41):
        b += [Box(l, 3, 0, l + 2, 13, 2, ferro), Box(l, 11, 0, l + 2, 12.5, 12, ferro), Box(l, 3.5, 0, l + 2, 5, 27, ferro),
              Box(l, 4, 10, l + 2, 13, 12, ferro), Box(l - 0.5, 11, 16, l + 2.5, 13, 18, ferro)]
    for a in (5.5, 8, 10.5):
        b.append(Box(1, a, 12, 47, a + 2, 13.5, w))
    for z in (16, 20.5, 25):
        b.append(Box(1, 3, z, 47, 4, z + 2.5, w))
    if jornal:
        def papel(k, L, A, z):
            if k == "top" and 28 <= L < 37 and int(A) % 2 == 0 and L % 3 > 0.8:
                return ("asf", 3)
            if k == "top" and 22 <= L < 26 and 6 <= A < 10:
                return ("asf", 2)  # foto
            return ("creme", 3) if k == "top" else ("creme", 2)
        b.append(Box(21, 5, 13.5, 38, 12.5, 14.5, papel))
    return b


def ponto_onibus_boxes(orient):
    """Ponto de ônibus (4 x 2): cobertura, painel de vidro no fundo (A baixo), banco, placa ÔNIBUS."""
    n = 64
    poste = S(("conc", 3), ("conc", 2))
    b = [Box(2, 2, 0, 4, 4, 52, poste), Box(n - 4, 2, 0, n - 2, 4, 52, poste)]

    def vidro(k, L, A, z):
        if k == "top":
            return ("conc", 3)
        if z < 6 or z >= 48 or int(L) % 20 == 3:
            return ("conc", 2)
        if 30 <= z < 46 and 24 <= L < 40:  # cartaz de horários
            if 31 <= z < 45 and 25 <= L < 39:
                return ("asf", 3) if int(z) % 3 == 0 and L < 36 else ("branco", 2)
            return ("conc", 2)
        if 14 <= z < 22 and 44 <= L < 58 and rnd(int(L), int(z), 1537) < 0.6:
            return ("vidro", 2) if (L + z) % 3 < 1 else ("escuro", 1)  # pichação/arranhões
        if (L * 2 + z) % 19 < 2:
            return ("branco", 1)
        return ("vidro", 2) if z > 30 else ("vidro", 1)
    b.append(Box(4, 2.5, 4, n - 4, 3.5, 50, vidro))

    def teto(k, L, A, z):
        if k == "top":
            return ("conc", 3) if int(L) % 8 else ("conc", 2)
        u = L if orient == "x" else n - L
        if k == "side" and 18 <= u < 46:
            if label_sc("ÔNIBUS", L, z, n / 2, 59, orient):
                return ("branco", 2)
            return ("azul", 1)
        return ("conc", 2)
    b.append(Box(0, 0, 52, n, 26, 62, teto))
    w = lambda k, L, A, z: wood(k, L, A, z, 2)
    for l in (10, 52):
        b.append(Box(l, 6, 0, l + 2, 8, 11, ("asf", 2)))
    b.append(Box(8, 4, 11, 56, 11, 13, w))
    return b


def onibus_boxes(orient):
    """Ônibus de evacuação abandonado (16 x 4): branco com faixa azul, EVACUAÇÃO no letreiro,
    porta da frente aberta (lado +A, perto da frente +L), pneu murcho, malas em volta (peças à parte)."""
    Ln, An = 256, 64
    l0, l1, a0, a1 = 6, 250, 8, 58
    zc, zt = 10, 86
    porta = (214, 232)

    def corpo(k, L, A, z):
        i, zi = int(L), int(z)
        if k == "top":
            if 40 <= L < 70 and 24 <= A < 42:
                return ("conc", 2) if (i + int(A)) % 3 else ("conc", 1)  # ar-condicionado
            return ("branco", 1) if rnd(i // 4, int(A) // 4, 1540) > 0.1 else ("conc", 3)
        if k == "side":
            u = L
            if porta[0] <= u < porta[1] and z < 70:
                if u < porta[0] + 1 or u >= porta[1] - 1 or z >= 69:
                    return ("asf", 2)
                if z < 14 and (z % 5) < 1:
                    return ("conc", 3)  # degraus
                return ("escuro", 0) if rnd(i, zi, 1541) > 0.04 else ("asf", 0)
            if 44 <= z < 68:  # janelas
                if (int(u) - 14) % 24 < 2 or z < 45.5 or z >= 66.5:
                    return ("asf", 1)
                if (u * 2 + (68 - z)) % 21 < 2.5:
                    return ("vidro", 2)
                if 46 <= z < 52 and rnd(int(u) // 24, 1542) < 0.35:
                    return ("creme", 1)  # cortina/encosto
                return ("vidro", 0) if z < 56 else ("vidro", 1)
            if 30 <= z < 37:
                return ("azul", 1) if z >= 31 else ("azul", 0)  # faixa
            if 16 <= z < 28 and 60 <= u < 196:
                if label_sc("ASHFORD", L, z, 128 if orient == "x" else Ln - 128, 27, orient, 2):
                    return ("azul", 0)
            if z < 14:
                return ("asf", 2) if z < 12 else ("conc", 2)  # saia
            if rnd(i, zi, 1543) < 0.05 or (z < 22 and vnoise(u / 8, z / 4, 1544) < 0.25):
                return ("creme", 2)  # poeira e lama
            return ("branco", 2) if zi % 20 else ("branco", 1)
        # frente (+L)
        uu = A if orient == "y" else An - A
        if 40 <= z < 73 and 10 <= uu < 54:
            if uu < 11 or uu >= 53 or z < 41 or z >= 72 or (abs(uu - 32) < 0.6 and z < 60):
                return ("asf", 1)
            if 60 <= z < 72:  # letreiro de destino
                if z < 61:
                    return ("asf", 1)
                if label_sc("EVACUAÇÃO", uu, z, 32, 68, "x"):
                    return ("ambar", 2)
                return ("escuro", 0)
            if (uu * 2 + (71 - z)) % 23 < 3:
                return ("vidro", 2)
            return ("vidro", 1) if z > 52 else ("vidro", 0)
        if 22 <= z < 28 and (12 <= uu < 18 or 46 <= uu < 52):
            return ("creme", 3) if z >= 24 else ("conc", 3)  # faróis
        if z < 16:
            return ("asf", 1) if z >= 12 else ("asf", 2)  # para-choque
        if 30 <= z < 37:
            return ("azul", 1)
        return ("branco", 1)
    b = [Box(l0, a0, zc, l1, a1, zt, corpo)]
    for lc in (44, 200):
        for aa in (a0 - 0.5, a1 - 6):
            murcho = lc == 200 and aa > 30
            r = 11
            roda = lambda k, L, A, z, lc=lc: ("conc", 1) if (k == "side" and abs(L - lc) < 3.5 and 7 < z < 15) else ("escuro", 1)
            for d in range(-r, r):
                x = d + 0.5
                h = math.sqrt(max(0.0, r * r - x * x))
                if h < 0.5:
                    continue
                z1 = r + h if not murcho else min(r + h, 6 + h)
                b.append(Box(lc + d, aa, max(0, r - h), lc + d + 1, aa + 6.5, z1, roda))
    b.append(Box(l1, a0 + 2, 8, l1 + 3, a1 - 2, 16, ("asf", 2)))  # para-choque
    b.append(Box(porta[0] + 1, a1, 0, porta[1] - 1, a1 + 5, 4, S(("conc", 2), ("conc", 1))))  # degrau
    b.append(Box(porta[0] + 1, a1, 4, porta[0] + 2.5, a1 + 12, 66, ("asf", 2)))  # folha aberta
    return b


def semaforo_boxes():
    """Semáforo apagado: coluna na calçada, braço para +A sobre a rua, grupo focal sem luz."""
    poste = cyl_mat("asf", 2, 8, 2, top=("asf", 3))
    b = cyl(8, 8, 2, 0, 98, poste)
    b.append(Box(7, 8, 92, 9, 44, 95, S(("asf", 3), ("asf", 2))))  # braço

    def focal(k, L, A, z):
        if k == "top":
            return ("asf", 2)
        for zc in (78, 84, 90):
            if (L - 8 if k == "side" else A - 41) ** 2 + (z - zc) ** 2 < 4:
                return ("asf", 0) if (z - zc) > -0.5 else ("escuro", 1)  # lente apagada
        return ("ambar", 0) if (k == "side" and (L < 5.5 or L >= 10.5)) else ("asf", 1)
    b.append(Box(5, 39, 74, 11, 43, 93, focal))
    b.append(Box(4.5, 38.5, 93, 11.5, 43.5, 94, ("asf", 2)))

    def ped(k, L, A, z):
        if k == "side" and 6 <= L < 10 and 46 <= z < 54:
            return ("escuro", 1) if (L - 8) ** 2 + (z - 50) ** 2 > 2 else ("asf", 0)
        return ("asf", 1)
    b.append(Box(5, 10, 44, 11, 13, 56, ped))  # botoeira/pedestre
    b.append(Box(6, 10, 30, 10, 11.5, 36, S(("asf", 2), ("ambar", 0))))
    return b


def banca_boxes(orient):
    """Banca de jornal (3 x 2) de chapa verde: grade meio baixada na frente (+A), revistas."""
    n, d = 48, 30
    H = 46

    def corpo(k, L, A, z):
        if k == "top":
            return ("verde", 3)
        u = L if orient == "x" else n - L
        if k == "side":
            if 40 <= z < 46:
                if label_sc("BANCA", L, z, n / 2, 44.5, orient):
                    return ("branco", 2)
                return ("verde", 1)
            if 26 <= z < 40 and 3 <= u < n - 3:
                return ("conc", 2) if int(z) % 2 else ("conc", 1)  # grade meio baixada
            if 6 <= z < 26 and 3 <= u < n - 3:
                q = int(u // 6)
                if int(z) in (6, 15, 16):
                    return ("asf", 2)  # prateleira
                if rnd(q, int(z) // 9, 1550) < 0.5:
                    return [("ambar", 2), ("azul", 2), ("branco", 2), ("verde", 4), ("laranja", 1), ("creme", 3)][int(rnd(q, int(z) // 9, 1551) * 6)]
                return ("escuro", 1)
        if int(L if k == "side" else A) % 6 == 0:
            return ("verde", 1)  # nervura da chapa
        return ("verde", 2) if rnd(int(L + A), int(z), 1552) > 0.08 else ("verde", 1)
    b = [Box(1, 1, 0, n - 1, d - 4, H, corpo),
         Box(0, 0, H, n, d - 1, H + 3, S(("verde", 3), ("verde", 1))),
         Box(3, d - 4, 6, n - 3, d - 2, 7, S(("asf", 2), ("asf", 1)))]
    for q in range(5):  # jornais no balcão
        l = 5 + q * 8
        b.append(Box(l, d - 4, 7, l + 6, d - 1, 7.6, ("creme", 3) if q % 2 else ("branco", 1)))
    return b


def sacos_lixo_boxes(seed=1555):
    """Pilha de sacos de lixo pretos (2 x 2) com nós; um rasgado com lixo."""
    def saco(cl, ca, r):
        def m(k, L, A, z):
            if k == "top":
                return ("asf", 2) if rnd(int(L), int(A), seed) > 0.3 else ("asf", 1)
            d = (L - cl) / max(r, 0.5)
            if (L * 3 + z) % 7 < 0.8:
                return ("asf", 2)  # dobra/brilho
            return ("asf", 1) if d < -0.3 else ("escuro", 1)
        return m
    b = []
    for q, (cl, ca, r, h, z0) in enumerate(((9, 10, 7, 11, 0), (20, 9, 6.5, 10, 0), (12, 22, 7, 12, 0), (24, 22, 6, 9, 0),
                                              (15, 14, 6, 8, 9))):
        b += cyl(cl, ca, r, z0, z0 + h - 2, saco(cl, ca, r))
        b += cyl(cl, ca, r * 0.6, z0 + h - 2, z0 + h, saco(cl, ca, r * 0.6))
        b += cyl(cl, ca, 1.2, z0 + h, z0 + h + 2.5, saco(cl, ca, 1.2))  # nó
    for q in range(6):
        l, a = 22 + rnd(q, seed, 1) * 8, 26 + rnd(q, seed, 2) * 5
        c = [("branco", 2), ("ambar", 1), ("creme", 2), ("verde", 3)][q % 4]
        b.append(Box(l, a, 0, l + 2, a + 1.5, 1, c))
    return b


# --- interiores das lojas (paredes no padrão das casas da T-095) ---

CENTRO_INT = {
    "lareira": dict(alto=tinta(("creme", 2), ("creme", 1), 1560), baixo=lambri(("marrom", 1), ("marrom", 0), 1561, 4),
                    rail=(30, 32, ("marrom", 2)), rodape=(4, ("marrom", 0)), sanca=("creme", 3), porta=("marrom", 2),
                    porta_tipo="almofada", batente=("marrom", 1), moldura=("marrom", 1),
                    azulejo=(("branco", 2), ("branco", 1), ("verde", 3), 8, 6),
                    desc="creme sobre lambri escuro, friso de madeira; cozinha de azulejo branco com faixa verde"),
    "lanchonete_relogio": dict(alto=tinta(("creme", 3), ("creme", 2), 1562, 0.03), baixo=tinta(("azul", 1), ("azul", 0), 1563),
                               rail=(28, 30, ("conc", 4)), rodape=(3, ("asf", 2)), sanca=("branco", 2), porta=("conc", 3),
                               porta_tipo="lisa_metal", batente=("conc", 3), moldura=("conc", 3),
                               azulejo=(("branco", 2), ("branco", 1), ("azul", 1), 8, 6),
                               desc="creme sobre barrado azul com friso cromado; portas de aço"),
    "padaria": dict(alto=tinta(("creme", 3), ("ambar", 2), 1564, 0.03), baixo=tinta(("branco", 2), ("branco", 1), 1565),
                    rail=(36, 38, ("ambar", 1)), rodape=(4, ("terra", 2)), sanca=("branco", 2), porta=("verde", 2),
                    porta_tipo="lisa", batente=("branco", 2), moldura=("verde", 2),
                    azulejo=(("branco", 2), ("creme", 3), ("ambar", 1), 6, 6),
                    desc="creme e branco com friso âmbar; portas verdes"),
    "mercearia": dict(alto=tinta(("creme", 2), ("creme", 1), 1566), baixo=tinta(("verde", 3), ("verde", 2), 1567),
                      rail=(24, 26, ("creme", 3)), rodape=(4, ("verde", 1)), sanca=("creme", 3), porta=("creme", 2),
                      porta_tipo="almofada_gasta", batente=("verde", 2), moldura=("verde", 2),
                      azulejo=(("creme", 3), ("creme", 2), ("verde", 3), 8, 8),
                      desc="creme sobre barrado verde; portas almofadadas gastas"),
    "ferragens": dict(alto=tinta(("conc", 3), ("conc", 2), 1568), baixo=tinta(("conc", 1), ("conc", 0), 1569),
                      rail=(40, 42, ("ambar", 1)), rodape=(6, ("asf", 1)), sanca=("conc", 3), porta=("asf", 2),
                      porta_tipo="lisa_metal", batente=("asf", 1), moldura=("asf", 1),
                      azulejo=(("conc", 3), ("conc", 2), None, 12, 8),
                      desc="cinza claro sobre barrado cinza escuro, friso âmbar; portas de aço grafite"),
}
CASA_INT.update(CENTRO_INT)  # mesmas funções das casas (casa_finish, casa_int_boxes, casa_corte_boxes)
CENTRO_INT_TIPOS = [("", t) for t in ("lisa", "porta", "porta_aberta", "janela_dia", "tabuas", "vitrine_dia", "porta_vidro")] + \
                   [("azulejo", t) for t in ("lisa", "porta", "porta_aberta", "janela_dia")]


def centro_int_boxes(loja, acab, tipo, o):
    """Parede cheia de dentro; vitrine_dia e porta_vidro: a frente da loja vista de dentro."""
    if tipo not in ("vitrine_dia", "porta_vidro"):
        return casa_int_boxes(loja, acab, tipo, o)
    cfg = CENTRO_INT[loja]
    base = casa_finish(loja, acab)
    mold = cfg["moldura"]

    def m(k, L, A, z):
        if k == "side":
            if tipo == "vitrine_dia":
                if z < Z_VIT[0] - 1:
                    return (mold[0], max(0, mold[1] - 1))
                if L < 1 or z < Z_VIT[0] or Z_VIT[1] <= z < Z_VIT[1] + 1.5:
                    return mold
                if z < Z_VIT[1]:
                    return win_light(L, z, 1, 16, Z_VIT[0], Z_VIT[1], "dia", seed=len(loja))
            elif 2 <= L < 14 and z < DOOR_H + 1:
                if L < 3 or L >= 13 or z >= DOOR_H:
                    return mold
                if 4 <= L < 5 and 26 <= z < 29:
                    return ("conc", 4)  # barra
                if z < 5:
                    return mold
                return win_light(L, z, 3, 13, 5, DOOR_H, "dia", seed=7)
        return base(k, L, A, z)
    return [Box(0, 0, 0, CELL, WALL_T, ANDAR, m)]


# --- mobília: restaurante ---

def mesa_posta_boxes(lugares=4, seed=1570):
    """Mesa posta com toalha (3 x 3, 4 lugares; ou 2 x 2, 2 lugares): pratos de comida seca, copos."""
    if lugares == 4:
        t0, t1, n = 12.5, 35.5, 48
        cadeiras = cadeira_em(20, 2, "-A") + cadeira_em(20, 38, "+A") + cadeira_em(2, 20, "-L") + cadeira_em(38, 20, "+L")
        pratos = ((24, 17), (24, 31), (17, 24), (31, 24))
    else:
        t0, t1, n = 8.5, 23.5, 32
        cadeiras = cadeira_em(12, 0, "-A") + cadeira_em(12, 24, "+A")
        pratos = ((16, 12.5), (16, 19.5))

    def toalha(k, L, A, z):
        if k == "top":
            for q, (pl, pa) in enumerate(pratos):
                d = math.hypot(L - pl, A - pa)
                if d < 1.8:
                    return [("terra", 2), ("ambar", 0), ("verde", 3), ("marrom", 3)][(q + seed) % 4]  # comida seca
                if d < 3.2:
                    return ("branco", 2) if d < 2.8 else ("conc", 3)
                if 3.5 <= d < 5 and abs((L - pl) + (A - pa)) < 0.8:
                    return ("conc", 3)  # talher
            if (int(L) + int(A)) % 6 == 0:
                return ("creme", 2)
            return ("branco", 2) if rnd(int(L), int(A), seed) > 0.06 else ("creme", 3)
        if z < 13.8:
            return ("creme", 2)  # barra
        return ("branco", 1) if int(L + A) % 5 else ("creme", 3)
    b = [Box(t0, t0, 13, t1, t1, 21.5, toalha)]
    b += cadeiras
    c = (t0 + t1) / 2
    copos = ((27.5, 14.5), (20.5, 33.5), (14.5, 20.5), (33.5, 27.5)) if lugares == 4 else ((19.5, 11), (12.5, 21))
    for gl, ga in copos:
        b += cyl(gl, ga, 1.1, 21.5, 25, cyl_mat("vidro", 2, gl, 1.1, top=("vidro", 1)))
    b += cyl(c, c, 1.4, 21.5, 26, cyl_mat("verde", 2, c, 1.4, top=("verde", 3)))  # vaso com flor seca
    b += cyl(c, c, 1.6, 26, 28, cyl_mat("terra", 3, c, 1.6, top=("ambar", 0)))
    return b


def faca_parede_boxes(vazia=False):
    """Barra magnética na parede da cozinha (elevação 24) com a faca de cozinha (o item) e conchas."""
    def barra(k, L, A, z):
        return ("asf", 2) if k == "top" else ("asf", 1)
    b = [Box(2, WALL_T, 44, 14, WALL_T + 1, 46, barra)]
    for d in (2.5, 13):  # parafusos
        b.append(Box(d, WALL_T + 1, 44.5, d + 0.8, WALL_T + 1.3, 45.5, ("conc", 4)))
    concha = S(("conc", 4), ("conc", 3))
    b += [Box(11, WALL_T + 1, 30, 11.8, WALL_T + 1.6, 45, concha), Box(10, WALL_T + 1.6, 26, 13, WALL_T + 4, 30, concha)]  # concha
    b += [Box(3.5, WALL_T + 1, 31, 4.3, WALL_T + 1.6, 45, concha), Box(2.5, WALL_T + 1.6, 27, 5.5, WALL_T + 2.4, 31, concha)]  # espátula
    if not vazia:
        def lamina(k, L, A, z):
            if z < 28 and (L - 5.4) > (z - 21) * 0.6 + 0.6:
                return None  # ponta
            if k == "top":
                return ("branco", 2)
            return ("branco", 2) if L < 6.6 else ("conc", 3)  # fio
        b.append(Box(5.4, WALL_T + 1, 21, 9.2, WALL_T + 1.8, 36, lamina))
        b.append(Box(6.2, WALL_T + 1, 36, 8.4, WALL_T + 2.2, 44, lambda k, L, A, z:
                     ("ambar", 2) if int(z) in (38, 41) and 7 <= L < 7.8 else ("marrom", 1)))  # cabo e rebites
    else:
        b.append(Box(6, WALL_T + 0.6, 22, 8.6, WALL_T + 1, 44, lambda k, L, A, z: ("conc", 2) if k == "side" else None))  # marca
    return b


def quadro_cozinha_boxes():
    """Quadro de cortiça da cozinha (1 célula, elevação 32): comandas e o bilhete do dia 16."""
    def m(k, L, A, z):
        if k != "side":
            return ("marrom", 2)
        if L < 3 or L >= 13 or z < 33 or z >= 51:
            return ("marrom", 2) if int(L + z) % 4 else ("marrom", 1)
        if 4 <= L < 8 and 36 <= z < 48:  # bilhete
            if int(L) == 5 and int(z) == 47:
                return ("ambar", 2)  # tacha
            return ("asf", 3) if int(z) % 2 == 0 and z < 45 and rnd(int(L), int(z), 1571) < 0.7 else ("creme", 3)
        for l0, z0 in ((9, 42), (10, 35), (8.5, 34)):
            if l0 <= L < l0 + 3 and z0 <= z < z0 + 6:
                if int(L) == int(l0) + 1 and int(z) == z0 + 5:
                    return ("azul", 2)
                return ("branco", 2) if int(z) % 2 else ("conc", 3)  # comandas
        return ("terra", 3) if rnd(int(L), int(z), 1572) > 0.3 else ("ambar", 0)  # cortiça
    return [Box(2, WALL_T, 32, 14, WALL_T + 1.2, 52, m)]


# --- mobília: lanchonete do relógio ---

def xicaras_balcao_boxes(zb=Z_BALCAO):
    """Três xícaras com pires e café seco, sobre o balcão (elevação Z_BALCAO)."""
    b = []
    for cl, ca in ((4, 7), (9, 10), (13, 6)):
        b += cyl(cl, ca, 2.6, zb, zb + 0.6, cyl_mat("branco", 2, cl, 2.6))
        b += cyl(cl, ca, 1.6, zb + 0.6, zb + 3.6, cyl_mat("branco", 2, cl, 1.6, top=lambda L, A: ("marrom", 0)))
        b.append(Box(cl + 1.5, ca - 0.4, zb + 1.5, cl + 2.6, ca + 0.4, zb + 3, ("branco", 1)))  # asa
    return b


def caderno_balcao_boxes(zb=Z_BALCAO):
    """Caderno aberto ao lado do caixa (dias 12 a 23) com caneta, sobre o balcão."""
    def pag(k, L, A, z):
        if k != "top":
            return ("conc", 3)
        if abs(L - 8) < 0.5:
            return ("creme", 1)  # lombada
        if int(A) % 2 == 0 and 3 <= A < 13 and (4 <= L < 7.5 or 8.5 <= L < 12):
            return ("azul", 1) if rnd(int(L), int(A), 1573) < 0.55 else ("creme", 3)
        return ("creme", 3)
    return [Box(2.5, 2, zb, 13.5, 14, zb + 0.8, pag), Box(13, 5, zb + 0.8, 14, 13, zb + 1.6, ("azul", 0))]


def relogio_parede_boxes(orient):
    """Relógio de parede da lanchonete, parado às 4h10 (1 célula, elevação 48)."""
    def m(k, L, A, z):
        u = (L - 8) if orient == "x" else (8 - L)
        v = z - 56
        if math.hypot(u, v) >= 6.5:
            return None
        if k != "side":
            return ("conc", 4)
        return relogio_face(u, v, 6.5)
    return [Box(1.5, WALL_T, 49, 14.5, WALL_T + 1.5, 63, m)]


# --- mobília: padaria ---

def forno_padaria_boxes():
    """Forno de lastro (3 x 2) de aço e azulejo, 2 portas, termômetro, chaminé até o teto."""
    def corpo(k, L, A, z):
        if k == "top":
            return ("asf", 2)
        if k == "side":
            for z0 in (14, 34):
                if 4 <= L < 44 and z0 <= z < z0 + 14:
                    if L < 5 or L >= 43 or z < z0 + 1 or z >= z0 + 13:
                        return ("conc", 4)
                    if z0 + 10 <= z < z0 + 11 and 10 <= L < 38:
                        return ("conc", 4)  # puxador
                    return ("asf", 1) if int(L) % 6 else ("asf", 0)
            if 48 <= z < 54 and 20 <= L < 28:
                return relogio_face(L - 24, z - 51, 3.2) if math.hypot(L - 24, z - 51) < 3.2 else ("asf", 1)
            if z < 12 or z >= 48:
                return ("creme", 2) if (int(L) % 6 == 0 or int(z) % 6 == 0) else ("creme", 3)  # azulejo
            return ("conc", 3) if int(L) % 2 else ("conc", 2)
        return ("creme", 2) if (int(A) % 6 == 0 or int(z) % 6 == 0) else ("creme", 3)
    b = [Box(2, WALL_T + 1, 0, 46, 30, 56, corpo)]
    b += cyl(38, 10, 3, 56, ANDAR, cyl_mat("conc", 2, 38, 3, bands=(64,), rust=0.06, seed=1574))
    b.append(Box(4, 30, 26, 44, 31.5, 27.5, S(("conc", 4), ("conc", 3))))  # prateleira de apoio
    return b


def prateleira_pao_boxes(galoes=False, seed=1575):
    """Estante de madeira com cestos (2 x 1, encostar na parede): pão velho; ou galões de água."""
    w = lambda k, L, A, z: wood(k, L, A, z, 2)
    b = [Box(1, WALL_T, 0, 2.5, WALL_T + 10, 62, w), Box(29.5, WALL_T, 0, 31, WALL_T + 10, 62, w),
         Box(2.5, WALL_T, 0, 29.5, WALL_T + 1, 62, lambda k, L, A, z: wood(k, L, A, z, 1))]
    for zs in (4, 19, 34, 49):
        b.append(Box(1, WALL_T, zs, 31, WALL_T + 10, zs + 1.5, w))
        if galoes and zs < 49:
            for q, cl in enumerate((7, 15, 23)):
                if rnd(q, zs, seed) < 0.15:
                    continue
                ca = WALL_T + 5
                b += cyl(cl, ca, 3.2, zs + 1.5, zs + 10, cyl_mat("vidro", 2, cl, 3.2, top=("branco", 1), bands=(zs + 6,)))
                b += cyl(cl, ca, 1.2, zs + 10, zs + 12, cyl_mat("azul", 2, cl, 1.2))
        elif not galoes:
            for q in range(4):  # cestos de vime, quase vazios
                l = 3 + q * 7
                b.append(Box(l, WALL_T + 2, zs + 1.5, l + 6, WALL_T + 9, zs + 5,
                             lambda k, L, A, z: ("marrom", 3) if (int(L) + int(z)) % 2 else ("terra", 3)))
                if rnd(q, zs, seed) < 0.3:
                    b += cyl(l + 3, WALL_T + 5.5, 1.6, zs + 4, zs + 6, cyl_mat("ambar", 1, l + 3, 1.6, top=("ambar", 2)))
    return b


def vitrine_padaria_boxes():
    """Balcão-vitrine da padaria (2 x 1): base de madeira, vidro em cima, bandejas vazias e farelo."""
    w = lambda k, L, A, z: wood(k, L, A, z, 3) if not (k == "side" and int(z) in (4, 18)) else ("marrom", 1)

    def vidro(k, L, A, z):
        if k == "top":
            if L < 1 or L >= 31 or A < 3.5 or A >= 13.5:
                return ("conc", 4)
            if (L + A) % 9 < 1.4:
                return ("branco", 2)
            return ("vidro", 2)
        if L < 1 or L >= 31 or z >= Z_VITRINE_PAD - 0.8:
            return ("conc", 4)
        if z < 22.5 and 2 <= L < 30:
            return ("conc", 3) if rnd(int(L), int(z), 1576) > 0.15 else ("ambar", 0)  # bandeja e farelo
        return ("vidro", 2) if (L * 2 + z) % 13 < 2 else ("vidro", 1)
    return [Box(0, 3, 0, 32, 14, 20, w), Box(0, 3, 20, 32, 14, Z_VITRINE_PAD, vidro)]


def mesa_farinha_boxes():
    """Mesa de trabalho (2 x 2) com farinha espalhada, rolo e massa seca."""
    w = lambda k, L, A, z: wood(k, L, A, z, 3)

    def tampo(k, L, A, z):
        if k == "top":
            if vnoise(L / 5, A / 5, 1577) < 0.55:
                return ("branco", 2) if rnd(int(L), int(A), 1578) > 0.2 else ("creme", 3)
            return wood(k, L, A, z, 3)
        return wood(k, L, A, z, 2)
    b = [Box(l, a, 0, l + 2, a + 2, 22, w) for l, a in ((3, 3), (27, 3), (3, 27), (27, 27))]
    b.append(Box(2, 2, 22, 30, 30, 24, tampo))
    b += cyl_h(8, 22, 20, 25.5, 1.5, S(("creme", 2), ("terra", 3)))
    b += cyl(12, 10, 4, 24, 26.5, cyl_mat("creme", 2, 12, 4, top=("creme", 1)))  # massa seca
    return b


def sacos_farinha_boxes():
    """Sacos de farinha empilhados (1 x 1), um rasgado."""
    def saco(k, L, A, z):
        if k == "top":
            return ("creme", 3)
        if 3 <= z % 9 < 5:
            return ("azul", 1)  # faixa impressa
        return ("creme", 2) if rnd(int(L + A), int(z), 1579) > 0.1 else ("creme", 1)
    return [Box(2, 3, 0, 14, 13, 8, saco), Box(3, 2, 8, 13, 12, 16, saco), Box(2.5, 4, 16, 12.5, 13, 23, saco),
            Box(5, 12, 0, 13, 15, 2, ("branco", 2))]


# --- mobília: mercearia ---

def gondola_garrafas_boxes(seed=1580):
    """Gôndola (3 x 1) saqueada: só sobraram garrafas de água da torneira (rótulo azul) e embalagens."""
    n = 48
    b = [Box(0, 2, 0, n, 14, 4, ("asf", 2)), Box(0, 7, 4, n, 9, 44, lambda k, L, A, z: ("conc", 3) if int(L + z) % 3 else ("conc", 2))]

    def borda(k, L, A, z):
        if k == "top":
            return ("conc", 4)
        return ("ambar", 1) if int(L) % 8 in (2, 3) else ("branco", 2)
    for zs in (4, 14, 24, 34):
        b.append(Box(0, 2, zs, n, 14, zs + 1.2, borda))
        for lado, ca in enumerate((11.4, 4.6)):
            for q in range(14):
                cl = 2 + q * 3.3
                r = rnd(seed, zs, lado, q)
                if zs in (14, 24) and r < 0.55:
                    b += cyl(cl, ca, 1.3, zs + 1.2, zs + 8, cyl_mat("vidro", 2, cl, 1.3, top=("azul", 2), bands=(zs + 4,),
                                                                     band=("azul", 1)))
                elif r < 0.06:
                    c = CORES_PRODUTO[int(rnd(seed, zs, q, 9) * len(CORES_PRODUTO))]
                    b.append(Box(cl - 1.5, ca - 2, zs + 1.2, cl + 1.5, ca + 2, zs + 3, c))  # caixa caída
    b.append(Box(n - 1.5, 2, 4, n, 14, 46, lambda k, L, A, z: ("verde", 2) if z < 40 else ("branco", 2)))
    b.append(Box(-0.01, 2, 4, 1.5, 14, 46, ("verde", 2)))
    return b


def caixote_frutas_boxes(seed=1581):
    """Banca de caixotes (2 x 1) inclinada: frutas podres e caixotes vazios."""
    w = lambda k, L, A, z: wood(k, L, A, z, 3)
    b = [Box(1, 2, 0, 3, 4, 16, w), Box(29, 2, 0, 31, 4, 16, w), Box(1, 11, 0, 3, 13, 10, w), Box(29, 11, 0, 31, 13, 10, w)]
    for q, l in enumerate((1, 16)):
        def cx(k, L, A, z, q=q):
            if k == "top" and 2 <= (L - l) < 13 and 3 <= A < 13:
                r = rnd(int(L), int(A), seed + q)
                if q == 0 and r < 0.6:
                    return [("terra", 1), ("verde", 2), ("ambar", 0), ("marrom", 1)][int(rnd(int(L) // 2, int(A) // 2, seed) * 4)]
                return ("marrom", 1)
            return ("creme", 2) if int(z) % 3 else ("terra", 3)
        b.append(Box(l, 2, 10, l + 15, 14, 16, cx))
    return b


def balanca_boxes(zb=Z_BALCAO):
    """Balança de prato com mostrador (sobre o balcão)."""
    def corpo(k, L, A, z):
        if k == "side" and 6 <= L < 11 and zb + 2 <= z < zb + 7:
            return relogio_face((L - 8.5) * 1.2, (z - zb - 4.5) * 1.2, 2.8) if math.hypot(L - 8.5, z - zb - 4.5) < 2.4 else ("branco", 2)
        return ("branco", 2) if k == "top" else ("branco", 1)
    b = [Box(4, 6, zb, 13, 12, zb + 8, corpo)]
    b += cyl(8.5, 5, 4.5, zb + 8, zb + 9, cyl_mat("conc", 3, 8.5, 4.5, top=("conc", 4)))
    return b


# --- mobília: ferragens ---

def prateleira_ferragens_boxes(vazia=False, seed=1582):
    """Estante de aço (2 x 1, encostar na parede): latas de tinta, caixas, rolos de corda; vazia: saqueada."""
    aco = S(("conc", 2), ("conc", 1))
    b = [Box(1, WALL_T, 0, 2.5, WALL_T + 11, 64, aco), Box(29.5, WALL_T, 0, 31, WALL_T + 11, 64, aco)]
    for zs in (4, 20, 36, 52):
        b.append(Box(1, WALL_T, zs, 31, WALL_T + 11, zs + 1.2, S(("conc", 3), ("ambar", 1))))
        l = 3
        q = 0
        while l < 27:
            q += 1
            r = rnd(seed, zs, q)
            if vazia and r < 0.75:
                l += 4
                continue
            kind = int(rnd(seed, zs, q, 2) * 3)
            ca = WALL_T + 6
            if kind == 0:  # lata de tinta
                c = [("azul", 2), ("creme", 3), ("verde", 4), ("ambar", 2)][int(rnd(seed, zs, q, 3) * 4)]
                b += cyl(l + 2.5, ca, 2.5, zs + 1.2, zs + 7, cyl_mat(c[0], c[1], l + 2.5, 2.5, top=("conc", 3), bands=(zs + 3,), band=("branco", 2)))
                l += 5.5
            elif kind == 1:  # caixa
                b.append(Box(l, WALL_T + 2, zs + 1.2, l + 6, WALL_T + 10, zs + 8, lambda k, L, A, z: ("terra", 3) if k == "top" else ("terra", 2)))
                l += 6.5
            else:  # rolo de corda
                b += cyl(l + 3, ca, 3, zs + 1.2, zs + 5, cyl_mat("creme", 2, l + 3, 3, top=lambda L, A: ("creme", 1) if (L + A) % 2 < 1 else ("creme", 2)))
                l += 6.5
    return b


def painel_ferramentas_boxes(orient):
    """Painel perfurado (2 x 1, na parede, elevação 18): ganchos vazios com o contorno pintado
    das ferramentas que levaram (cadeado, corrente, martelo, serrote), sobrou uma chave de fenda."""
    n = 32

    def m(k, L, A, z):
        if k != "side":
            return ("terra", 3)
        u = L if orient == "x" else n - L
        if u < 1 or u >= n - 1 or z < 19 or z >= 61:
            return ("marrom", 2)
        if int(u) % 3 == 1 and int(z) % 3 == 1:
            return ("terra", 1)  # furos
        for cu, cz, w, h in ((6, 48, 6, 8), (16, 50, 4, 9), (25, 44, 6, 12), (8, 30, 10, 3), (22, 28, 4, 10)):
            if abs(u - cu) < w / 2 and abs(z - cz) < h / 2 and (abs(abs(u - cu) - w / 2) < 0.7 or abs(abs(z - cz) - h / 2) < 0.7):
                return ("ambar", 1)  # contorno da ferramenta que não está mais
        return ("terra", 3) if rnd(int(u), int(z), 1583) > 0.06 else ("terra", 2)
    b = [Box(0, WALL_T, 18, n, WALL_T + 1, 62, m)]
    for l, z in ((6, 52), (16, 54), (25, 50), (8, 31), (22, 33)):
        b.append(Box(l, WALL_T + 1, z, l + 0.8, WALL_T + 3, z + 0.8, ("conc", 3)))  # ganchos
    b.append(Box(21.5, WALL_T + 2, 24, 22.5, WALL_T + 3, 31, ("conc", 4)))  # chave de fenda
    b.append(Box(21.2, WALL_T + 2, 31, 22.8, WALL_T + 3.4, 35, ("ambar", 2)))
    return b


def carretel_boxes():
    """Suporte de carretéis (1 x 1): corrente e cabo acabaram, carretéis vazios."""
    aco = S(("asf", 3), ("asf", 2))
    b = [Box(2, 3, 0, 3.5, 13, 34, aco), Box(12.5, 3, 0, 14, 13, 34, aco), Box(2, 3, 0, 14, 13, 2, aco)]
    for zc in (10, 25):
        b += cyl_h(3.5, 12.5, 8, zc, 5, lambda k, L, A, z: ("marrom", 3) if (L < 4.5 or L >= 11.5) else ("terra", 2))
        b += cyl_h(4.5, 11.5, 8, zc, 2.2, S(("marrom", 2), ("marrom", 1)))
    return b


def latas_tinta_boxes():
    """Latas de tinta empilhadas (1 x 1), uma aberta e escorrida."""
    b = []
    for q, (cl, ca, z0, c) in enumerate(((5, 6, 0, ("azul", 2)), (11, 6, 0, ("creme", 3)), (8, 11, 0, ("verde", 4)), (8, 7, 7, ("ambar", 2)))):
        top = ("conc", 3) if q != 2 else (lambda L, A: ("verde", 4))
        b += cyl(cl, ca, 2.8, z0, z0 + 7, cyl_mat(c[0], c[1], cl, 2.8, top=top, bands=(z0 + 2,), band=("branco", 2)))
    return b


# --- faca de cozinha (item, decisão 74) ---

def faca_chao_boxes():
    """Faca de cozinha no chão (1 x 1, ao longo de L): lâmina com ponta, cabo de madeira com rebites."""
    a0, a1 = 6.8, 9.2

    def lamina(k, L, A, z):
        t = (L - 2) / 9  # 0 na ponta, 1 no cabo
        if A > a0 + (a1 - a0) * min(1.0, 0.2 + t * 1.3):
            return None  # ponta (fio sobe até a ponta)
        if k == "top":
            return ("branco", 2) if A < a0 + 0.6 else ("conc", 3)
        return ("conc", 2)
    return [Box(2, a0, 0, 11, a1, 0.8, lamina), Box(11, a0 - 0.3, 0, 12, a1 + 0.3, 1.2, ("conc", 3)),
            Box(12, a0 - 0.1, 0, 17, a1 + 0.1, 1.4, lambda k, L, A, z:
                ("ambar", 2) if (k == "top" and int(L) in (13, 15) and abs(A - 8) < 0.5) else ("marrom", 1))]


def icone_faca(size):
    """Ícone de inventário da faca (quadrado, fundo transparente, contorno): cabo embaixo à esquerda."""
    S_ = size / 32
    img = np.zeros((size, size, 4), dtype=np.uint8)
    p0, p1 = np.array([5.0, 27.0]) * S_, np.array([27.5, 4.5]) * S_
    ax = (p1 - p0) / np.linalg.norm(p1 - p0)
    nx = np.array([ax[1], -ax[0]])  # perpendicular (para baixo/direita: lado do fio)
    Lt = np.linalg.norm(p1 - p0)
    for y in range(size):
        for x in range(size):
            q = np.array([x + 0.5, y + 0.5]) - p0
            t = float(q @ ax) / Lt
            s = float(q @ nx) / S_
            col = None
            if t < 0 or t > 1:
                continue
            if t < 0.36:  # cabo
                if abs(s) < 1.9:
                    col = ("marrom", 1) if s > 0.6 else ("marrom", 2)
                    for tr in (0.1, 0.25):
                        if abs(t - tr) * Lt < 0.8 and abs(s) < 0.9:
                            col = ("ambar", 2)
            elif t < 0.41:  # reforço
                if -1.6 < s < 2.4:
                    col = ("conc", 3)
            else:  # lâmina: dorso reto, fio curva até a ponta
                u = (t - 0.41) / 0.59
                fio = 3.2 * (1 - u ** 2.4)
                if -1.2 < s < fio:
                    if s > fio - 0.9:
                        col = ("branco", 2)  # fio
                    elif s < -0.4:
                        col = ("conc", 4)  # dorso
                    else:
                        col = ("conc", 3) if (t * 40) % 3 > 0.6 else ("conc", 2)
            if col:
                img[y, x] = rgb(RAMPS[col[0]][col[1]]) + (255,)
    a = img[:, :, 3] > 0
    ring = np.zeros_like(a)
    ring[1:, :] |= a[:-1, :]
    ring[:-1, :] |= a[1:, :]
    ring[:, 1:] |= a[:, :-1]
    ring[:, :-1] |= a[:, 1:]
    img[ring & ~a] = rgb(OUTLINE) + (255,)  # contorno por fora (não come a lâmina fina)
    return Image.fromarray(img, "RGBA")


def catalog_centro(P, floor, obj):
    """Peças da T-133 (no fim do catálogo; nenhuma peça existente muda)."""
    def parede(nome, h, boxes, solido, desc, orients=("x", "y"), prio=1):
        P.append(dict(nome=nome, grupo="parede", camada="parede", prioridade=prio, nl=1, na=1, altura=h,
                      orients=orients, boxes=boxes, contorno=False, solido=solido, descricao=desc))

    def decal(nome, nl, na, mat, desc, prio=1):
        obj(nome, prio, nl, na, 0, [Box(0, 0, 0, nl * CELL, na * CELL, 0, mat)], desc, contorno=False,
            camada="decoracao", solido=False, grupo="decoracao")

    # fachadas
    for loja, cfg in LOJAS.items():
        H = cfg["altura"]
        andares = "2 andares" if H > CENTRO_H1 else "térrea"
        for tipo in LOJA_EXT_TIPOS:
            prio = 1 if tipo in ("lisa", "vitrine", "vitrine_quebrada", "porta", "janela") else 2
            parede(f"parede_{loja}_ext_{tipo}", H, lambda o, l=loja, t=tipo: centro_wall_boxes(l, t, o),
                   not tipo.startswith("porta"),
                   f"{cfg['nome']} ({andares}, {H} px; {cfg['desc']}), face frente: {LOJA_EXT_DESC[tipo]}", prio=prio)
        parede(f"canto_{loja}_ext", H, centro_corner_boxes(loja), True, f"Canto externo da fachada: {cfg['nome']}",
               orients=("-",))
        n = cfg["n_letreiro"]
        texto = " / ".join(t for t, _ in cfg["linhas"])
        obj(f"letreiro_{loja}", 1, n, 1, CENTRO_FAIXA[1], lambda o, l=loja: letreiro_centro_boxes(l, o),
            f"Letreiro {texto} na faixa da fachada ({n} células, mesmas células da parede)"
            + (", aceso em âmbar, com relógio às 4h10" if loja == "lanchonete_relogio" else ""),
            ("x", "y"), camada="sobreposicao", solido=False, elevacao=CENTRO_FAIXA[0])
        if cfg["toldo"]:
            for sfx, ras, d in (("", False, "Toldo listrado"), ("_rasgado", True, "Toldo rasgado")):
                obj(f"toldo_{loja}{sfx}", 1 if not ras else 2, 1, 2, 59, toldo_boxes(loja, ras),
                    f"{d} de {cfg['nome']} (módulo de 1 célula; vai na célula da parede e sai 22 px para +A, "
                    f"sanefa a 42 px do chão)", ("x", "y"), contorno=False, camada="sobreposicao", solido=False,
                    elevacao=42)
    for nome, H, desc in (("telhado_centro_terrea", CENTRO_H1, "lojas térreas"), ("telhado_centro_sobrado", CENTRO_H2, "sobrados")):
        obj(nome, 1, 1, 1, H - 8, telhado_centro_boxes(H, 1590), f"Laje das {desc} (manta e brita), abaixo da platibanda",
            contorno=False, camada="telhado", solido=False, grupo="telhado", elevacao=H - 12)
        obj(nome + "_b", 2, 1, 1, H - 8, telhado_centro_boxes(H, 1591, True), f"Laje das {desc} com poça e lixo",
            contorno=False, camada="telhado", solido=False, grupo="telhado", elevacao=H - 12)

    # chão de fora
    floor("chao_calcada_centro", 1, floor_calcada_centro(1592), "Calçada larga de blocos de concreto (centro)")
    floor("chao_calcada_centro_b", 1, floor_calcada_centro(1593, 0.25), "Calçada de blocos gasta, bloco solto e mato")
    floor("chao_praca", 1, floor_praca(1594), "Mosaico de pedrinhas da praça (ondas creme e grafite)")
    floor("chao_praca_b", 1, floor_praca(1595, 0.12), "Mosaico da praça com terra e folhas")
    floor("chao_paralelepipedo", 1, floor_paralelepipedo(1596), "Paralelepípedo de granito (Rua das Pedras)")
    floor("chao_paralelepipedo_b", 1, floor_paralelepipedo(1597, 0.35), "Paralelepípedo com mato nas juntas")
    # chão de dentro
    floor("chao_restaurante", 1, floor_assoalho(1598, ("terra", 2), ("terra", 3), ("terra", 1), gasto=0.1, larg=3),
          "Assoalho de tábuas estreitas avermelhadas (salão do restaurante)")
    floor("chao_padaria", 1, floor_xadrez_casa(1599, ("creme", 3), ("ambar", 1), q=4, gasto=0.08),
          "Ladrilho miúdo creme e âmbar (padaria)")
    floor("chao_mercearia", 1, floor_xadrez_casa(1600, ("creme", 2), ("conc", 2), q=8, gasto=0.18),
          "Vinílico creme e cinza gasto (mercearia)")

    # decalques
    decal("decal_farinha", 3, 3, decal_centro(1601, 48, 48, "farinha"), "Farinha no chão com pegadas (padaria)")
    decal("decal_cacos_vitrine", 2, 2, decal_centro(1602, 32, 32, "cacos"),
          "Cacos de vitrine na calçada (na frente da vitrine_quebrada)")
    decal("decal_jornais", 2, 2, decal_centro(1603, 32, 32, "jornais"), "Jornais espalhados (banca, praça)")

    # praça e rua
    obj("relogio_praca", 1, 2, 2, 128, relogio_praca_boxes(), "Relógio de rua da praça, parado às 4h10 (2 mostradores)")
    obj("chafariz", 1, 4, 4, 42, chafariz_boxes(), "Chafariz de pedra com água parada e folhas (4 x 4)")
    obj("canteiro_praca", 1, 3, 3, 31, canteiro_praca_boxes(), "Canteiro de granito com arbusto podado (3 x 3)")
    obj("canteiro_praca_flores", 2, 3, 3, 19, canteiro_praca_boxes(True, 1604), "Canteiro de granito com flores secas")
    obj("banco_praca", 1, 3, 1, 28, banco_praca_boxes(), "Banco de praça de ripas e ferro verde (encosto em -A)", ("x", "y"))
    obj("banco_praca_jornal", 1, 3, 1, 28, banco_praca_boxes(True), "Banco de praça com o jornal (documento jornal_praca)",
        ("x", "y"))
    obj("ponto_onibus", 1, 4, 2, 62, ponto_onibus_boxes, "Ponto de ônibus (4 x 2): vidro no fundo (-A), banco, ÔNIBUS",
        ("x", "y"))
    obj("onibus", 1, 16, 4, 86, onibus_boxes,
        "Ônibus de evacuação abandonado (16 x 4): EVACUAÇÃO no letreiro, porta da frente aberta (+A, perto de +L), pneu murcho",
        ("x", "y"))
    obj("semaforo", 1, 1, 3, 98, semaforo_boxes(), "Semáforo apagado: coluna na calçada, braço para +A sobre a rua",
        ("x", "y"))
    obj("banca_jornal", 1, 3, 2, 49, banca_boxes, "Banca de jornal de chapa verde, grade meio baixada, revistas (+A)",
        ("x", "y"))
    obj("sacos_lixo", 1, 2, 2, 22, sacos_lixo_boxes(), "Pilha de sacos de lixo, um rasgado", solido=False)
    for chave, texto in PLACAS_CENTRO:
        obj(f"placa_{chave}", 1, 1, 1, 76, lambda o, t=texto: placa_rua_boxes(t, o), f"Placa de rua {texto} (PLACAS_CENTRO)",
            ("x", "y"))
    obj("placa_embarque", 1, 5, 1, 58, lambda o: placa_aviso_boxes(TEXTO_EMBARQUE, o, cor=("ambar", 2), n_cel=5, seed=1605),
        f"Placa {TEXTO_EMBARQUE.replace('|', ' / ')} (onde saíram os ônibus)", ("x", "y"))
    obj("placa_delegacia", 1, 5, 1, 58,
        lambda o: placa_aviso_boxes(TEXTO_DELEGACIA, o, cor=("azul", 1), letra=("branco", 2), n_cel=5, seed=1606),
        f"Placa {TEXTO_DELEGACIA.replace('|', ' / ')} (gancho do M10)", ("x", "y"))
    obj("placa_centro", 1, 3, 1, 58, lambda o: placa_aviso_boxes("CENTRO", o, cor=("verde", 2), letra=("branco", 2), n_cel=3,
                                                                 seed=1607), "Placa de entrada CENTRO", ("x", "y"))

    # paredes de dentro
    desc_t = {"lisa": "lisa", "porta": "porta interna fechada", "porta_aberta": "porta interna aberta (folha para dentro, +A)",
              "janela_dia": "janela com luz de fora de dia", "tabuas": "janela tapada por dentro com tábuas",
              "vitrine_dia": "vitrine vista de dentro, de dia (contínua de célula em célula)",
              "porta_vidro": "porta de vidro da entrada vista de dentro"}
    for loja, cfg in CENTRO_INT.items():
        nome_l = LOJAS[loja]["nome"]
        for acab, tipo in CENTRO_INT_TIPOS:
            nome_t = tipo if not acab else (acab if tipo == "lisa" else f"{acab}_{tipo}")
            parede(f"parede_{loja}_int_{nome_t}", ANDAR, lambda o, l=loja, a=acab, t=tipo: centro_int_boxes(l, a, t, o),
                   not tipo.startswith("porta"),
                   f"{nome_l} por dentro ({cfg['desc']}){', azulejo até 52 px' if acab else ''}: {desc_t[tipo]}",
                   prio=1 if tipo in ("lisa", "porta", "porta_aberta", "vitrine_dia", "porta_vidro") else 2)
        for corte, h in CORTE_H.items():
            alt = "meia altura" if corte == "meia" else "só o rodapé"
            parede(f"parede_{loja}_corte_{corte}", h, lambda o, l=loja, c=corte: casa_corte_boxes(l, c), True,
                   f"{nome_l} por dentro, parede cortada ({alt}, {h} px): frente do mapa ou divisória")
            parede(f"parede_{loja}_corte_{corte}_porta", h, lambda o, l=loja, c=corte: casa_corte_boxes(l, c, True), False,
                   f"{nome_l} por dentro, parede cortada ({alt}) com vão de porta e soleira")
            parede(f"canto_{loja}_corte_{corte}", h, casa_corte_boxes(loja, corte, canto=True), True,
                   f"{nome_l}: pilar que fecha o encontro de duas paredes cortadas ({alt})", orients=("-",))

    # restaurante Lareira
    obj("mesa_posta", 1, 3, 3, 28, mesa_posta_boxes(4), "Lareira: mesa posta com toalha, 4 cadeiras, pratos de comida seca")
    obj("mesa_posta_b", 1, 2, 2, 28, mesa_posta_boxes(2, 1571), "Lareira: mesa posta de 2 lugares", ("x", "y"))
    obj("faca_parede", 1, 1, 1, 46, faca_parede_boxes(), "Lareira: barra magnética na parede da cozinha com a FACA DE "
        "COZINHA (item, decisão 74), concha e espátula; vai na célula da parede", ("x", "y"), solido=False, elevacao=22)
    obj("faca_parede_vazia", 1, 1, 1, 46, faca_parede_boxes(True), "A mesma barra depois de pegar a faca (marca na parede)",
        ("x", "y"), solido=False, elevacao=22)
    obj("quadro_cozinha", 1, 1, 1, 52, quadro_cozinha_boxes(), "Lareira: quadro de cortiça com comandas e o bilhete "
        "(documento bilhete_cozinha); vai na célula da parede, ao lado da faca", ("x", "y"), solido=False, elevacao=32)
    # lanchonete do Relógio
    obj("xicaras_balcao", 1, 1, 1, Z_BALCAO + 4, xicaras_balcao_boxes(), "Lanchonete: xícaras com café seco, sobre o balcão",
        elevacao=Z_BALCAO, sobre="balcao", solido=False)
    obj("caderno_balcao", 1, 1, 1, Z_BALCAO + 2, caderno_balcao_boxes(),
        "Lanchonete: caderno aberto ao lado do caixa (documento caderno_lanchonete), sobre o balcão",
        elevacao=Z_BALCAO, sobre="balcao", solido=False)
    obj("relogio_parede", 1, 1, 1, 63, relogio_parede_boxes, "Lanchonete: relógio de parede parado às 4h10 (na parede)",
        ("x", "y"), solido=False, elevacao=49)
    # padaria
    obj("forno_padaria", 1, 3, 2, ANDAR, forno_padaria_boxes(), "Padaria: forno de lastro com 2 portas e chaminé até o teto",
        ("x", "y"))
    obj("prateleira_pao", 1, 2, 1, 62, prateleira_pao_boxes(), "Padaria: estante de cestos quase vazia (encostar na parede)",
        ("x", "y"))
    obj("prateleira_pao_galoes", 1, 2, 1, 62, prateleira_pao_boxes(True, 1608),
        "Padaria: estante com galões de água no lugar do pão", ("x", "y"))
    obj("vitrine_padaria", 1, 2, 1, Z_VITRINE_PAD, vitrine_padaria_boxes(), "Padaria: balcão-vitrine vazio (farelo)", ("x", "y"))
    obj("mesa_farinha", 1, 2, 2, 28, mesa_farinha_boxes(), "Padaria: mesa de trabalho com farinha, rolo e massa seca")
    obj("sacos_farinha", 1, 1, 1, 23, sacos_farinha_boxes(), "Padaria: sacos de farinha empilhados")
    # mercearia
    obj("gondola_garrafas", 1, 3, 1, 46, gondola_garrafas_boxes(),
        "Mercearia: gôndola saqueada, só garrafas de água da torneira (rótulo azul)", ("x", "y"))
    obj("caixote_frutas", 1, 2, 1, 16, caixote_frutas_boxes(), "Mercearia: banca de caixotes, frutas podres", ("x", "y"))
    obj("balanca", 1, 1, 1, Z_BALCAO + 9, balanca_boxes(), "Mercearia: balança de prato sobre o balcão",
        elevacao=Z_BALCAO, sobre="balcao_loja", solido=False)
    # ferragens
    obj("prateleira_ferragens", 1, 2, 1, 64, prateleira_ferragens_boxes(), "Ferragens: estante de aço com tintas, caixas e corda",
        ("x", "y"))
    obj("prateleira_ferragens_vazia", 1, 2, 1, 64, prateleira_ferragens_boxes(True, 1609), "Ferragens: estante saqueada",
        ("x", "y"))
    obj("painel_ferramentas", 1, 2, 1, 62, painel_ferramentas_boxes, "Ferragens: painel perfurado com o contorno das "
        "ferramentas que levaram (cadeado, corrente); na parede", ("x", "y"), solido=False, elevacao=18)
    obj("carretel", 1, 1, 1, 34, carretel_boxes(), "Ferragens: suporte de carretéis vazios (corrente e cabo acabaram)")
    obj("latas_tinta", 2, 1, 1, 14, latas_tinta_boxes(), "Ferragens: latas de tinta empilhadas", solido=False)
    # faca (item)
    obj("faca_chao", 1, 1, 1, 2, faca_chao_boxes(), "Faca de cozinha no chão (item; ao longo de L)", ("x", "y"), solido=False)


def write_icones(pasta, previa=None):
    """Ícone de inventário da faca de cozinha (T-133): 16 e 32 px, fundo transparente."""
    os.makedirs(pasta, exist_ok=True)
    out = {}
    for n in (16, 32):
        im = icone_faca(n)
        im.save(os.path.join(pasta, f"faca_cozinha_{n}.png"), optimize=False)
        out[n] = im
    if previa:
        os.makedirs(previa, exist_ok=True)
        bg = Image.new("RGBA", (16 * 8 + 32 * 8 + 24, 32 * 8 + 16), (40, 38, 34, 255))
        bg.alpha_composite(out[16].resize((128, 128), Image.NEAREST), (8, 8))
        bg.alpha_composite(out[32].resize((256, 256), Image.NEAREST), (144, 8))
        bg.save(os.path.join(previa, "icone_faca_x8.png"))
    return out


# --- prévias do centro (T-133) ---

def _loja(s, loja, i0, j0, w, d, frente=None, lado=None, telhado=True, toldo=(), letreiro=None, ladoesq=True):
    """Prédio comercial: fachada na linha j0 + d (frente), lateral direita em i0 + w, laje, toldos e letreiro."""
    cfg = LOJAS[loja]
    frente, lado = frente or {}, lado or {}
    for i in range(i0, i0 + w):
        s.put(f"parede_{loja}_ext_lisa_x", i, j0)
        s.put(f"parede_{loja}_ext_{frente.get(i, 'lisa')}_x", i, j0 + d)
    for j in range(j0, j0 + d):
        if ladoesq:
            s.put(f"parede_{loja}_ext_lisa_y", i0, j)
        s.put(f"parede_{loja}_ext_{lado.get(j, 'lisa')}_y", i0 + w, j)
    s.put(f"canto_{loja}_ext", i0 + w, j0 + d)
    if telhado:
        nome = "telhado_centro_sobrado" if cfg["altura"] > CENTRO_H1 else "telhado_centro_terrea"
        for i in range(i0, i0 + w):
            for j in range(j0, j0 + d):
                s.put(nome + ("_b" if rnd(i, j, 1610) < 0.12 else ""), i, j)
    for i, ras in toldo:
        s.put(f"toldo_{loja}{'_rasgado' if ras else ''}_x", i, j0 + d)
    if letreiro is not None:
        s.put(f"letreiro_{loja}_x", letreiro, j0 + d)


def scene_centro(manifest, imgs, repo):
    """Praça do Relógio: as 5 fachadas de frente para a praça, calçada larga, rua com faixa, semáforo,
    ônibus de evacuação, ponto, banca; a praça com relógio, chafariz, canteiros e bancos; Rua das Pedras."""
    s = Scene(manifest, imgs, repo)
    W, H = 72, 48
    J = 9  # linha das fachadas
    s.ground("chao_calcada_centro", 0, 0, W, J)
    s.ground(["chao_calcada_centro", "chao_calcada_centro", "chao_calcada_centro_b"], 0, J, W, J + 5, 1611)
    s.ground("chao_calcada_meiofio_x", 0, J + 5, 60, J + 6)
    asf = ["chao_asfalto_a", "chao_asfalto_b", "chao_asfalto_c", "chao_asfalto_e", "chao_asfalto_bueiro"]
    s.ground(asf, 0, J + 6, 60, J + 15, 1612, (0.8, 0.08, 0.06, 0.04, 0.02))
    s.ground("chao_asfalto_faixa_trac_x", 0, J + 10, 60, J + 11)
    s.ground("chao_faixa_pedestre_x", 52, J + 6, 56, J + 15)
    s.ground(["chao_paralelepipedo", "chao_paralelepipedo", "chao_paralelepipedo_b"], 60, J + 5, W, H, 1613)
    s.ground(["chao_calcada_centro", "chao_calcada_centro_b"], 0, J + 15, 60, J + 17, 1614, (0.8, 0.2))
    s.ground(["chao_praca", "chao_praca", "chao_praca", "chao_praca_b"], 0, J + 17, 58, H, 1615)
    s.ground(["chao_calcada_centro", "chao_calcada_centro_b"], 58, J + 15, 60, H, 1616, (0.8, 0.2))
    # fachadas (i, largura): lareira 1..11, lanchonete 11..21, padaria 21..29, mercearia 29..39, ferragens 39..48
    _loja(s, "lareira", 1, J - 6, 10, 6, {2: "janela", 3: "vitrine", 4: "vitrine", 5: "porta", 6: "vitrine", 7: "vitrine",
                                           8: "vitrine_quebrada", 9: "janela"},
          toldo=[(i, False) for i in range(3, 9)], letreiro=3)
    _loja(s, "lanchonete_relogio", 11, J - 6, 10, 6, {12: "vitrine", 13: "vitrine", 14: "vitrine", 15: "porta",
                                                       16: "vitrine", 17: "vitrine", 18: "vitrine", 19: "lisa"},
          toldo=[(i, i == 17) for i in range(12, 19)], letreiro=12, ladoesq=False)
    _loja(s, "padaria", 21, J - 6, 8, 6, {22: "vitrine", 23: "vitrine", 24: "porta_aberta", 25: "vitrine", 26: "tabuas",
                                           27: "janela"}, toldo=[(i, False) for i in range(22, 27)], letreiro=22,
          ladoesq=False)
    _loja(s, "mercearia", 29, J - 6, 10, 6, {30: "vitrine", 31: "vitrine_cartaz", 32: "grade", 33: "grade", 34: "grade",
                                              35: "vitrine_quebrada", 36: "vitrine", 37: "lisa"},
          toldo=[(i, i == 31) for i in range(30, 37)], letreiro=31, ladoesq=False)
    _loja(s, "ferragens", 39, J - 6, 9, 6, {40: "vitrine", 41: "vitrine", 42: "porta_arrombada", 43: "vitrine_quebrada",
                                             44: "vitrine", 45: "janela", 46: "porta_fundos"}, lado={5: "janela"},
          letreiro=40, ladoesq=False)
    for nome, i, j in (("decal_cacos_vitrine", 8, J), ("decal_cacos_vitrine", 35, J), ("decal_cacos_vitrine", 42, J + 1),
                       ("decal_jornais", 50, J + 2), ("decal_lixo_a", 20, J + 2), ("decal_papeis", 27, J + 3),
                       ("decal_folhas", 4, J + 19), ("decal_jornais", 30, J + 20), ("decal_rachadura_a", 24, J + 7)):
        s.put(nome, i, j)
    s.put("sacos_lixo", 19, J + 1)
    s.put("saco_lixo", 28, J + 1)
    s.put("lixeira_tombada_x", 47, J + 2)
    s.put("banca_jornal_x", 50, J - 1)
    s.put("semaforo_y", 57, J + 2)
    s.put("semaforo_x", 59, J + 15)
    s.put("poste_rua_x", 9, J + 3)
    s.put("poste_rua_x", 37, J + 3)
    s.put("hidrante", 47, J + 4)
    s.put("placa_rua_pedras_x", 61, J + 3)
    s.put("placa_delegacia_y", 69, J + 6)
    # rua: ônibus de evacuação, carro, ponto
    s.put("onibus_x", 18, J + 6)
    s.put("carro_a_x", 4, J + 10)
    s.put("carro_policia_x", 40, J + 11)
    for nome, i, j in (("mala_tombada", 36, J + 13), ("bolsa_viagem", 34, J + 16), ("mala_tombada_b", 31, J + 15),
                       ("carrinho_bebe_x", 37, J + 16)):
        s.put(nome, i, j)
    s.put("ponto_onibus_x", 24, J + 15)
    s.put("placa_embarque_x", 30, J + 15)
    # praça
    s.put("relogio_praca", 28, J + 26)
    s.put("chafariz", 12, J + 23)
    s.put("canteiro_praca", 40, J + 21)
    s.put("canteiro_praca_flores", 44, J + 30)
    s.put("canteiro_praca", 4, J + 31)
    s.put("banco_praca_jornal_x", 22, J + 21)
    s.put("banco_praca_x", 33, J + 21)
    s.put("banco_praca_y", 20, J + 28)
    s.put("banco_praca_x", 34, J + 32)
    s.put("placa_praca_relogio_x", 2, J + 17)
    for k, (i, j) in enumerate(((50, J + 20), (8, J + 19), (52, J + 33), (18, J + 35))):
        s.put(("arvore_c", "arvore_a", "arvore_d")[k % 3], i, j)
    s.actor(26.5, J + 23.5)
    return s


def scene_int_lareira(manifest, imgs, repo):
    """Restaurante Lareira por dentro: salão (mesas postas, lareira, vitrine e porta de vidro à esquerda)
    e cozinha no fundo (fogão com panela, bancadas, geladeira, a faca na barra magnética e o quadro)."""
    s = Scene(manifest, imgs, repo)
    p = _int_casa(s, "lareira", 0, 0, 16, 12,
                  [("chao_cozinha", 0, 0, 16, 5), ("chao_restaurante", 0, 5, 16, 12)],
                  {i: "azulejo" for i in range(16)} | {12: "azulejo_janela_dia"},
                  {0: "azulejo", 1: "azulejo", 2: "azulejo", 3: "azulejo", 4: "azulejo", 5: "lisa", 6: "lisa",
                   7: "vitrine_dia", 8: "vitrine_dia", 9: "porta_vidro", 10: "vitrine_dia", 11: "vitrine_dia"},
                  [("x", 5, 0, 16, (10,))])
    p("geladeira_x", 0, 0)
    p("faca_parede_x", 3, 0)
    p("quadro_cozinha_x", 4, 0)
    for i in (2, 3, 4):
        p("bancada_inox_x", i, 0)
    p("fogao_x", 5, 0)
    p("fogao_x", 6, 0)
    p("chapa_x", 7, 0)
    p("pia_cozinha_x", 9, 0)
    p("pratos_sujos", 2, 0)
    p("prateleira_cozinha_x", 13, 0)
    p("bancada_inox_x", 11, 3)
    p("bancada_inox_x", 12, 3)
    p("decal_manchas", 6, 2)
    p("lareira_tijolo_y", 0, 5)
    p("mesa_posta", 3, 6)
    p("mesa_posta", 9, 6)
    p("mesa_posta_b_x", 12, 9)
    p("mesa_posta_b_y", 6, 9)
    p("bilhete", 2, 9)
    s.actor(10.5, 10.5)
    return s


def scene_int_lojas_a(manifest, imgs, repo):
    """Lanchonete do Relógio (balcão, banquinhos, cabines, xícaras e caderno, relógio na parede) e
    Padaria Aurora (forno, estantes com galões, balcão-vitrine vazio, farinha com pegadas)."""
    s = Scene(manifest, imgs, repo)
    p = _int_casa(s, "lanchonete_relogio", 0, 0, 13, 10, [("chao_lanchonete", 0, 0, 13, 10)],
                  {1: "lisa", 9: "azulejo_porta_aberta", 10: "azulejo", 11: "azulejo", 12: "azulejo"},
                  {j: ("porta_vidro" if j == 6 else "vitrine_dia") for j in range(3, 10)} | {0: "lisa", 1: "lisa", 2: "lisa"})
    p("menu_parede_x", 2, 0)
    p("relogio_parede_x", 6, 0)
    p("maquina_cafe", 7, 3)
    for i in range(3, 9):
        p("balcao_x", i, 3)
    p("balcao_ponta_x", 9, 3)
    p("caixa_registradora", 4, 3)
    p("caderno_balcao", 5, 3)
    p("xicaras_balcao", 6, 3)
    p("vitrine_tortas", 8, 3)
    for i in (3, 5, 7):
        p("banquinho", i, 5)
    p("cabine_x", 9, 7)
    p("cabine_rasgada_x", 5, 8)
    p("jukebox", 12, 5)
    p("telefone_parede_x", 1, 0)
    p("decal_sujeira", 3, 6)
    s.actor(7.5, 7.5)
    q = _int_casa(s, "padaria", 16, 0, 12, 10, [("chao_padaria", 0, 0, 12, 10)],
                  {4: "azulejo", 5: "azulejo", 6: "azulejo", 7: "azulejo", 8: "azulejo", 10: "porta"},
                  {j: ("porta_vidro" if j == 6 else "vitrine_dia") for j in range(4, 10)} | {0: "lisa", 1: "lisa", 2: "lisa", 3: "lisa"})
    q("prateleira_pao_galoes_x", 0, 0)
    q("prateleira_pao_x", 2, 0)
    q("forno_padaria_x", 4, 0)
    q("sacos_farinha", 8, 0)
    q("sacos_farinha", 9, 0)
    q("prateleira_pao_galoes_y", 0, 2)
    q("mesa_farinha", 8, 3)
    for i in range(3, 7, 2):
        q("vitrine_padaria_x", i, 4)
    q("decal_farinha", 5, 6)
    q("mesa", 10, 7)
    q("bilhete", 9, 8)
    s.actor(16 + 6.5, 8.5)
    return s


def scene_int_lojas_b(manifest, imgs, repo):
    """Mercearia da Praça (gôndolas saqueadas e de garrafas da torneira, caixotes, balcão com balança) e
    Ferragens Kell (estantes, painel vazio, carretéis, balcão com caixa; escritório com o rádio)."""
    s = Scene(manifest, imgs, repo)
    p = _int_casa(s, "mercearia", 0, 0, 13, 10, [("chao_mercearia", 0, 0, 13, 10)], {11: "porta"},
                  {j: ("porta_vidro" if j == 6 else "vitrine_dia") for j in range(3, 10)} | {0: "lisa", 1: "lisa", 2: "lisa"})
    p("prateleira_cozinha_x", 1, 0)
    p("caixas_pilha", 4, 0)
    p("caixote_frutas_x", 6, 0)
    p("caixote_frutas_x", 8, 0)
    p("gondola_garrafas_x", 3, 3)
    p("gondola_saqueada_x", 3, 6)
    p("gondola_tombada_x", 8, 5)
    for i in (9, 10):
        p("balcao_loja_x", i, 8)
    p("balanca", 9, 8)
    p("caixa_loja", 10, 8)
    p("decal_mercadoria", 6, 7)
    p("decal_mercadoria_b", 1, 4)
    s.actor(7.5, 8.8)
    q = _int_casa(s, "ferragens", 16, 0, 14, 10,
                  [("chao_concreto", 0, 0, 14, 10), ("chao_escritorio", 9, 0, 14, 4)],
                  {11: "janela_dia"}, {j: ("porta_vidro" if j == 7 else "vitrine_dia") for j in range(4, 10)} |
                  {0: "lisa", 1: "lisa", 2: "lisa", 3: "lisa"}, [("y", 9, 0, 4, (2,)), ("x", 4, 9, 14, ())])
    q("prateleira_ferragens_x", 0, 0)
    q("prateleira_ferragens_vazia_x", 2, 0)
    q("painel_ferramentas_x", 4, 0)
    q("carretel", 6, 0)
    q("carretel", 7, 0)
    q("prateleira_ferragens_vazia_y", 0, 2)
    q("latas_tinta", 3, 3)
    for i in range(4, 8):
        q("balcao_loja_x", i, 6)
    q("caixa_loja", 5, 6)
    q("decal_papeis", 3, 8)
    q("mesa_escritorio_x", 10, 1)
    q("radio_comunicacao_x", 11, 1)
    q("cadeira_escritorio_x", 11, 2)
    q("arquivo_aberto_x", 13, 0)
    q("quadro_avisos_x", 12, 0)
    s.actor(16 + 7.5, 8.5)
    return s


def folha_centro(manifest, imgs, paredes=False):
    m = dict(manifest)
    m["pecas"] = [p for p in manifest["pecas"] if p.get("tarefa") == "T-133" and
                  (p["grupo"] == "parede") == paredes and (not paredes or p["nome"].endswith("_x") or "canto" in p["nome"])]
    return sheet(m, imgs)


def main():
    repo = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--saida", default=os.path.join(repo, "assets", "tiles", "iso"))
    ap.add_argument("--paleta", default=os.path.join(repo, "art-source", "iso", "tiles"))
    ap.add_argument("--previa", default=None)
    ap.add_argument("--icones", default=os.path.join(repo, "assets", "ui", "itens"),
                    help="pasta dos ícones de inventário (T-133: faca de cozinha)")
    ap.add_argument("--posto", default=None, help="nome do posto (2 palavras = 2 linhas); padrão: TEXTO_POSTO")
    ap.add_argument("--igreja", default=None, help='texto do quadro da igreja (linhas separadas por "|"); padrão: TEXTO_IGREJA')
    ap.add_argument("--placa-halden", default=None,
                    help='texto da placa da cerca (linhas separadas por "|"); padrão: TEXTO_PLACA_HALDEN')
    a = ap.parse_args()
    if a.posto:
        global TEXTO_POSTO
        TEXTO_POSTO = a.posto.upper()
    if a.igreja:
        global TEXTO_IGREJA
        TEXTO_IGREJA = a.igreja.upper()
    if a.placa_halden:
        global TEXTO_PLACA_HALDEN
        TEXTO_PLACA_HALDEN = a.placa_halden.upper()
    manifest, imgs = build(a.saida)
    write_gpl(a.paleta)
    write_icones(a.icones, a.previa)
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
        # T-070: floresta
        sf = scene_floresta(manifest, imgs, repo)
        img5, org5 = sf.render()
        save_preview(img5, org5, a.previa, "floresta_trilha", [(13, 31, 320, 200), (44, 9, 520, 320), (24, 27, 420, 260)])
        sm = scene_manutencao(manifest, imgs, repo)
        img6, org6 = sm.render()
        save_preview(img6, org6, a.previa, "floresta_manutencao", [(9, 8, 360, 260), (21, 15, 300, 200)])
        img7, org7 = sm.render(lambda n: n.startswith("telhado") or "_ext_" in n or n.startswith("canto_"))
        save_preview(img7, org7, a.previa, "floresta_manutencao_corte", [(9, 6, 300, 200)])
        se = scene_estrada_servico(manifest, imgs, repo)
        img8, org8 = se.render()
        save_preview(img8, org8, a.previa, "floresta_estrada", [(15, 19, 420, 260), (6, 7, 400, 280)])
        folha_floresta(manifest, imgs).save(os.path.join(a.previa, "folha_floresta_x2.png"))
        # T-078: interiores (mapas próprios, decisão 44)
        for nome, sc, crops in (
                ("int_lanchonete", scene_int_lanchonete(manifest, imgs, repo), [(5, 4, 420, 260), (8, 12, 420, 260), (21, 3, 360, 220)]),
                ("int_lanchonete_corte", scene_int_lanchonete(manifest, imgs, repo, False), [(6, 3, 420, 260), (18, 3, 360, 220)]),
                ("int_motel", scene_int_motel(manifest, imgs, repo), [(18, 11, 480, 260), (7, 17, 360, 220)]),
                ("int_motel_corte", scene_int_motel(manifest, imgs, repo, False), [(20, 4, 420, 260), (8, 4, 420, 260), (31, 4, 360, 240)]),
                ("int_manutencao", scene_int_manutencao(manifest, imgs, repo), [(5, 4, 360, 240)])):
            im, org = sc.render()
            save_preview(im, org, a.previa, nome, crops)
        folha_interiores(manifest, imgs).save(os.path.join(a.previa, "folha_interiores_x2.png"))
        # T-084: entrada de Ashford, posto e loja (interior com o homem ferido)
        sp = scene_posto(manifest, imgs, repo)
        for nome, sc, crops, skip in (
                ("entrada_ashford", scene_entrada(manifest, imgs, repo), [(14, 20, 520, 320), (40, 18, 520, 320)], None),
                ("posto", sp, [(11, 18, 520, 340), (33, 8, 480, 320), (3, 27, 260, 260)], None),
                ("posto_sem_cobertura", sp, [(11, 18, 460, 300)],
                 lambda n: n.startswith("cobertura") or n.startswith("telhado")),
                ("int_posto", scene_int_posto(manifest, imgs, repo), [(10, 9, 440, 280), (15, 9, 300, 200)], None),
                ("int_posto_corte", scene_int_posto(manifest, imgs, repo, False), [(16, 2, 340, 220), (7, 2, 340, 220)], None)):
            im, org = sc.render(skip) if skip else sc.render()
            save_preview(im, org, a.previa, nome, crops)
        folha_posto(manifest, imgs).save(os.path.join(a.previa, "folha_posto_x2.png"))
        # T-094: bairro (ruas do M6) e igreja por fora
        sb, sq, sg = scene_bairro(manifest, imgs, repo), scene_quintais(manifest, imgs, repo), scene_igreja(manifest, imgs, repo)
        telhados = lambda n: n.startswith("telhado") or n.startswith("varanda_cobertura") or n.startswith("chamine")
        for nome, sc, crops, skip in (
                ("bairro_rua", sb, [(8, 20, 480, 320), (25, 22, 520, 340), (42, 20, 480, 320), (56, 20, 420, 300),
                                    (26, 32, 420, 240)], None),
                ("bairro_rua_sem_telhado", sb, [(25, 20, 520, 320)], telhados),
                ("bairro_quintais", sq, [(8, 26, 480, 320), (26, 27, 480, 320), (45, 27, 520, 340)], None),
                ("igreja", sg, [(21, 22, 560, 520), (24, 28, 420, 260)], None)):
            im, org = sc.render(skip) if skip else sc.render()
            save_preview(im, org, a.previa, nome, crops)
        folha_bairro(manifest, imgs).save(os.path.join(a.previa, "folha_bairro_x2.png"))
        # T-095: interiores das casas e da igreja
        for nome, sc, crops in (
                ("int_casas_a", scene_int_casas_a(manifest, imgs, repo), [(5, 4, 460, 300), (22, 5, 460, 300)]),
                ("int_casas_b", scene_int_casas_b(manifest, imgs, repo), [(4, 4, 420, 280), (20, 5, 460, 300)]),
                ("int_casas_c", scene_int_casas_c(manifest, imgs, repo), [(5, 4, 440, 280), (20, 4, 420, 280)]),
                ("int_casas_d", scene_int_casas_d(manifest, imgs, repo), [(5, 4, 440, 280), (20, 4, 400, 260)]),
                ("int_igreja", scene_int_igreja(manifest, imgs, repo), [(7, 3, 520, 360), (12, 12, 520, 360),
                                                                         (14, 3, 300, 220)])):
            im, org = sc.render()
            save_preview(im, org, a.previa, nome, crops)
        folha_casas(manifest, imgs).save(os.path.join(a.previa, "folha_casas_x2.png"))
        folha_paredes_casas(manifest, imgs).save(os.path.join(a.previa, "folha_paredes_casas_x2.png"))
        # T-133: centro (praça, fachadas, interiores das lojas, faca)
        sc = scene_centro(manifest, imgs, repo)
        sem_telhado = lambda n: n.startswith("telhado")
        for nome, scn, crops, skip in (
                ("centro_praca", sc, [(6, 10, 520, 360), (17, 10, 520, 360), (26, 10, 480, 340), (35, 10, 520, 360),
                                      (44, 10, 480, 340), (27, 22, 560, 300), (26, 34, 560, 360)], None),
                ("centro_praca_sem_telhado", sc, [(25, 8, 640, 360)], sem_telhado),
                ("int_lareira", scene_int_lareira(manifest, imgs, repo), [(4, 3, 440, 280), (8, 8, 480, 300)], None),
                ("int_lojas_a", scene_int_lojas_a(manifest, imgs, repo), [(6, 4, 420, 280), (22, 4, 420, 280)], None),
                ("int_lojas_b", scene_int_lojas_b(manifest, imgs, repo), [(6, 4, 420, 280), (23, 4, 440, 280)], None)):
            im, org = scn.render(skip) if skip else scn.render()
            save_preview(im, org, a.previa, nome, crops)
        folha_centro(manifest, imgs).save(os.path.join(a.previa, "folha_centro_x2.png"))
        folha_centro(manifest, imgs, True).save(os.path.join(a.previa, "folha_paredes_centro_x2.png"))
        print(f"prévias em {a.previa}")


if __name__ == "__main__":
    main()
