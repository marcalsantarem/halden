"""Kit de tiles isométricos provisórios: estrada, lanchonete e motel (T-051, decisões 2 e 32).

Gera, só por código (Python + Pillow), as peças do kit listado em docs/arte-kit-iso.md:
chão, paredes em blocos e objetos, na projeção 2:1 do protótipo (src/match/iso/iso_math.gd):
um ponto do mundo (x, y) vai para a tela em (x - y, (x + y) / 2); a altura z sobe z px.
Grade do mundo de 16 px: cada célula vira um losango de 32 x 16 px.

Cada peça é um conjunto de caixas no mundo, renderizado pixel a pixel (raio da câmera
(1, 1, 1) em x, y, z), com profundidade x + y + z. Cores só da paleta da região
(PALETA, ~32 cores com os tons base dos personagens); luz do alto à esquerda: tampa e face
esquerda (+y) no tom da rampa, face direita (+x) um tom abaixo.

Saída:
  assets/tiles/iso/<peca>.png          uma imagem por peça (provisório)
  assets/tiles/iso/kit_iso.json        manifesto: tamanho, âncora, células, altura, camada...
  art-source/iso/tiles/paleta_estrada_lanchonete_motel.gpl   paleta para o Aseprite
  --previa <pasta>: montagem da estrada com as fachadas (x3), corte sem paredes da frente
                    e folha com todas as peças

Âncora: pixel da imagem onde cai o canto do mundo (0, 0) da área da peça (vértice de cima
do losango da primeira célula). No jogo: posição = to_screen(origem da célula), offset = -âncora.

Determinístico: mesma entrada, mesma saída.

Uso: python3 -I scripts/art/iso/gerar_tiles_iso.py [--saida <pasta>] [--paleta <pasta>]
                                                    [--previa <pasta>]
"""
import argparse
import json
import math
import os
import sys

sys.dont_write_bytecode = True

from PIL import Image, ImageDraw  # noqa: E402

CELL = 16  # célula do mundo (px)
TILE_W, TILE_H = 32, 16  # losango do chão na tela
WALL_H = 64  # altura da parede (px de tela)
WALL_T = 4  # espessura da parede (px do mundo)
DOOR_H = 52  # altura do vão da porta
OUTLINE = "1a1814"

# Paleta da região (32 cores). Marcadas com * as que não existem nos personagens.
PALETA = [
    ("contorno", "1a1814"),
    ("asfalto 0", "222220"), ("asfalto 1", "2c2c29"), ("asfalto 2", "363632"),
    ("concreto 0", "46433c"), ("concreto 1", "57554d"), ("concreto 2", "7f7c69"),
    ("concreto 3", "9d9a85"), ("concreto 4", "b9b6a0"),
    ("terra 0", "2c2620"), ("terra 1", "443d33"), ("terra 2", "62594c"), ("terra 3", "8b8270"),
    ("madeira 1", "463126"), ("madeira 2", "593f30"), ("madeira 3", "6e4c36"),
    ("oliva 0", "2d2e21"), ("oliva 1", "393a2a"), ("oliva 2", "484734"), ("oliva 3", "5f5d46"),
    ("azul 0", "272d31"), ("azul 1", "374246"), ("azul 2", "4a575b"), ("azul 3", "617074"),
    ("teal 0", "3f4b49"), ("teal 1", "54635f"), ("teal 2", "6a7b76"), ("teal 3", "82958f"),
    ("ambar 0*", "7a6230"), ("ambar 1*", "a8873e"), ("ambar 2*", "d4b25a"),
    ("branco sujo*", "dcd8c4"),
]
# Rampas (escuro -> claro), todas dentro da PALETA. Sem vermelho (só sangue e olhos).
RAMPS = {
    "asfalto": ["222220", "2c2c29", "363632", "46433c"],
    "concreto": ["46433c", "57554d", "7f7c69", "9d9a85", "b9b6a0"],
    "terra": ["2c2620", "443d33", "62594c", "8b8270"],
    "madeira": ["2c2620", "463126", "593f30", "6e4c36"],
    "oliva": ["2d2e21", "393a2a", "484734", "5f5d46"],
    "azul": ["272d31", "374246", "4a575b", "617074"],
    "teal": ["3f4b49", "54635f", "6a7b76", "82958f"],
    "ambar": ["7a6230", "a8873e", "d4b25a"],
    "claro": ["9d9a85", "b9b6a0", "dcd8c4"],
}
FACE_ADJ = {"top": 0, "fy": 0, "fx": -1}  # face direita (+x) um tom abaixo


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


def top(k, ramp, lvl):
    """Tom da rampa, um acima na tampa (k == 'top')."""
    return (ramp, lvl + 1 if k == "top" else lvl)


# --------------------------------------------------------------------------------------
# Renderização
# --------------------------------------------------------------------------------------

class Box:
    """Caixa em coordenadas locais da peça: L (comprimento), A (largura), z (altura).
    mat(k, L, A, z) -> (rampa, nível) ou None; k em 'top', 'side' (normal +A), 'end' (normal +L)."""

    def __init__(self, l0, a0, z0, l1, a1, z1, mat):
        self.l0, self.a0, self.z0, self.l1, self.a1, self.z1 = l0, a0, z0, l1, a1, z1
        self.mat = mat if callable(mat) else (lambda k, L, A, z, m=mat: top(k, *m))


def render(boxes, nl, na, height, orient="x"):
    """Imagem RGBA da peça com área de nl x na células (local) e altura máxima height.
    orient 'x': L = x do mundo; 'y': L = y do mundo (peça girada)."""
    cw, ch = (nl, na) if orient == "x" else (na, nl)
    W, H = CELL * (cw + ch), CELL // 2 * (cw + ch) + height
    ax, ay = CELL * ch, height
    col = [[None] * W for _ in range(H)]
    dep = [[-1e9] * W for _ in range(H)]
    for b in boxes:
        if orient == "x":
            x0, y0, x1, y1 = b.l0, b.a0, b.l1, b.a1
        else:
            x0, y0, x1, y1 = b.a0, b.l0, b.a1, b.l1
        z0, z1 = b.z0, b.z1
        sxs = [x - y for x in (x0, x1) for y in (y0, y1)]
        sys_ = [(x + y) / 2 - z for x in (x0, x1) for y in (y0, y1) for z in (z0, z1)]
        px0, px1 = max(0, math.floor(ax + min(sxs))), min(W, math.ceil(ax + max(sxs)))
        py0, py1 = max(0, math.floor(ay + min(sys_))), min(H, math.ceil(ay + max(sys_)))
        for py in range(py0, py1):
            sy = py + 0.5 - ay
            for px in range(px0, px1):
                sx = px + 0.5 - ax
                hits = []
                s = sy + z1  # tampa
                x, y = s + sx / 2, s - sx / 2
                if x0 <= x < x1 and y0 <= y < y1:
                    hits.append(("top", x, y, z1))
                x = sx + y1  # face +y
                z = (x + y1) / 2 - sy
                if x0 <= x < x1 and z0 <= z < z1:
                    hits.append(("fy", x, y1 - 0.001, z))
                y = x1 - sx  # face +x
                z = (x1 + y) / 2 - sy
                if y0 <= y < y1 and z0 <= z < z1:
                    hits.append(("fx", x1 - 0.001, y, z))
                for face, x, y, z in hits:
                    d = x + y + z
                    if d <= dep[py][px]:
                        continue
                    if orient == "x":
                        L, A = x, y
                        k = {"top": "top", "fy": "side", "fx": "end"}[face]
                    else:
                        L, A = y, x
                        k = {"top": "top", "fy": "end", "fx": "side"}[face]
                    c = b.mat(k, L, A, z)
                    if c is None:
                        continue
                    ramp = RAMPS[c[0]]
                    lvl = max(0, min(len(ramp) - 1, c[1] + FACE_ADJ[face]))
                    col[py][px] = ramp[lvl]
                    dep[py][px] = d
    return col, (ax, ay), (cw, ch)


def outline(col):
    """Contorno interno: pixel opaco vizinho (4) de transparente vira OUTLINE."""
    H, W = len(col), len(col[0])
    out = [row[:] for row in col]
    for y in range(H):
        for x in range(W):
            if col[y][x] is None:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < W and 0 <= ny < H and col[ny][nx] is None:
                    out[y][x] = OUTLINE
                    break
    return out


def to_image(col):
    H, W = len(col), len(col[0])
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()
    for y in range(H):
        for x in range(W):
            if col[y][x] is not None:
                px[x, y] = rgb(col[y][x]) + (255,)
    return img


# --------------------------------------------------------------------------------------
# Chão (1 célula, tampa de altura 0)
# --------------------------------------------------------------------------------------

def floor_asfalto(seed, crack=False):
    def m(k, L, A, z):
        i, j = int(L), int(A)
        if crack:
            # rachadura: linha quebrada de (2, 4) a (14, 12); mancha de óleo
            t = (L - 2) / 12
            if 0 <= t <= 1 and abs(A - (4 + 8 * t + 1.5 * math.sin(t * 9))) < 0.6:
                return ("asfalto", 0)
            if (L - 11) ** 2 + ((A - 4) * 1.4) ** 2 < 6 and rnd(i, j, 9) < 0.8:
                return ("asfalto", 0)
        r = rnd(i, j, seed)
        if r < 0.08:
            return ("asfalto", 0)
        if r > 0.94:
            return ("asfalto", 2)
        return ("asfalto", 1)
    return m


def floor_faixa(color, dashed):
    base = floor_asfalto(3)

    def m(k, L, A, z):
        i, j = int(L), int(A)
        if 6.5 <= A < 9.5 and (not dashed or 2 <= L < 12):
            if rnd(i, j, 21) < 0.15:  # desgaste
                return ("asfalto", 2)
            return ("ambar", 1) if color == "amarela" else ("concreto", 3)
        return base(k, L, A, z)
    return m


def floor_calcada(k, L, A, z):
    i, j = int(L), int(A)
    if L < 1 or A < 1:
        return ("concreto", 1)  # junta entre placas
    if abs(L - A - 3) < 0.5 and 4 < L < 13:  # trinca
        return ("concreto", 1)
    r = rnd(i, j, 5)
    if r < 0.1:
        return ("concreto", 3)
    if r > 0.95:
        return ("concreto", 1)
    return ("concreto", 2)


def floor_terra(k, L, A, z):
    r = rnd(int(L), int(A), 6)
    if 0.5 < r < 0.53:
        return ("terra", 3)
    if r < 0.15:
        return ("terra", 2)
    if r > 0.92:
        return ("terra", 0)
    return ("terra", 1)


def floor_grama(k, L, A, z):
    r = rnd(int(L), int(A), 7)
    if 0.4 < r < 0.45:
        return ("oliva", 3)
    if r < 0.22:
        return ("oliva", 2)
    if r > 0.85:
        return ("oliva", 0)
    return ("oliva", 1)


def floor_cascalho(k, L, A, z):
    r = rnd(int(L), int(A), 8)
    if 0.5 < r < 0.58:
        return ("terra", 3)
    if r < 0.25:
        return ("concreto", 2)
    if r > 0.8:
        return ("concreto", 0)
    return ("concreto", 1)


def floor_lanchonete(k, L, A, z):
    i, j = int(L), int(A)
    dark = (int(L // 8) + int(A // 8)) % 2 == 0
    r = rnd(i, j, 10)
    if dark:
        return ("asfalto", 2) if r < 0.06 else ("asfalto", 1)
    if r < 0.12:
        return ("concreto", 2)  # sujeira
    return ("concreto", 3)


def floor_carpete(k, L, A, z):
    i, j = int(L), int(A)
    if (L - 11) ** 2 + (A - 5) ** 2 < 7:  # mancha
        return ("oliva", 0)
    if (i + j) % 8 == 0 or (i - j) % 8 == 0:
        return ("oliva", 2)
    return ("oliva", 0) if rnd(i, j, 11) < 0.07 else ("oliva", 1)


def floor_vaga(k, L, A, z):
    if 0 <= A < 2:  # linha branca de vaga na borda de cima
        return ("asfalto", 2) if rnd(int(L), int(A), 22) < 0.2 else ("concreto", 3)
    return floor_asfalto(12)(k, L, A, z)


# --------------------------------------------------------------------------------------
# Paredes (bloco de 1 célula na borda de trás da célula: L 0..16, A 0..4, z 0..64)
# --------------------------------------------------------------------------------------

def wall_lanchonete_ext(tipo):
    def m(k, L, A, z):
        if k != "side":
            return ("asfalto", 2)
        i, zi = int(L), int(z)
        if tipo == "porta" and 1.5 <= L < 14.5 and z < DOOR_H:
            if L < 3 or L >= 13 or z >= DOOR_H - 2:
                return ("concreto", 1)  # batente de alumínio
            if z < 6:
                return ("concreto", 2)  # chapa de chute
            if 26 <= z < 28 and 4 <= L < 12:
                return ("concreto", 4)  # barra de empurrar
            if 0 <= (L + z * 0.5) % 16 < 2:
                return ("azul", 2)  # reflexo
            return ("azul", 0)
        if tipo == "janela" and 1 <= L < 15 and 16 <= z < 50:
            if L < 2 or L >= 14 or z < 18 or z >= 48:
                return ("concreto", 3)
            if 0 <= (L + z * 0.5) % 18 < 2:
                return ("azul", 2)
            return ("azul", 0)
        if z >= 58:
            return ("claro", 1) if rnd(i, zi, 30) > 0.1 else ("claro", 0)
        if z >= 55:
            return ("ambar", 1)  # faixa da fachada
        if z < 14:  # tijolo
            row = zi // 4
            if zi % 4 == 0 or (i + 4 * (row % 2)) % 8 == 0:
                return ("terra", 0)
            return ("terra", 2) if rnd(i // 8, row, 31) < 0.35 else ("terra", 1)
        if z < 16:
            return ("concreto", 3)  # peitoril
        if i % 8 == 0:
            return ("teal", 0)  # junta dos painéis
        if (z < 22 and rnd(i, zi, 32) < 0.3) or rnd(i, zi, 33) < 0.05:
            return ("teal", 1)  # sujeira da chuva
        return ("teal", 2)
    return m


def wall_lanchonete_int(tipo):
    def m(k, L, A, z):
        if k != "side":
            return ("asfalto", 2)
        i, zi = int(L), int(z)
        if tipo == "porta" and 1.5 <= L < 14.5 and z < DOOR_H:
            if L < 3 or L >= 13 or z >= DOOR_H - 2:
                return ("madeira", 1)
            if (L - 8) ** 2 + (z - 38) ** 2 < 9:
                return ("azul", 2)  # visor redondo (porta da cozinha)
            return ("madeira", 3) if zi % 12 == 0 else ("madeira", 2)
        if tipo == "janela" and 1 <= L < 15 and 16 <= z < 50:
            if L < 2 or L >= 14 or z < 18 or z >= 48:
                return ("claro", 1)
            if 0 <= (L + z * 0.5) % 18 < 2:
                return ("azul", 2)
            return ("azul", 0)
        if z < 26:  # azulejo
            if i % 4 == 0 or zi % 4 == 0:
                return ("concreto", 2)
            return ("claro", 1) if (i // 4 + zi // 4) % 2 else ("claro", 0)
        if z < 28:
            return ("teal", 2)
        if z >= 61:
            return ("concreto", 3)
        return ("concreto", 1) if rnd(i, zi, 34) < 0.05 else ("concreto", 2)
    return m


def wall_motel_ext(tipo):
    def m(k, L, A, z):
        if k != "side":
            return ("madeira", 1)
        i, zi = int(L), int(z)
        if tipo == "porta" and 1.5 <= L < 14.5 and z < DOOR_H:
            if L < 3 or L >= 13 or z >= DOOR_H - 2:
                return ("concreto", 3)
            if 10 <= L < 11.5 and 24 <= z < 27:
                return ("ambar", 2)  # maçaneta
            if 7 <= L < 9 and 40 <= z < 44:
                return ("ambar", 1)  # número
            if (5 <= L < 11 and (8 <= z < 9 or 30 <= z < 31 or 34 <= z < 35 or z >= 47)) or \
                    (5 <= L < 6 and (8 <= z < 31 or 34 <= z < 47)):
                return ("teal", 0)  # almofadas
            return ("teal", 1)
        if tipo == "janela" and 2 <= L < 14 and 22 <= z < 46:
            if L < 3 or L >= 13 or z < 24 or z >= 44:
                return ("concreto", 3)
            if L < 5.5 or L >= 10.5:
                return ("oliva", 2) if i % 2 else ("oliva", 3)  # cortina
            return ("azul", 0)
        if z < 4:
            return ("concreto", 1)
        if z >= 60:
            return ("claro", 0)
        bz = (z - 4) % 6
        if bz < 1:
            return ("madeira", 0)  # sombra da tábua de cima
        if rnd(i // 3, int((z - 4) // 6), 35) < 0.08:
            return ("madeira", 1)
        return ("madeira", 3) if bz >= 5 else ("madeira", 2)
    return m


def wall_motel_int(tipo):
    def m(k, L, A, z):
        if k != "side":
            return ("madeira", 1)
        i, zi = int(L), int(z)
        if tipo == "porta" and 1.5 <= L < 14.5 and z < DOOR_H:
            if L < 3 or L >= 13 or z >= DOOR_H - 2:
                return ("madeira", 1)
            if 10 <= L < 11.5 and 24 <= z < 27:
                return ("ambar", 1)
            return ("madeira", 3) if (L < 4 or L >= 12) else ("madeira", 2)
        if tipo == "janela" and 2 <= L < 14 and 22 <= z < 46:
            if L < 3 or L >= 13 or z < 24 or z >= 44:
                return ("madeira", 2)
            if L < 5.5 or L >= 10.5:
                return ("teal", 1) if i % 2 else ("teal", 2)
            return ("azul", 0)
        if z < 4:
            return ("madeira", 1)  # rodapé
        if rnd(i, zi // 3, 36) < 0.04 or (z < 14 and rnd(i, zi, 37) < 0.1):
            return ("oliva", 1)  # manchas e mofo
        return ("oliva", 1) if i % 4 == 0 else ("oliva", 2)
    return m


WALL_MATS = {
    "lanchonete_ext": wall_lanchonete_ext,
    "lanchonete_int": wall_lanchonete_int,
    "motel_ext": wall_motel_ext,
    "motel_int": wall_motel_int,
}


def wall_boxes(material, tipo):
    return [Box(0, 0, 0, CELL, WALL_T, WALL_H, WALL_MATS[material](tipo))]


def corner_boxes(material):
    face = WALL_MATS[material]("lisa")

    def m(k, L, A, z):
        if k == "top":
            return face("top", L, A, z)
        return face("side", L if k == "side" else A, A, z)
    return [Box(0, 0, 0, WALL_T, WALL_T, WALL_H, m)]


# --------------------------------------------------------------------------------------
# Objetos (coordenadas locais em px do mundo; L comprimento, A largura)
# --------------------------------------------------------------------------------------

def car_boxes(ramp, wagon):
    def wheel(k, L, A, z):
        if k == "side" and 3 <= z < 7 and (abs(L - 20) < 2 or abs(L - 76) < 2):
            return ("concreto", 2)
        return ("asfalto", 0)

    def body(k, L, A, z):
        i, j, zi = int(L), int(A), int(z)
        if k == "top":
            return (ramp, 1) if rnd(i, j, 40) < 0.07 else (ramp, 3)
        if k == "end":  # frente
            if z < 8:
                return ("concreto", 1)
            if 10 <= z < 14 and (6 <= A < 10 or 22 <= A < 26):
                return ("claro", 2)  # faróis
            if 8 <= z < 12 and 11 <= A < 21:
                return ("asfalto", 1)  # grade
            return (ramp, 2)
        if z < 7:
            return (ramp, 0)
        if 12 <= z < 13:
            return ("concreto", 2)  # friso
        if i in (40, 62) and z >= 7:
            return (ramp, 0)  # portas
        if 13 <= z < 14 and (44 <= L < 47 or 64 <= L < 67):
            return ("concreto", 3)  # maçanetas
        if rnd(i, zi, 41) < 0.06:
            return (ramp, 1)  # lama
        return (ramp, 2)

    c0 = 10 if wagon else 28

    def cabin(k, L, A, z):
        i, zi = int(L), int(z)
        if k == "top":
            return (ramp, 1) if rnd(i, int(A), 42) < 0.1 else (ramp, 3)
        if k == "end":  # para-brisa
            if z < 19 or A < 7 or A >= 25:
                return (ramp, 2)
            return ("azul", 2) if 0 <= (A + z) % 12 < 2 else ("azul", 0)
        pillars = (c0, c0 + 1, c0 + 2, 48, 49, 67, 68, 69) if not wagon else (10, 11, 12, 30, 31, 48, 49, 67, 68, 69)
        if z < 19 or z >= 29 or i in pillars:
            return (ramp, 2)
        return ("azul", 2) if 0 <= (L + z) % 14 < 2 else ("azul", 0)

    boxes = [Box(*w, wheel) for w in (
        (14, 2, 0, 26, 5, 10), (70, 2, 0, 82, 5, 10), (14, 27, 0, 26, 30, 10), (70, 27, 0, 82, 30, 10))]
    boxes += [
        Box(4, 4, 4, 92, 28, 17, body),
        Box(92, 5, 4, 95, 27, 9, ("concreto", 2)),  # para-choque dianteiro
        Box(1, 5, 4, 4, 27, 9, ("concreto", 2)),  # para-choque traseiro
        Box(c0, 6, 17, 70, 26, 30, cabin),
    ]
    return boxes


def heightfield_boxes(seed, size, peak, log=False):
    """Monte de terra e pedras (deslizamento) em colunas de 2 x 2 px."""
    n = size // 2
    boxes = []
    for i in range(n):
        for j in range(n):
            cx, cy = (i + 0.5) * 2 - size / 2, (j + 0.5) * 2 - size / 2
            d = math.hypot(cx, cy) / (size / 2)
            h = peak * (1 - d * d) + (rnd(i, j, seed) - 0.5) * 6
            rock = rnd(i // 2, j // 2, seed + 1) < 0.1 and h > 4
            if rock:
                h += 3
            if h < 1:
                continue
            hi = int(h)

            def m(k, L, A, z, rock=rock, i=i, j=j, hi=hi):
                if rock:
                    return ("concreto", 3 if k == "top" else 1)
                if k == "top":
                    r = rnd(i, j, seed + 2)
                    lvl = 2 if hi > peak * 0.5 else 1
                    return ("terra", lvl + 1) if r < 0.2 else ("terra", lvl)
                return ("terra", 1) if int(z) % 5 else ("terra", 0)
            boxes.append(Box(2 * i, 2 * j, 0, 2 * i + 2, 2 * j + 2, hi, m))
    if log:
        def tronco(k, L, A, z):
            if k == "end":
                return ("terra", 3) if (L > 0 and (A - 12) ** 2 + (z - 20) ** 2 < 2) else ("madeira", 3)
            return ("madeira", 2) if int(L) % 5 else ("madeira", 1)
        boxes.append(Box(2, 10, 17, 30, 14, 22, tronco))
    return boxes


def balcao_boxes():
    def body(k, L, A, z):
        if k == "top":
            return ("concreto", 3)
        if z < 3:
            return ("asfalto", 1)
        if z >= 17:
            return ("concreto", 4)  # friso cromado
        return ("teal", 1) if int(L) % 8 == 0 else ("teal", 2)

    def tampo(k, L, A, z):
        if k == "top":
            return ("claro", 0) if rnd(int(L), int(A), 50) < 0.12 else ("claro", 1)
        return ("concreto", 3)
    return [Box(0, 3, 0, 16, 13, 20, body), Box(0, 2, 20, 16, 14, 23, tampo)]


def banquinho_boxes():
    return [
        Box(5, 5, 0, 11, 11, 1, ("concreto", 2)),
        Box(7, 7, 1, 9, 9, 11, ("concreto", 3)),
        Box(4, 4, 11, 12, 12, 14, lambda k, L, A, z: ("teal", 3) if k == "top" else ("teal", 1)),
    ]


def mesa_boxes():
    def tampo(k, L, A, z):
        if k != "top":
            return ("concreto", 3)
        if (L - 6) ** 2 + (A - 8) ** 2 < 5:
            return ("terra", 2)  # comida pela metade
        if (L - 6) ** 2 + (A - 8) ** 2 < 11:
            return ("claro", 2)  # prato
        if (L - 11.5) ** 2 + (A - 4.5) ** 2 < 2.5:
            return ("claro", 2)  # xícara
        if L < 2 or A < 2 or L >= 14 or A >= 14:
            return ("concreto", 4)
        return ("teal", 3)
    return [
        Box(4, 4, 0, 12, 12, 1, ("concreto", 2)),
        Box(7, 7, 1, 9, 9, 17, ("concreto", 2)),
        Box(1, 1, 17, 15, 15, 19, tampo),
    ]


Z_BALCAO = 23  # altura do tampo do balcão (itens "sobre balcão")


def caixa_boxes():
    zb = Z_BALCAO

    def corpo(k, L, A, z):
        if k == "top":
            return ("asfalto", 2)
        if k == "side" and zb + 2 <= z < zb + 6 and int(L) % 2 == 1 and int(z) % 2 == 0 and 5 <= L < 11:
            return ("concreto", 3)  # teclas
        return ("asfalto", 1)

    def gaveta(k, L, A, z):
        if k == "top":
            return ("ambar", 0) if int(L) % 3 == 0 else ("asfalto", 0)  # moedas na gaveta aberta
        return ("asfalto", 2)
    return [
        Box(4, 3, zb, 12, 10, zb + 7, corpo),
        Box(5, 4, zb + 7, 9, 7, zb + 11, lambda k, L, A, z: ("ambar", 0) if k != "top" else ("asfalto", 2)),
        Box(4, 10, zb, 12, 14, zb + 3, gaveta),
    ]


def telefone_boxes():
    zb = Z_BALCAO
    return [
        Box(5, 6, zb, 11, 11, zb + 3, lambda k, L, A, z: ("asfalto", 2 if k == "top" else 1)),
        Box(4, 6, zb + 3, 12, 8, zb + 5, ("asfalto", 0)),
    ]


def cama_boxes():
    def colchao(k, L, A, z):
        i, j = int(L), int(A)
        if k == "top":
            if L >= 18:
                return ("teal", 0) if (i - j) % 7 == 0 else ("teal", 1)  # cobertor
            return ("claro", 0) if rnd(i, j, 60) < 0.15 else ("claro", 1)
        if L >= 18 and z >= 9:
            return ("teal", 0)
        return ("claro", 0)

    def cabeceira(k, L, A, z):
        if k == "top":
            return ("madeira", 3)
        return ("madeira", 1) if int(A) % 8 == 0 or int(z) % 8 == 0 else ("madeira", 2)
    return [
        Box(0, 1, 0, 48, 31, 7, lambda k, L, A, z: ("madeira", 3 if k == "top" else 2)),
        Box(2, 2, 7, 47, 30, 13, colchao),
        Box(3, 6, 13, 13, 26, 16, lambda k, L, A, z: ("claro", 2 if k == "top" else 1)),
        Box(0, 0, 0, 3, 32, 24, cabeceira),
    ]


def criado_mudo_boxes():
    def m(k, L, A, z):
        if k == "top":
            return ("madeira", 3)
        if int(z) in (6, 12):
            return ("madeira", 1)
        if k == "side" and 9 <= z < 10 and 7 <= L < 9:
            return ("ambar", 1)
        return ("madeira", 2)
    return [Box(2, 2, 0, 14, 12, 16, m)]


def poste_boxes():
    def cabeca(k, L, A, z):
        if k != "top" and z < 94.5:
            return ("ambar", 2)  # luz de sódio
        return ("asfalto", 2)
    return [
        Box(5, 5, 0, 11, 11, 4, ("concreto", 2)),
        Box(7, 7, 4, 9, 9, 100, ("concreto", 1)),
        Box(9, 7, 97, 12, 9, 99, ("concreto", 1)),
        Box(11, 6, 93, 16, 10, 97, cabeca),
    ]


def lixeira_boxes():
    def m(k, L, A, z):
        if k == "top":
            return ("asfalto", 0) if 5 <= L < 11 and 5 <= A < 11 else ("oliva", 3)
        if z >= 12:
            return ("oliva", 3)
        return ("oliva", 1) if int(L if k == "side" else A) % 3 == 0 else ("oliva", 2)
    return [Box(4, 4, 0, 12, 12, 14, m)]


GLYPHS = {}


def glyph_on(n, cx, cy):
    """Letra abstrata 3 x 5 (texto ilegível de propósito) número n."""
    if n not in GLYPHS:
        GLYPHS[n] = [[rnd(n, x, y, 70) < 0.6 or x == 0 for x in range(3)] for y in range(5)]
    return GLYPHS[n][cy][cx]


def placa_lanchonete_boxes():
    def board(k, L, A, z):
        if k != "side":
            return ("asfalto", 2)
        if L < 2 or L >= 46 or z < 42 or z >= 62:
            return ("ambar", 1)  # néon apagado
        u, v = int(L) - 9, (61 - int(z)) // 2 - 3  # 6 letras de 4 px a partir de L = 9
        if 0 <= u < 30 and 0 <= v < 5 and u % 5 < 3 and glyph_on(u // 5, u % 5, v):
            return ("claro", 2)
        return ("teal", 1)
    return [
        Box(6, 7, 0, 8, 9, 40, ("concreto", 1)),
        Box(40, 7, 0, 42, 9, 40, ("concreto", 1)),
        Box(0, 6, 40, 48, 10, 64, board),
    ]


def placa_motel_boxes():
    def board(k, L, A, z):
        if k != "side":
            return ("asfalto", 2)
        if L < 2 or L >= 14 or z < 58 or z >= 90:
            return ("ambar", 2)
        u = int(L) - 3
        for row, z0 in enumerate((86, 74, 62)):  # 3 letras empilhadas
            v = (z0 - int(z)) // 2
            if 0 <= u < 3 and 0 <= v < 5 and glyph_on(10 + row, u, v):
                return ("claro", 2)
        return ("azul", 1)
    return [
        Box(7, 7, 0, 9, 9, 58, ("concreto", 1)),
        Box(0, 6, 56, 16, 10, 92, board),
    ]


def placa_trilha_boxes():
    def board(k, L, A, z):
        if k == "top":
            return ("madeira", 3)
        if k == "side" and ((4 <= L < 10 and 18 <= z < 20) or
                            (10 <= L < 13 and abs(z - 19) < (13 - L))):
            return ("claro", 0)  # seta
        return ("madeira", 2)
    return [
        Box(7, 7, 0, 9, 9, 22, ("madeira", 1)),
        Box(2, 6, 13, 14, 8, 24, board),
    ]


# --------------------------------------------------------------------------------------
# Catálogo
# --------------------------------------------------------------------------------------

def catalog():
    """Lista de peças: (nome, grupo, camada, prioridade, nl, na, altura, orientações,
    caixas ou textura, contorno, descrição, extras)."""
    P = []

    def floor(nome, prio, mat, desc, orients=("-",)):
        P.append(dict(nome=nome, grupo="chao", camada="chao", prioridade=prio, nl=1, na=1,
                      altura=0, orients=orients, boxes=[Box(0, 0, 0, CELL, CELL, 0, mat)],
                      contorno=False, solido=False, descricao=desc))

    floor("chao_asfalto_a", 1, floor_asfalto(1), "Asfalto molhado")
    floor("chao_asfalto_b", 1, floor_asfalto(2, crack=True), "Asfalto com rachadura e óleo")
    floor("chao_asfalto_faixa", 1, floor_faixa("amarela", True), "Faixa central amarela tracejada",
          ("x", "y"))
    floor("chao_asfalto_borda", 1, floor_faixa("branca", False), "Linha branca contínua (borda)",
          ("x", "y"))
    floor("chao_asfalto_vaga", 2, floor_vaga, "Linha de vaga do estacionamento", ("x", "y"))
    floor("chao_calcada", 1, floor_calcada, "Calçada de placas de concreto")
    floor("chao_terra", 1, floor_terra, "Terra e lama")
    floor("chao_grama", 1, floor_grama, "Grama baixa e molhada")
    floor("chao_cascalho", 2, floor_cascalho, "Cascalho (acostamento, fundos)")
    floor("chao_lanchonete", 1, floor_lanchonete, "Piso xadrez da lanchonete")
    floor("chao_motel_carpete", 1, floor_carpete, "Carpete do quarto do motel")

    for mat in ("lanchonete_ext", "lanchonete_int", "motel_ext", "motel_int"):
        lado = "frente (fachada)" if mat.endswith("ext") else "fundo (interior)"
        for tipo, prio in (("lisa", 1), ("porta", 1), ("janela", 1)):
            P.append(dict(nome=f"parede_{mat}_{tipo}", grupo="parede", camada="parede",
                          prioridade=prio, nl=1, na=1, altura=WALL_H, orients=("x", "y"),
                          boxes=wall_boxes(mat, tipo), contorno=False, solido=tipo != "porta",
                          descricao=f"Parede {mat.split('_')[0]} {tipo}, face {lado}"))
        if mat.endswith("ext"):
            P.append(dict(nome=f"canto_{mat}", grupo="parede", camada="parede", prioridade=1,
                          nl=1, na=1, altura=WALL_H, orients=("-",), boxes=corner_boxes(mat),
                          contorno=False, solido=True,
                          descricao="Pilar de canto externo (fecha frente + lateral)"))

    def obj(nome, prio, nl, na, altura, boxes, desc, orients=("-",), contorno=True,
            camada="objeto", solido=True, **extra):
        P.append(dict(nome=nome, grupo="objeto", camada=camada, prioridade=prio, nl=nl, na=na,
                      altura=altura, orients=orients, boxes=boxes, contorno=contorno,
                      solido=solido, descricao=desc, **extra))

    obj("carro_a", 1, 6, 2, 30, car_boxes("azul", False), "Sedã abandonado (azul-acinzentado)",
        ("x", "y"))
    obj("carro_b", 1, 6, 2, 30, car_boxes("terra", True), "Perua abandonada (bege), a da lanterna",
        ("x", "y"))
    obj("deslizamento_a", 1, 2, 2, 30, heightfield_boxes(80, 32, 24), "Monte de terra e pedras")
    obj("deslizamento_b", 1, 2, 2, 30, heightfield_boxes(90, 32, 20, log=True),
        "Monte de terra com tronco caído")
    obj("balcao", 1, 1, 1, 23, balcao_boxes(), "Balcão da lanchonete (módulo)", ("x", "y"))
    obj("banquinho", 1, 1, 1, 14, banquinho_boxes(), "Banquinho giratório do balcão")
    obj("mesa", 1, 1, 1, 19, mesa_boxes(), "Mesa com prato pela metade e xícara")
    obj("caixa_registradora", 1, 1, 1, 34, caixa_boxes(), "Caixa registradora com gaveta aberta",
        elevacao=Z_BALCAO, sobre="balcao", solido=False)
    obj("telefone", 1, 1, 1, 28, telefone_boxes(), "Telefone (mudo) sobre o balcão",
        elevacao=Z_BALCAO, sobre="balcao", solido=False)
    obj("cama", 1, 3, 2, 24, cama_boxes(), "Cama do motel (salvar)", ("x", "y"))
    obj("poste", 1, 1, 1, 100, poste_boxes(), "Poste com luz de sódio", contorno=False)
    obj("criado_mudo", 2, 1, 1, 16, criado_mudo_boxes(), "Criado-mudo do quarto")
    obj("lixeira", 2, 1, 1, 14, lixeira_boxes(), "Lixeira de metal")
    obj("placa_lanchonete", 2, 3, 1, 64, placa_lanchonete_boxes(),
        "Letreiro da lanchonete (texto abstrato)", ("x", "y"), contorno=False,
        camada="sobreposicao")
    obj("placa_motel", 2, 1, 1, 92, placa_motel_boxes(), "Letreiro vertical do motel",
        contorno=False, camada="sobreposicao")
    obj("placa_trilha", 2, 1, 1, 24, placa_trilha_boxes(), "Placa da trilha de serviço",
        contorno=False)
    return P


def bounds(boxes, orient):
    xs0 = min(b.l0 if orient != "y" else b.a0 for b in boxes)
    ys0 = min(b.a0 if orient != "y" else b.l0 for b in boxes)
    xs1 = max(b.l1 if orient != "y" else b.a1 for b in boxes)
    ys1 = max(b.a1 if orient != "y" else b.l1 for b in boxes)
    return [xs0, ys0, xs1, ys1]


def build(saida):
    os.makedirs(saida, exist_ok=True)
    pecas, imgs = [], {}
    for p in catalog():
        for o in p["orients"]:
            nome = p["nome"] if o == "-" else f"{p['nome']}_{o}"
            col, anchor, (cw, ch) = render(p["boxes"], p["nl"], p["na"], p["altura"],
                                           "y" if o == "y" else "x")
            if p["contorno"]:
                col = outline(col)
            img = to_image(col)
            img.save(os.path.join(saida, nome + ".png"), optimize=False)
            imgs[nome] = img
            e = {
                "nome": nome,
                "arquivo": nome + ".png",
                "grupo": p["grupo"],
                "camada": p["camada"],
                "prioridade": p["prioridade"],
                "tamanho": [img.width, img.height],
                "ancora": list(anchor),
                "celulas": [cw, ch],
                "altura": p["altura"],
                "caixa_mundo": bounds(p["boxes"], o),
                "orientacao": o,
                "solido": p["solido"],
                "provisorio": True,
                "descricao": p["descricao"],
            }
            for k in ("elevacao", "sobre"):
                if k in p:
                    e[k] = p[k]
            pecas.append(e)
    manifest = {
        "versao": 1,
        "tarefa": "T-051",
        "projecao": "iso 2:1; tela = (x - y, (x + y) / 2 - z)",
        "celula_mundo": CELL,
        "tile": [TILE_W, TILE_H],
        "parede": {"altura": WALL_H, "espessura": WALL_T, "vao_porta": DOOR_H,
                   "borda": "x: borda de cima (y = 0) da célula; y: borda esquerda (x = 0)"},
        "ancora": "pixel onde cai o canto (0, 0) do mundo da área da peça",
        "orientacao": "x: comprimento ao longo do x do mundo; y: girada (ao longo do y)",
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
        f.write("GIMP Palette\nName: Ashford - estrada, lanchonete e motel (T-051)\nColumns: 8\n#\n")
        for nome, h in PALETA:
            r, g, b = rgb(h)
            f.write(f"{r:3d} {g:3d} {b:3d}\t{nome}\n")


# --------------------------------------------------------------------------------------
# Prévias
# --------------------------------------------------------------------------------------

def to_screen(x, y):
    return (x - y, (x + y) / 2)


def montage(manifest, imgs, corte, repo):
    """Estrada (ao longo de x) com estacionamento, lanchonete na frente e motel atrás."""
    info = {p["nome"]: p for p in manifest["pecas"]}
    floors, items = [], []

    def put(nome, ci, cj, extra=0.0):
        p = info[nome]
        x0, y0, x1, y1 = p["caixa_mundo"]
        wx, wy = ci * CELL, cj * CELL
        key = wx + wy + (x0 + x1) / 2 + (y0 + y1) / 2 + p.get("elevacao", 0) * 0.01 + extra
        (floors if p["camada"] == "chao" else items).append((key, nome, wx, wy))

    def area(nome, i0, j0, i1, j1):
        for i in range(i0, i1):
            for j in range(j0, j1):
                put(nome, i, j)

    # chão
    area("chao_grama", 0, 0, 32, 13)
    area("chao_terra", 13, 0, 16, 10)
    area("chao_cascalho", 0, 0, 3, 13)
    area("chao_calcada", 0, 13, 32, 15)
    for i in range(32):
        for j in range(15, 23):
            nome = "chao_asfalto_b" if rnd(i, j, 99) < 0.12 else "chao_asfalto_a"
            if j in (15, 22):
                nome = "chao_asfalto_borda_x"
            if j == 18:
                nome = "chao_asfalto_faixa_x"
            put(nome, i, j)
    area("chao_grama", 0, 23, 32, 25)
    for i in range(3, 13):  # estacionamento da frente
        for j in (10, 11, 12):
            put("chao_asfalto_a", i, j)
    for i in range(13, 30):
        for j in range(6, 13):
            nome = "chao_asfalto_vaga_y" if (j in (10, 11, 12) and i in (14, 18, 22)) else "chao_asfalto_a"
            put(nome, i, j)
    area("chao_lanchonete", 3, 3, 12, 10)
    area("chao_motel_carpete", 16, 1, 28, 6)

    # lanchonete: x 3..11, y 3..9
    for i in range(3, 12):
        put("parede_lanchonete_int_lisa_x", i, 3)
    for j in range(3, 10):
        put("parede_lanchonete_int_" + ("porta" if j == 4 else "lisa") + "_y", 3, j)
        put("parede_lanchonete_ext_" + ("janela" if j in (6, 7) else "lisa") + "_y", 12, j)
    if not corte:
        for i in range(3, 12):
            tipo = "porta" if i == 7 else ("lisa" if i in (3, 11) else "janela")
            put(f"parede_lanchonete_ext_{tipo}_x", i, 10)
        put("canto_lanchonete_ext", 12, 10)
    for i in range(4, 10):
        put("balcao_x", i, 5)
    put("caixa_registradora", 8, 5)
    put("telefone", 5, 5)
    for i in (4, 6, 8):
        put("banquinho", i, 6)
    put("mesa", 6, 8)
    put("mesa", 9, 8)
    put("lixeira", 12, 11)

    # motel: quartos x 16..27, y 1..5
    for i in range(16, 28):
        put("parede_motel_int_lisa_x", i, 1)
    for j in range(1, 6):
        put("parede_motel_int_lisa_y", 16, j)
        put("parede_motel_int_lisa_y", 20, j)
        put("parede_motel_int_lisa_y", 24, j)
        put("parede_motel_ext_" + ("janela" if j == 3 else "lisa") + "_y", 28, j)
    if not corte:
        for i in range(16, 28):
            k = (i - 16) % 4
            tipo = "porta" if k == 1 else ("janela" if k == 2 else "lisa")
            put(f"parede_motel_ext_{tipo}_x", i, 6)
        put("canto_motel_ext", 28, 6)
    put("cama_x", 17, 2)
    put("criado_mudo", 19, 1)
    put("cama_x", 21, 2)

    # externos
    put("carro_a_x", 14, 10)
    put("carro_b_y", 23, 6)
    put("placa_lanchonete_x", 4, 12)
    put("placa_motel", 15, 6)
    put("poste", 13, 13)
    put("poste", 25, 13)
    put("placa_trilha", 1, 1)
    for j in (15, 17, 19, 21):
        put("deslizamento_a" if j % 4 == 1 else "deslizamento_b", 28, j)
        put("deslizamento_b" if j % 4 == 1 else "deslizamento_a", 30, j)

    # protagonista para escala (1º quadro 48×48, pé em (24, 46))
    prota = None
    path = os.path.join(repo, "assets", "sprites", "iso", "protagonista_iso_48x48.png")
    if os.path.exists(path):
        prota = Image.open(path).convert("RGBA").crop((0, 0, 48, 48))
        spots = [(11.5, 12.0)] + ([(7.5, 7.5)] if corte else [])  # na rua; dentro da lanchonete
        for ci, cj in spots:
            items.append(((ci + cj) * CELL, None, ci * CELL, cj * CELL))

    floors.sort(key=lambda t: t[0])
    items.sort(key=lambda t: t[0])
    blits = []
    for key, nome, wx, wy in floors + items:
        sx, sy = to_screen(wx, wy)
        if nome is None:
            blits.append((prota, int(sx) - 24, int(sy) - 46))
        else:
            ax, ay = info[nome]["ancora"]
            blits.append((imgs[nome], int(sx) - ax, int(sy) - ay))
    x0 = min(x for _, x, _ in blits) - 8
    y0 = min(y for _, _, y in blits) - 8
    x1 = max(x + im.width for im, x, _ in blits) + 8
    y1 = max(y + im.height for im, _, y in blits) + 8
    canvas = Image.new("RGBA", (x1 - x0, y1 - y0), rgb(OUTLINE) + (255,))
    for im, x, y in blits:
        canvas.alpha_composite(im, (x - x0, y - y0))
    return canvas


def sheet(manifest, imgs):
    """Folha com todas as peças e o nome embaixo (x2)."""
    pad, label = 6, 12
    rows, row, w = [], [], 0
    for p in manifest["pecas"]:
        im = imgs[p["nome"]]
        cw = max(im.width, 6 * len(p["nome"]) // 2 + 4)
        if row and w + cw + pad > 640:
            rows.append(row)
            row, w = [], 0
        row.append((p["nome"], im, cw))
        w += cw + pad
    rows.append(row)
    H = sum(max(im.height for _, im, _ in r) + label + pad for r in rows) + pad
    out = Image.new("RGBA", (640 + 2 * pad, H), (40, 38, 34, 255))
    y = pad
    for r in rows:
        x = pad
        hmax = max(im.height for _, im, _ in r)
        for nome, im, cw in r:
            out.alpha_composite(im, (x, y + hmax - im.height))
            x += cw + pad
        y += hmax + label + pad
    big = out.resize((out.width * 2, out.height * 2), Image.NEAREST)
    d = ImageDraw.Draw(big)
    y = pad
    for r in rows:
        x = pad
        hmax = max(im.height for _, im, _ in r)
        for nome, im, cw in r:
            d.text((x * 2, (y + hmax + 1) * 2), nome, fill=(220, 216, 196, 255))
            x += cw + pad
        y += hmax + label + pad
    return big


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
        for corte, nome in ((False, "montagem_fachada"), (True, "montagem_corte")):
            m = montage(manifest, imgs, corte, repo)
            m.save(os.path.join(a.previa, nome + "_x1.png"))
            m.resize((m.width * 3, m.height * 3), Image.NEAREST).save(
                os.path.join(a.previa, nome + "_x3.png"))
        sheet(manifest, imgs).save(os.path.join(a.previa, "folha_pecas_x2.png"))
        print(f"prévias em {a.previa}")


if __name__ == "__main__":
    main()
