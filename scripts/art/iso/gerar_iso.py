"""Arte final iso dos personagens (T-046, T-050, T-053; decisões 30, 33 e 35) gerada por código.

Modela o protagonista e o infectado comum com sólidos simples (elipsoides, cápsulas e
caixas arredondadas) presos a um esqueleto (quadril, tronco, cabeça, braços e pernas com
IK de dois ossos) e os renderiza por ray marching (numpy) com câmera ortográfica elevada
30° acima do chão. Com 30°, uma direção diagonal do chão aparece com inclinação 2:1 na tela,
a mesma do losango do piso isométrico. Cada pixel recebe uma cor das rampas da paleta do
personagem (sem cor nova), conforme a luz; depois vêm a luz de borda (lado da luz), as
bordas internas e o contorno. Sem sombra: o jogo desenha a sombra no pé (decisão 33).

Cada animação de docs/arte.md (seção "Isométrico", 4) tem poses próprias por quadro
(funções `protagonist_pose` e `infected_pose`).

Saída, no formato exato do `exportar_iso.lua` (Aseprite, "json-array", PNG indexado com
a paleta do modelo), lida por src/match/sprite_sheet.gd:
  assets/sprites/iso/protagonista_iso_48x48.png/.json
  assets/sprites/iso/infectado_comum_iso_48x48.png/.json
e, em seguida, os modelos do Aseprite art-source/iso/*.lua (gerar_modelos_iso.py).
Quadro 48×48 com o pé em (24, 46), no slice `pe`. Tags `<anim>_<d>`, d em s, se, e, ne, n;
sw, w e nw saem no jogo espelhando se, e e ne (flip_h).

Determinístico: mesma entrada, mesma saída.

Uso: python3 -I gerar_iso.py [--saida <pasta>] [--modelos <pasta>] [--previa <pasta>]
  --saida: pasta dos PNG/JSON (padrão: assets/sprites/iso do repositório)
  --modelos: pasta dos .lua (padrão: art-source/iso; "nao" para não gerar)
  --previa: prévias (folha ×4, GIF ×4 por animação e direção, 8 direções por animação)
"""
import argparse
import math
import os
import sys

sys.dont_write_bytecode = True

import numpy as np  # noqa: E402
from PIL import Image, ImageDraw  # noqa: E402

W, H = 48, 48
FOOT = (24, 46)  # pé (origem do modelo) dentro do quadro; vai no slice `pe` do JSON
# T-090: folha em grade de COLS colunas (linha a linha, como o "Por linhas" do Aseprite), para
# nenhuma dimensão passar de MAX_SIDE px (limite de textura do WebGL).
COLS = 16
MAX_SIDE = 8192
THETA = math.radians(30)  # elevação da câmera
VIEW = np.array([0.0, math.cos(THETA), -math.sin(THETA)])  # direção do olhar
RIGHT = np.array([1.0, 0.0, 0.0])
UP = np.array([0.0, math.sin(THETA), math.cos(THETA)])
LIGHT = np.array([-0.45, -0.55, 0.7])
LIGHT = LIGHT / np.linalg.norm(LIGHT)
NEAR = 60.0  # distância da origem dos raios ao pé

# Direções desenhadas: nome -> para onde o personagem olha no chão (x direita, y fundo)
DIRS = [
    ("s", (0.0, -1.0)),
    ("se", (1.0, -1.0)),
    ("e", (1.0, 0.0)),
    ("ne", (1.0, 1.0)),
    ("n", (0.0, 1.0)),
]
MIRRORS = {"sw": "se", "w": "e", "nw": "ne"}

OUTLINE = "1a1814"
EYE_DARK, EYE_LIGHT = "a3201a", "ef4a3a"  # Infected.EYE_COLORS (olhos brilham no jogo)
BLOOD = ["4a1a17", "6e2520", "963528"]
# Cores só da camada _guia dos modelos (nunca vão para a arte exportada)
GUIDE = [("3fc8d0", "guia: losango do chão"), ("ff40ff", "guia: pé"),
         ("e0c040", "guia: altura")]
ASEPRITE_VERSION = "1.3.18.6-20-g83d394b3e-dev"  # versão do Aseprite do dono (JSON igual ao dele)
TAG_COLOR = "#787878ff"  # cinza: arte pronta (o modelo usa a mesma cor)

# Animações (docs/arte.md, "Isométrico", 4): nome, ms por quadro, repete (False = toca uma vez)
PROTAGONIST_ANIMS = [
    ("idle", [260] * 4, True),
    ("walk", [140] * 4, True),
    ("run", [100] * 4, True),
    ("aim", [200], True),
    ("shoot", [60, 140], False),
    ("reload", [150] * 4, False),
    ("melee", [120, 80, 80, 200], False),
    ("push", [120, 100, 200], False),
    ("use", [150, 250], False),
    ("hit", [80, 160], False),
    ("death", [120, 120, 160, 1000], False),
    ("crouch", [300] * 4, True),  # T-116: agachado parado
    ("crouch_walk", [180] * 4, True),  # T-116: agachado andando
]
INFECTED_ANIMS = [
    ("idle", [340] * 4, True),
    ("walk", [220, 160, 300, 180], True),
    ("alert", [200, 400], False),
    ("attack", [300, 120, 120, 250], False),
    ("grab", [250, 250], True),
    ("hit", [80, 200], False),
    ("stun", [150, 250, 300], False),
    ("death", [150, 150, 200, 1000], False),
]

# Rampas (escuro -> claro) tiradas das paletas de scripts/art/aseprite/*.lua
PROTAGONIST = {
    "name": "protagonista_iso_48x48",
    "anims": PROTAGONIST_ANIMS,
    "ramps": {
        "skin": ["875641", "ab765a", "cb9674", "dda884"],
        "hair": ["24201b", "2f2a22", "3d362c"],
        "jacket": ["2d2e21", "393a2a", "484734", "51503b", "5f5d46"],
        "shirt": ["312e29", "453f36", "555046"],
        "pants": ["1e1e1e", "272726", "32322e", "46433c"],
        "boots": ["2c2620", "443d33", "62594c"],
        "leather": ["463126", "593f30", "6e4c36"],
        "metal": ["282727", "4b4b49", "8e8984"],
        "lens": ["ddd9c1", "fcfaef"],
        "pack": ["4a4130", "625641", "7b6d50"],
    },
    "extra": [],
}
INFECTED = {
    "name": "infectado_comum_iso_48x48",
    "anims": INFECTED_ANIMS,
    "ramps": {
        "skin": ["62594c", "7f7c69", "9d9a85", "b9b6a0"],
        "hair": ["24201b", "2f2a22", "3d362c"],
        "coat": ["222220", "2c2c29", "363632", "46433c", "57554d"],
        "blouse": ["3f4b49", "54635f", "6a7b76", "82958f"],
        "jeans": ["272d31", "374246", "4a575b", "617074"],
        "boots": ["2c2620", "443d33", "6a6152", "8b8270"],
    },
    "extra": [(EYE_DARK, "olhos (o jogo faz brilhar)"), (EYE_LIGHT, "olhos (o jogo faz brilhar)")]
    + [(c, "sangue") for c in BLOOD],
}
# T-084: homem ferido (frentista no estágio 1). Mais humano que o comum: postura quase ereta,
# olhos e pele de gente; ferimento no braço esquerdo com a cor `sangue` da paleta do cenário
# (decisão 45). idle: sentado encostado, apertando o braço; fala: gesticula sentado; levantar.
# idle_em_pe (T-089): de pé, curvado, segura o braço ferido; respiração curta com pontada de dor.
SANGUE = "5a201b"
FERIDO_ANIMS = [
    ("idle", [420] * 4, True),
    ("fala", [220] * 4, True),
    ("levantar", [220, 200, 220, 300], False),
    ("walk", [200, 180, 220, 180], True),
    ("alert", [200, 400], False),
    ("attack", [280, 120, 120, 250], False),
    ("grab", [250, 250], True),
    ("hit", [80, 200], False),
    ("stun", [150, 250, 300], False),
    ("death", [150, 150, 200, 1000], False),
    ("idle_em_pe", [380, 380, 460, 380], True),  # T-089: parado em pé, respira com dor
]
FERIDO = {
    "name": "homem_ferido_iso_48x48",
    "anims": FERIDO_ANIMS,
    "ramps": {
        "skin": ["8c6c58", "a8846c", "c09c82", "d3b39a"],
        "hair": ["2b231c", "3a2f25", "4a3d30"],
        "shirt": ["2a3440", "36434f", "465563", "58697a", "6c7e8e"],
        "pants": ["1f2226", "2a2e33", "383d43", "4a5057"],
        "boots": ["2c2620", "443d33", "62594c"],
        "cap": ["6b5524", "8a6e30", "a8893f"],
        "rag": ["9c9584", "b8b19e", "d0cab6"],
    },
    "extra": [(SANGUE, "sangue (cor da paleta do cenário, decisão 45)")],
    # sentado, o corpo cobre o pé de verdade (não é sombra pintada): sem a checagem da sombra
    "sentado": ("idle", "fala", "levantar"),
}


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def palette_for(char):
    """[(cor, rótulo)] sem repetir: contorno, rampas do personagem, cores extras.
    No PNG e no modelo: índice 0 transparente, depois estas, depois GUIDE."""
    cols = [(OUTLINE, "contorno")]
    for part, ramp in char["ramps"].items():
        cols += [(c, part) for c in ramp]
    cols += char["extra"]
    seen, out = set(), []
    for c, label in cols:
        if c not in seen:
            seen.add(c)
            out.append((c, label))
    return out


def rot_x(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]], dtype=float)


def rot_y(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]], dtype=float)


def rot_z(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]], dtype=float)


def body_rot(lean=0.0, roll=0.0, twist=0.0):
    """Graus. lean > 0 inclina para a frente; roll > 0 tomba para a direita do personagem;
    twist > 0 leva o ombro direito para a frente."""
    return rot_z(math.radians(twist)) @ rot_x(math.radians(-lean)) @ rot_y(math.radians(roll))


def unit(v):
    v = np.array(v, float)
    n = np.linalg.norm(v)
    return v / n if n > 1e-9 else v


def ik(a, b, l1, l2, pole):
    """Dois ossos de a até b (b é puxado se longe demais); a junta dobra para o lado `pole`."""
    a, b = np.array(a, float), np.array(b, float)
    d = b - a
    dist = max(np.linalg.norm(d), 1e-6)
    n = d / dist
    dist = min(dist, (l1 + l2) * 0.999)
    b = a + n * dist
    x = (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist)
    h = math.sqrt(max(l1 * l1 - x * x, 0.0))
    p = np.array(pole, float)
    p = p - n * (p @ n)
    if np.linalg.norm(p) < 1e-6:
        p = np.array([0.0, 0.0, -1.0]) - n * (-n[2])
    return a + n * x + unit(p) * h, b


class Rig:
    """Sólidos e decalques em quadros encadeados (x direita do personagem, y frente, z cima).

    Quadro None = corpo inteiro; cada quadro nomeado gira em torno de um pivô e desloca,
    dentro do quadro pai. `root` desloca tudo (local) e `fall` tomba tudo para o fundo da
    cena (+y do mundo) em torno de um eixo no chão (morte)."""

    def __init__(self):
        self.prims = []
        self.decals = []
        self.frames = {}
        self.root = np.zeros(3)
        self.fall = 0.0

    def frame(self, name, rot, pivot, offset=(0, 0, 0), parent=None):
        self.frames[name] = (rot, np.array(pivot, float), np.array(offset, float), parent)

    def P(self, p, fr=None):
        p = np.array(p, float)
        while fr is not None:
            rot, piv, off, fr = self.frames[fr]
            p = piv + rot @ (p - piv) + off
        return p

    def R(self, fr=None):
        r = np.eye(3)
        while fr is not None:
            rot, _, _, fr = self.frames[fr]
            r = rot @ r
        return r

    def ell(self, c, r, mat, fr=None):
        self.prims.append(("ell", self.P(c, fr), np.array(r, float), self.R(fr), mat))

    def box(self, c, half, rr, mat, fr=None):
        self.prims.append(("box", self.P(c, fr), np.array(half, float), self.R(fr), mat, rr))

    def cap(self, a, b, r, mat, fr=None):
        self.prims.append(("cap", self.P(a, fr), self.P(b, fr), r, mat))

    def decal(self, p, color, fr=None):
        self.decals.append((self.P(p, fr), color))


# ---------------------------------------------------------------- partes

def legs(rig, mat_leg, mat_boot, feet, hip_z=20.0, hip_x=3.0, r=(2.6, 2.3)):
    """feet: [(passo y, altura[, desvio x]) da perna esquerda (x<0), da direita (x>0)]."""
    for side, foot in zip((-1, 1), feet):
        step, lift = foot[0], foot[1]
        dx = foot[2] if len(foot) > 2 else 0.0
        hip = np.array([side * hip_x, 0.0, hip_z])
        ankle = np.array([side * hip_x + dx, step, 3.0 + lift])
        knee, ankle = ik(hip, ankle, 8.7, 8.7, (0.0, 1.0, 0.15))
        rig.cap(hip, knee, r[0], mat_leg)
        rig.cap(knee, ankle, r[1], mat_leg)
        rig.box(ankle + np.array([0.0, 1.2, -1.2]), (2.2, 3.4, 1.9), 1.2, mat_boot)


def arm(rig, shoulder, hand, pole, mat, skin, fr, r=(2.2, 2.0), lengths=(7.4, 6.8)):
    """Braço em coordenadas do tronco; devolve a mão (corpo inteiro) já transformada."""
    el, ha = ik(shoulder, hand, lengths[0], lengths[1], pole)
    rig.cap(shoulder, el, r[0], mat, fr)
    rig.cap(el, ha, r[1], mat, fr)
    rig.ell(ha, (1.8, 1.8, 1.8), skin, fr)
    return rig.P(ha, fr)


def flashlight(rig, hand, d):
    d = unit(d)
    rig.cap(hand + d * 0.9, hand + d * 4.0, 1.3, "metal")
    rig.ell(hand + d * 5.1, (1.15, 1.15, 1.15), "lens")


def pistol(rig, hand, d, up):
    d, up = unit(d), unit(up)
    rig.cap(hand + d * 0.6 + up * 1.2, hand + d * 4.6 + up * 1.2, 0.95, "metal")
    rig.cap(hand + up * 1.0, hand - up * 1.2 - d * 0.6, 0.9, "metal")


def crowbar(rig, hand, d, bend):
    d, bend = unit(d), unit(bend)
    tip = hand + d * 11.0
    rig.cap(hand - d * 1.5, tip, 0.85, "metal")
    rig.cap(tip, tip + bend * 2.2 - d * 0.6, 0.85, "metal")


# ---------------------------------------------------------------- protagonista

def P0(**kw):
    p = dict(bob=0.0, lean=0.0, roll=0.0, twist=0.0, nod=0.0, root=(0, 0, 0), fall=0.0,
             feet=((0.0, 0.0), (0.0, 0.0)),
             lh=(-7.9, 1.0, 21.6), lpole=(-0.2, -1.0, 0.0), litem=None, ldir=(0, 1, 0),
             rh=(7.4, 6.2, 27.5), rpole=(0.6, -1.0, -0.8), ritem="flashlight", rdir=(0, 1, 0),
             rup=(0, 0, 1))
    p.update(kw)
    return p


def protagonist_pose(anim, i):
    if anim == "idle":
        b = [0.0, -0.5, -1.0, -0.5][i]
        return P0(bob=b, lh=(-7.9, 1.0, 21.6 + b * 0.3), rh=(7.4, 6.2, 27.5 + b * 0.4),
                  nod=[0, 1, 2, 1][i])
    if anim in ("walk", "run"):
        ph = i * math.pi / 2
        c, s = math.cos(ph), math.sin(ph)
        if anim == "walk":
            return P0(bob=-0.9 * abs(c), lean=3, twist=-5 * c,
                      feet=((5.0 * c, 2.0 * max(0.0, s)), (-5.0 * c, 2.0 * max(0.0, -s))),
                      lh=(-7.9, 1.0 - 4.5 * c, 21.8 + 0.6 * abs(c)),
                      rh=(7.4, 6.2 + 0.8 * c, 27.5 - 0.6 * abs(c)))
        return P0(bob=-1.6 * abs(c) + 0.4, lean=13, twist=-9 * c, nod=-6,
                  feet=((7.5 * c, 4.0 * max(0.0, s)), (-7.5 * c, 4.0 * max(0.0, -s))),
                  lh=(-8.0, 1.0 - 6.5 * c, 26.0 + 1.5 * max(0.0, -c)), lpole=(-0.3, -1.0, -0.3),
                  rh=(7.6, 5.5 + 2.5 * c, 28.5 + 1.0 * max(0.0, c)))
    if anim in ("crouch", "crouch_walk"):  # T-116: joelhos dobrados, tronco à frente
        if anim == "crouch":
            b = [0.0, -0.3, -0.6, -0.3][i]
            feet = ((3.0, 0.0, -0.6), (-2.5, 0.0, 0.6))
            sw = 0.0
        else:
            ph = i * math.pi / 2
            c, s = math.cos(ph), math.sin(ph)
            b = -0.5 * abs(c)
            feet = ((0.5 + 3.5 * c, 1.2 * max(0.0, s), -0.6),
                    (-0.5 - 3.5 * c, 1.2 * max(0.0, -s), 0.6))
            sw = c
        return P0(bob=-6.0 + b, lean=24, twist=-3 * sw, nod=-14, feet=feet,
                  lh=(-7.2, 3.5 - 2.0 * sw, 22.5 + b * 0.3), lpole=(-0.4, -1.0, 0.0),
                  rh=(7.0, 8.0 + 0.5 * sw, 25.5 + b * 0.4))
    stance = ((2.5, 0.0, -0.8), (-2.5, 0.0, 0.8))
    aim_r, aim_l = (2.2, 11.0, 31.5), (0.6, 9.8, 29.6)
    aimp = dict(lean=4, twist=10, feet=stance, rh=aim_r, rpole=(1.0, -0.3, -1.0), ritem="pistol",
                lh=aim_l, lpole=(-1.0, -0.2, -1.0), litem="flashlight", nod=-2)
    if anim == "aim":
        return P0(**aimp)
    if anim == "shoot":
        if i == 0:  # recuo: mão sobe e volta, tronco recua
            return P0(**dict(aimp, lean=0, root=(0, -0.8, 0), rh=(2.4, 9.6, 33.4),
                             rdir=(0, 1, 0.55), rup=(0, -0.5, 1), lh=(0.8, 8.8, 30.8),
                             ldir=(0, 1, 0.35)))
        return P0(**dict(aimp, lean=2, root=(0, -0.3, 0), rh=(2.3, 10.4, 32.2),
                         rdir=(0, 1, 0.2), lh=(0.7, 9.4, 30.0)))
    if anim == "reload":
        gun = (3.0, 7.0, 30.5)
        gdir = (-0.2, 0.6, 0.8)
        lhs = [(-6.5, 1.5, 22.5), (-5.0, 3.0, 21.5), (1.6, 6.5, 26.5), aim_l]
        ldirs = [(0, 0.3, -1), (0, 0.6, -1), (0.3, 1, 0.6), (0, 1, 0)]
        if i == 3:
            return P0(**dict(aimp, lean=3, rh=(2.4, 10.0, 31.0)))
        return P0(lean=2, twist=6, feet=stance, nod=8, rh=gun, rdir=gdir, rup=(0, -0.8, 0.6),
                  ritem="pistol", rpole=(1.0, -0.3, -1.0), lh=lhs[i], ldir=ldirs[i],
                  litem="flashlight", lpole=(-1.0, -0.5, -0.6))
    if anim == "melee":
        k = [
            dict(twist=-18, lean=-2, root=(0, -0.5, 0), rh=(8.5, -2.0, 39.5), rdir=(0.2, -0.8, 0.8),
                 rpole=(1, -0.2, -0.4), nod=-4),
            dict(twist=12, lean=10, root=(0, 1.0, 0), rh=(5.0, 7.5, 37.0), rdir=(-0.4, 0.8, 0.8),
                 rpole=(1, -0.5, -0.4)),
            dict(twist=24, lean=16, root=(0, 2.0, 0), bob=-1.0, rh=(-1.0, 10.0, 27.0),
                 rdir=(-0.6, 0.7, -0.6), rpole=(1, -0.3, -0.6), nod=6),
            dict(twist=6, lean=6, root=(0, 0.8, 0), rh=(6.5, 5.0, 25.0), rdir=(0.2, 0.6, -0.8)),
        ][i]
        return P0(feet=((3.5, 0.0, -0.5), (-3.0, 0.0, 0.8)), ritem="crowbar",
                  rup=(0, 1, 0), lh=(-6.5, 6.0, 27.0), lpole=(-1, -0.5, -0.6),
                  litem="flashlight", **k)
    if anim == "push":
        k = [
            dict(lean=-4, root=(0, -0.6, 0), lh=(-4.0, 4.5, 31.0), rh=(4.0, 4.5, 31.0),
                 feet=((1.5, 0.0), (-2.0, 0.0))),
            dict(lean=14, root=(0, 2.2, 0), bob=-0.6, lh=(-4.2, 12.0, 32.5),
                 rh=(4.2, 12.0, 32.5), feet=((5.0, 0.0), (-3.5, 0.0))),
            dict(lean=7, root=(0, 1.2, 0), lh=(-4.5, 9.0, 31.0), rh=(4.5, 9.0, 31.0),
                 feet=((4.0, 0.0), (-3.0, 0.0))),
        ][i]
        return P0(lpole=(-1, -0.3, -1), rpole=(1, -0.3, -1), rdir=(0, 0.5, 0.9),
                  rup=(0, -1, 0.4), **k)
    if anim == "use":
        if i == 0:
            return P0(lean=20, bob=-3.0, nod=14, feet=((3.0, 0.0), (-2.0, 0.0)),
                      lh=(-3.0, 10.5, 18.5), lpole=(-1, -0.5, -0.3),
                      rh=(6.5, 6.5, 25.0), rdir=(0, 0.6, -0.8))
        return P0(lean=8, bob=-1.0, nod=6, feet=((2.0, 0.0), (-1.5, 0.0)),
                  lh=(-4.0, 6.0, 26.0), lpole=(-1, -0.6, -0.4),
                  rh=(7.0, 6.2, 26.5), rdir=(0, 0.8, -0.4))
    if anim == "hit":
        if i == 0:
            return P0(lean=-14, nod=-18, root=(0, -2.2, 0), roll=-4, feet=((0.5, 0.0), (-1.5, 0.0)),
                      lh=(-10.5, -1.0, 27.0), lpole=(-0.3, -1, 0.2),
                      rh=(9.5, 3.5, 31.0), rdir=(0.3, 0.6, 0.6))
        return P0(lean=-6, nod=-6, root=(0, -1.4, 0), bob=-0.6, feet=((0.5, 0.0), (-1.0, 0.0)),
                  lh=(-9.0, 0.0, 24.0), rh=(8.0, 5.0, 28.5), rdir=(0.1, 0.8, 0.3))
    if anim == "death":
        k = [
            dict(lean=-16, nod=-20, root=(0, -2.0, 0), lh=(-10.5, -1.0, 28.0),
                 rh=(9.5, 3.0, 31.5), rdir=(0.3, 0.6, 0.7)),
            dict(lean=6, nod=18, bob=-7.0, fall=28, root=(0, -1.0, 0),
                 feet=((2.5, 0.0, -0.5), (-1.0, 0.0, 0.5)),
                 lh=(-8.5, 3.0, 20.0), rh=(8.5, 4.0, 21.0), rdir=(0, 0.4, -1)),
            dict(lean=2, nod=8, bob=-6.0, fall=62, root=(0, -0.5, 0),
                 feet=((2.0, 0.0, -1.0), (-0.5, 0.0, 1.0)),
                 lh=(-10.0, 2.0, 25.0), rh=(10.0, 3.0, 26.0), rdir=(0.4, 0.3, -1)),
            dict(lean=0, nod=-10, bob=-1.0, fall=FALL_FULL, roll=4,
                 feet=((0.5, 0.0, -1.5), (-0.5, 0.0, 1.5)),
                 lh=(-10.0, 1.5, 24.0), lpole=(-0.3, 1, 0), rh=(10.5, 2.5, 25.0),
                 rpole=(0.3, 1, 0), rdir=(0.6, 0.6, -0.2)),
        ][i]
        return P0(**k)
    raise ValueError(anim)


def protagonist(anim, i, dip=0.0):
    p = protagonist_pose(anim, i)
    rig = Rig()
    rig.root = np.array(p["root"], float)
    rig.fall = p["fall"]
    b = p["bob"] + dip
    legs(rig, "pants", "boots", p["feet"], hip_z=20.0 + b)
    rig.frame("up", body_rot(p["lean"], p["roll"], p["twist"]), (0, 0, 20), (0, 0, b))
    rig.frame("head", body_rot(p["nod"]), (0, 0.2, 37.5), parent="up")
    # tronco: jaqueta com gola, cinto
    rig.box((0, 0, 29), (6.5, 3.6, 9), 3.0, "jacket", "up")
    rig.box((0, 0.2, 21.2), (6.2, 3.3, 1.2), 0.8, "leather", "up")
    rig.box((0, 2.9, 30.0), (1.7, 1.0, 6.6), 0.8, "shirt", "up")
    rig.ell((0, -0.4, 37.2), (4.4, 3.4, 1.6), "jacket", "up")  # gola
    rig.cap((-4.8, 3.8, 36.5), (4.6, 3.8, 22.5), 0.85, "leather", "up")  # alça no peito
    # mochila
    rig.box((0, -5.9, 29.5), (5.0, 2.6, 6.6), 1.8, "pack", "up")
    rig.box((0, -8.3, 27.0), (3.2, 0.8, 3.0), 0.6, "pack", "up")
    rig.box((0, -6.4, 36.4), (4.6, 2.2, 0.8), 0.6, "leather", "up")  # aba
    for x in (-3.6, 3.6):
        rig.cap((x, -3.4, 36.5), (x, -6.0, 35.0), 0.8, "leather", "up")
    # cabeça: pescoço, rosto, orelhas, cabelo com franja
    rig.cap((0, 0, 37), (0, 0.3, 40), 1.8, "skin", "up")
    rig.ell((0, 0.7, 43.5), (3.8, 3.9, 4.7), "skin", "head")
    for x in (-3.8, 3.8):
        rig.ell((x, 0.2, 43.2), (0.9, 1.1, 1.4), "skin", "head")
    rig.ell((0, -1.0, 45.6), (4.2, 4.1, 4.3), "hair", "head")
    rig.ell((0.8, 2.6, 47.3), (3.4, 2.2, 1.4), "hair", "head")  # franja
    for x in (-1.5, 1.5):
        rig.decal((x, 4.35, 43.2), OUTLINE, "head")
    rig.decal((0, 4.3, 41.2), "ab765a", "head")  # boca (sombra da pele)
    # braços e itens
    R = rig.R("up")
    for side, h, pole, item, d in ((-1, p["lh"], p["lpole"], p["litem"], p["ldir"]),
                                    (1, p["rh"], p["rpole"], p["ritem"], p["rdir"])):
        ha = arm(rig, (side * 7.8, 0, 35.5), h, pole, "jacket", "skin", "up")
        dw = R @ unit(d)
        if item == "flashlight":
            flashlight(rig, ha, dw)
        elif item == "pistol":
            pistol(rig, ha, dw, R @ unit(p["rup"]))
        elif item == "crowbar":
            crowbar(rig, ha, dw, R @ unit(p["rup"]))
    return rig


# ---------------------------------------------------------------- infectado

def I0(**kw):
    p = dict(bob=0.0, lean=14.0, roll=0.0, twist=0.0, nod=0.0, root=(0, 0, 0), fall=0.0,
             feet=((0.5, 0.0), (-0.5, 0.0)), reach=0.0, arm_dz=0.0, lag=0.0, hands=None)
    p.update(kw)
    return p


def infected_pose(anim, i):
    if anim == "idle":
        return I0(lean=[12, 13, 14, 13][i], roll=[0, 1.5, 0, -1.5][i], bob=[0, -0.3, -0.6, -0.3][i],
                  reach=[0, 0.4, 0.8, 0.4][i], arm_dz=[0, -0.4, -0.8, -0.4][i],
                  nod=[0, 2, 4, 2][i])
    if anim == "walk":
        ph = i * math.pi / 2
        c, s = math.cos(ph), math.sin(ph)
        # perna esquerda dá o passo; a direita é arrastada (sem levantar)
        return I0(lean=15 + 2 * s, roll=5 * c, twist=6 * c, bob=-1.0 * abs(c),
                  feet=((5.0 * c, 1.6 * max(0.0, s)), (-3.0 * c, 0.0)),
                  reach=0.6 * s, arm_dz=-0.8 * abs(c), lag=0.6 * s, nod=3 * s)
    if anim == "alert":
        return I0(lean=[7, 4][i], nod=[-22, -30][i], roll=[2, -3][i], bob=[0.3, 0.6][i],
                  reach=[0.5, 1.2][i], arm_dz=[1.5, 3.0][i], feet=((0.5, 0.0), (-1.0, 0.0)))
    if anim == "attack":
        k = [
            dict(lean=0, nod=-18, root=(0, -1.2, 0), bob=0.4,
                 hands=((-6.0, 5.0, 41.0), (6.0, 5.0, 41.0)), feet=((1.0, 0.0), (-2.0, 0.0))),
            dict(lean=28, nod=6, root=(0, 2.4, 0), bob=-0.8,
                 hands=((-4.5, 12.8, 33.5), (4.5, 12.8, 33.5)), feet=((5.5, 0.0), (-3.0, 0.0))),
            dict(lean=34, nod=12, root=(0, 3.2, 0), bob=-1.4,
                 hands=((-2.6, 12.8, 30.0), (2.6, 12.8, 30.0)), feet=((6.0, 0.0), (-3.0, 0.0))),
            dict(lean=22, nod=6, root=(0, 2.4, 0), bob=-0.8,
                 hands=((-5.0, 10.5, 31.0), (5.0, 10.5, 31.0)), feet=((4.5, 0.0), (-2.5, 0.0))),
        ][i]
        return I0(**k)
    if anim == "grab":
        k = [
            dict(lean=22, nod=4, roll=-3, hands=((-3.6, 11.5, 34.0), (3.6, 11.5, 34.0))),
            dict(lean=26, nod=16, roll=4, bob=-0.6, root=(0, 2.6, 0),
                 hands=((-3.0, 10.8, 33.0), (3.2, 11.0, 33.4))),
        ][i]
        base = dict(feet=((3.5, 0.0), (-2.5, 0.0)), root=(0, 2.0, 0))
        base.update(k)
        return I0(**base)
    if anim == "hit":
        if i == 0:
            return I0(lean=-6, nod=-24, root=(0, -2.6, 0), roll=-6,
                      hands=((-9.5, 3.0, 33.0), (9.0, 5.0, 36.0)), feet=((0.5, 0.0), (-1.5, 0.0)))
        return I0(lean=6, nod=-6, root=(0, -1.6, 0), roll=-2, bob=-0.5,
                  hands=((-7.5, 6.5, 31.0), (7.0, 7.5, 32.5)), feet=((0.5, 0.0), (-1.0, 0.0)))
    if anim == "stun":
        k = [
            dict(lean=-8, roll=-10, nod=-16, root=(-0.8, -2.2, 0),
                 hands=((-10.0, 2.0, 31.0), (8.0, 6.0, 34.0)), feet=((0.0, 0.0, -1.0), (-2.0, 1.5))),
            dict(lean=2, roll=9, nod=10, root=(0.8, -3.0, 0), bob=-0.8,
                 hands=((-7.0, 5.0, 27.0), (10.0, 3.0, 30.0)), feet=((-1.5, 1.0, 1.5), (-3.0, 0.0))),
            dict(lean=12, roll=3, nod=6, root=(0.2, -2.4, 0), bob=-0.4,
                 hands=((-6.5, 8.0, 31.0), (6.5, 8.5, 31.0)), feet=((0.5, 0.0), (-2.5, 0.0))),
        ][i]
        return I0(**k)
    if anim == "death":
        k = [
            dict(lean=-10, nod=-26, root=(0, -1.8, 0), roll=-5,
                 hands=((-9.5, 2.0, 32.0), (9.5, 4.0, 34.0))),
            dict(lean=18, nod=22, bob=-7.0, fall=28, root=(0, -0.8, 0),
                 feet=((2.0, 0.0, -0.5), (-1.0, 0.0, 0.5)),
                 hands=((-8.0, 5.0, 22.0), (8.0, 5.5, 22.5))),
            dict(lean=8, nod=10, bob=-6.0, fall=62, root=(0, -0.4, 0),
                 feet=((1.5, 0.0, -1.0), (-0.5, 0.0, 1.0)),
                 hands=((-10.0, 3.0, 26.0), (10.0, 3.5, 27.0))),
            dict(lean=0, nod=-12, bob=-1.0, fall=FALL_FULL, roll=-3,
                 feet=((0.5, 0.0, -1.5), (-0.5, 0.0, 1.5)),
                 hands=((-10.0, 2.0, 25.0), (10.5, 4.0, 27.0))),
        ][i]
        return I0(**k)
    raise ValueError(anim)


def infected(anim, i, dip=0.0):
    p = infected_pose(anim, i)
    rig = Rig()
    rig.root = np.array(p["root"], float)
    rig.fall = p["fall"]
    b = p["bob"] + dip
    legs(rig, "jeans", "boots", p["feet"], hip_z=20.0 + b, hip_x=3.1)
    rig.frame("up", body_rot(p["lean"], p["roll"], p["twist"]), (0, 0, 20), (0, 0, b))
    rig.frame("head", body_rot(p["nod"]), (0, 0.5, 37.5), parent="up")
    # casaco aberto sobre a blusa rasgada; ombros caídos
    rig.box((0, 0, 28), (6.8, 3.8, 10), 3.0, "coat", "up")
    rig.box((0, 3.0, 28.5), (2.4, 1.0, 8.0), 0.8, "blouse", "up")
    rig.ell((-5.5, -0.2, 35.6), (2.6, 3.3, 1.8), "coat", "up")
    rig.ell((5.5, -0.2, 35.0), (2.6, 3.3, 1.8), "coat", "up")
    rig.box((-5.0, 0.0, 18.6), (2.0, 3.6, 1.6), 0.8, "coat", "up")  # barra rasgada
    # cabeça caída para a frente (o pescoço vai do tronco à cabeça)
    rig.cap((0, 0.3, 37), (0, 1.4, 39.5), 1.8, "skin", "up")
    rig.ell((0, 2.0, 42.3), (3.8, 3.9, 4.5), "skin", "head")
    rig.ell((0, 0.0, 44.0), (4.1, 4.0, 4.2), "hair", "head")
    rig.ell((1.6, 0.0, 46.6), (1.6, 1.6, 1.3), "hair", "head")  # tufo desgrenhado
    rig.ell((-3.0, -0.6, 42.0), (1.3, 1.6, 2.4), "hair", "head")  # mecha solta
    for x in (-1.5, 1.5):
        rig.decal((x, 5.75, 42.0), EYE_LIGHT, "head")
        rig.decal((x, 5.75, 41.0), EYE_DARK, "head")
    rig.decal((0.4, 5.6, 39.6), BLOOD[1], "head")  # boca
    rig.decal((-0.6, 5.5, 39.6), BLOOD[0], "head")
    for q, k in [((-1.0, 4.1, 32.0), 2), ((1.2, 4.1, 29.0), 1), ((-0.5, 4.1, 25.5), 0),
                 ((4.5, 4.0, 33.5), 1), ((-5.0, 3.9, 22.5), 0), ((5.5, -3.9, 30.0), 1),
                 ((-6.9, 1.0, 30.0), 1)]:
        rig.decal(q, BLOOD[k], "up")
    # braços estendidos para a frente
    for k, side in enumerate((-1, 1)):
        sh = np.array([side * 7.6, 0.5, 35.0])
        if p["hands"] is None:
            lag = 0.5 * side * p["lag"]
            ha = sh + np.array([-side * 0.8, 9.8 + p["reach"] + lag, -1.6 + p["arm_dz"]])
        else:
            ha = np.array(p["hands"][k], float)
        arm(rig, sh, ha, (side * 1.0, -0.2, -1.0), "coat", "skin", "up", r=(2.2, 1.9),
            lengths=(6.0, 6.8))
    return rig


# ---------------------------------------------------------------- homem ferido (T-084)

def F0(**kw):
    p = dict(bob=0.0, lean=6.0, roll=0.0, twist=0.0, nod=4.0, root=(0, 0, 0), fall=0.0, hz=20.0,
             feet=((0.5, 0.0), (-0.5, 0.0)), lh=(-8.0, 2.0, 22.0), lpole=(-0.3, -1.0, 0.0),
             rh=(-4.6, 4.0, 29.5), rpole=(0.6, 0.2, -1.0))
    p.update(kw)
    return p


# sentado no chão, encostado (costas para trás), pernas para a frente, braço ferido no colo
SIT = dict(hz=7.0, lean=-16.0, feet=((11.0, 0.0, -3.5), (14.0, 0.0, 3.5)), lh=(-6.5, 7.5, 21.5),
           lpole=(-1.0, -0.3, -0.2))
HANDS_UP = dict(lpole=(-1.0, -0.2, -1.0), rpole=(1.0, -0.2, -1.0))
RFREE = (1.0, -0.3, -0.6)


def ferido_pose(anim, i):
    if anim == "idle":  # respira curto, cabeça caída, aperta o ferimento
        return F0(**dict(SIT, bob=[0, -0.3, -0.5, -0.3][i], nod=[12, 14, 16, 14][i], roll=[3, 4, 5, 4][i]))
    if anim == "fala":  # olha para cima e gesticula com a mão boa
        rh = [(5.0, 9.0, 31.0), (6.5, 10.0, 36.0), (3.5, 9.5, 29.0), (7.0, 8.5, 33.5)][i]
        return F0(**dict(SIT, lean=-6, nod=[-4, -8, -2, -6][i], roll=[2, 0, 3, 1][i], twist=[4, 8, 2, 6][i],
                         rh=rh, rpole=RFREE))
    if anim == "levantar":
        k = [dict(hz=8.0, lean=18, nod=6, feet=((6.0, 0.0, -1.5), (8.0, 0.0, 1.5)), rh=(5.0, 10.0, 14.0),
                  rpole=(1, -0.3, -0.4), lh=(-6.5, 7.0, 21.0)),
             dict(hz=12.0, lean=34, nod=-2, feet=((3.5, 0.0, -1.5), (4.5, 0.0, 1.5)), rh=(4.0, 10.5, 16.0),
                  rpole=(1, -0.3, -0.4)),
             dict(hz=16.0, lean=24, nod=0, feet=((1.5, 0.0, -1.0), (0.5, 0.0, 1.0))),
             dict(hz=19.0, lean=10, nod=4)][i]
        return F0(**k)
    if anim == "walk":  # cambaleia segurando o braço; o ferido balança solto
        ph = i * math.pi / 2
        c, s = math.cos(ph), math.sin(ph)
        return F0(bob=-0.8 * abs(c), lean=9 + 2 * s, roll=4 * c, twist=-4 * c, nod=6 + 2 * s,
                  feet=((4.5 * c, 1.8 * max(0.0, s)), (-4.0 * c, 0.8 * max(0.0, -s))),
                  lh=(-8.2, 2.0 + 1.5 * c, 21.5))
    if anim == "alert":
        return F0(lean=[2, -2][i], nod=[-12, -20][i], roll=[1, -2][i],
                  rh=[(-4.6, 4.0, 29.5), (5.5, 6.0, 27.0)][i], rpole=RFREE, feet=((0.5, 0.0), (-1.5, 0.0)))
    if anim == "attack":
        k = [dict(lean=-2, nod=-14, root=(0, -1.0, 0), lh=(-5.5, 5.0, 39.0), rh=(5.5, 5.0, 40.0),
                  feet=((1.0, 0.0), (-2.0, 0.0))),
             dict(lean=24, nod=6, root=(0, 2.2, 0), bob=-0.8, lh=(-4.0, 12.5, 33.0), rh=(4.0, 12.5, 33.5),
                  feet=((5.0, 0.0), (-3.0, 0.0))),
             dict(lean=30, nod=10, root=(0, 3.0, 0), bob=-1.2, lh=(-2.6, 12.8, 30.0), rh=(2.6, 12.8, 30.0),
                  feet=((6.0, 0.0), (-3.0, 0.0))),
             dict(lean=18, nod=6, root=(0, 2.2, 0), bob=-0.8, lh=(-5.0, 10.5, 30.0), rh=(5.0, 10.5, 31.0),
                  feet=((4.5, 0.0), (-2.5, 0.0)))][i]
        return F0(**HANDS_UP, **k)
    if anim == "grab":
        k = [dict(lean=20, nod=4, roll=-3, lh=(-3.6, 11.5, 34.0), rh=(3.6, 11.5, 34.0)),
             dict(lean=24, nod=14, roll=4, bob=-0.6, root=(0, 2.6, 0), lh=(-3.0, 10.8, 33.0), rh=(3.2, 11.0, 33.4))][i]
        base = dict(HANDS_UP, feet=((3.5, 0.0), (-2.5, 0.0)), root=(0, 2.0, 0))
        base.update(k)
        return F0(**base)
    if anim == "hit":
        if i == 0:
            return F0(lean=-8, nod=-22, root=(0, -2.6, 0), roll=-6, lh=(-9.5, 3.0, 31.0), rh=(9.0, 5.0, 35.0),
                      rpole=RFREE, feet=((0.5, 0.0), (-1.5, 0.0)))
        return F0(lean=4, nod=-6, root=(0, -1.6, 0), roll=-2, bob=-0.5, lh=(-8.0, 4.0, 26.0),
                  feet=((0.5, 0.0), (-1.0, 0.0)))
    if anim == "stun":
        k = [dict(lean=-8, roll=-10, nod=-16, root=(-0.8, -2.2, 0), lh=(-10.0, 2.0, 30.0), rh=(8.0, 6.0, 33.0),
                  rpole=RFREE, feet=((0.0, 0.0, -1.0), (-2.0, 1.5))),
             dict(lean=2, roll=9, nod=10, root=(0.8, -3.0, 0), bob=-0.8, lh=(-7.0, 5.0, 26.0), rh=(9.0, 3.0, 29.0),
                  rpole=RFREE, feet=((-1.5, 1.0, 1.5), (-3.0, 0.0))),
             dict(lean=12, roll=3, nod=8, root=(0.2, -2.4, 0), bob=-0.4, feet=((0.5, 0.0), (-2.5, 0.0)))][i]
        return F0(**k)
    if anim == "death":
        k = [dict(lean=-10, nod=-26, root=(0, -1.8, 0), roll=-5, lh=(-9.5, 2.0, 32.0), rh=(9.5, 4.0, 34.0)),
             dict(lean=18, nod=22, bob=-7.0, fall=28, root=(0, -0.8, 0), feet=((2.0, 0.0, -0.5), (-1.0, 0.0, 0.5)),
                  lh=(-8.0, 5.0, 22.0), rh=(8.0, 5.5, 22.5)),
             dict(lean=8, nod=10, bob=-6.0, fall=62, root=(0, -0.4, 0), feet=((1.5, 0.0, -1.0), (-0.5, 0.0, 1.0)),
                  lh=(-10.0, 3.0, 26.0), rh=(10.0, 3.5, 27.0)),
             dict(lean=0, nod=-12, bob=-1.0, fall=FALL_FULL, roll=-3, feet=((0.5, 0.0, -1.5), (-0.5, 0.0, 1.5)),
                  lh=(-10.0, 2.0, 25.0), rh=(10.5, 4.0, 27.0))][i]
        return F0(rpole=RFREE, **k)
    if anim == "idle_em_pe":  # de pé, curvado para o lado ferido, a mão boa aperta o braço
        k = [dict(bob=0.0, lean=8, nod=6, roll=3, rh=(-4.6, 4.0, 29.5), lh=(-8.0, 2.0, 22.0)),
             dict(bob=-0.3, lean=9, nod=8, roll=4, rh=(-4.8, 4.2, 30.0), lh=(-8.0, 2.2, 22.3)),
             dict(bob=-0.6, lean=12, nod=13, roll=6, twist=-3, rh=(-5.2, 4.4, 29.0), lh=(-7.4, 3.0, 22.8)),
             dict(bob=-0.3, lean=9, nod=8, roll=4, rh=(-4.8, 4.2, 30.0), lh=(-8.0, 2.2, 22.3))][i]
        return F0(feet=((1.0, 0.0), (-0.8, 0.0)), **k)
    raise ValueError(anim)


def ferido(anim, i, dip=0.0):
    p = ferido_pose(anim, i)
    rig = Rig()
    rig.root = np.array(p["root"], float)
    rig.fall = p["fall"]
    hz = p["hz"] + p["bob"] + dip
    legs(rig, "pants", "boots", p["feet"], hip_z=hz, hip_x=3.0)
    rig.frame("up", body_rot(p["lean"], p["roll"], p["twist"]), (0, 0, 20), (0, 0, hz - 20))
    rig.frame("head", body_rot(p["nod"]), (0, 0.2, 37.5), parent="up")
    # camisa de frentista (manga curta), bolsos, crachá, cinto
    rig.box((0, 0, 28.6), (6.4, 3.5, 9.0), 3.0, "shirt", "up")
    rig.box((0, 0.1, 20.4), (6.0, 3.2, 1.1), 0.8, "pants", "up")
    rig.ell((0, -0.3, 37.0), (4.2, 3.3, 1.5), "shirt", "up")  # gola
    for x in (-3.2, 3.2):
        rig.box((x, 3.3, 31.8), (1.6, 0.5, 1.6), 0.4, "shirt", "up")
    for q in (2.4, 3.2, 4.0):
        rig.decal((q, 3.95, 33.6), "d0cab6", "up")  # crachá
    for q in ((-5.4, 3.3, 30.5), (-4.6, 3.6, 27.0), (-5.9, 2.8, 24.5), (-3.9, 3.7, 24.0), (-6.3, 1.0, 33.0)):
        rig.decal(q, SANGUE, "up")  # sangue escorrido na camisa
    # cabeça: pescoço, rosto, orelhas, cabelo curto e boné
    rig.cap((0, 0, 37), (0, 0.4, 40), 1.8, "skin", "up")
    rig.ell((0, 0.7, 43.4), (3.7, 3.8, 4.6), "skin", "head")
    for x in (-3.7, 3.7):
        rig.ell((x, 0.2, 43.0), (0.9, 1.1, 1.4), "skin", "head")
    rig.ell((0, -1.2, 44.6), (4.0, 3.8, 3.6), "hair", "head")
    rig.ell((0, -0.2, 46.4), (4.3, 4.2, 2.5), "cap", "head")
    rig.box((0, 4.3, 46.0), (3.0, 1.7, 0.45), 0.3, "cap", "head")  # aba
    for x in (-1.5, 1.5):
        rig.decal((x, 4.3, 43.0), OUTLINE, "head")
    rig.decal((0, 4.25, 41.0), "a8846c", "head")  # boca
    # braço direito (bom) e esquerdo (ferido: atadura com sangue, sangue no antebraço)
    for side, h, pole in ((1, p["rh"], p["rpole"]), (-1, p["lh"], p["lpole"])):
        sh = np.array([side * 7.6, 0.3, 35.2])
        el, ha = ik(sh, h, 7.4, 6.8, pole)
        rig.cap(sh, el, 2.2, "shirt", "up")
        rig.cap(el, ha, 1.9, "skin", "up")
        rig.ell(ha, (1.8, 1.8, 1.8), "skin", "up")
        if side < 0:
            a, b = sh + (el - sh) * 0.55, sh + (el - sh) * 0.95
            rig.cap(a, b, 2.55, "rag", "up")
            ax = unit(b - a)
            for t in (0.2, 0.5, 0.8):
                c = a + (b - a) * t
                for ang in range(0, 360, 40):
                    v = np.array([math.cos(math.radians(ang)), math.sin(math.radians(ang)), 0.3])
                    v = unit(v - ax * (v @ ax))
                    if (ang // 40 + int(t * 10)) % 3 != 0:
                        rig.decal(c + v * 2.6, SANGUE, "up")
            fx = unit(ha - el)
            for t in (0.15, 0.45, 0.7):
                c = el + (ha - el) * t
                for ang in (60, 100, 140, 200, 300):
                    v = np.array([math.cos(math.radians(ang)), math.sin(math.radians(ang)), 0.0])
                    v = unit(v - fx * (v @ fx))
                    rig.decal(c + v * 2.0, SANGUE, "up")
    return rig


# ---------------------------------------------------------------- render

def heading(f):
    fx, fy = f
    n = math.hypot(fx, fy)
    fx, fy = fx / n, fy / n
    # colunas: direita local, frente local, cima
    return np.array([[fy, fx, 0.0], [-fx, fy, 0.0], [0.0, 0.0, 1.0]])


# Queda (morte): tudo tomba para FALL_DIR (mundo, chão; 60° entre a direita e o fundo da
# cena) em torno de um eixo no chão sob o pé, e escorrega FALL_SLIDE para o outro lado,
# para o corpo deitado ficar na diagonal da tela e caber no quadro. Espelhado no jogo (sw,
# w, nw), cai para a esquerda.
FALL_DIR = np.array([math.cos(math.radians(60)), math.sin(math.radians(60)), 0.0])
FALL_PIVOT = np.array([0.0, 0.0, 2.6])
FALL_SLIDE = np.array([-5.0, 0.0, 0.0])
FALL_FULL = 86.0


def axis_rot(k, a):
    k = unit(k)
    K = np.array([[0, -k[2], k[1]], [k[2], 0, -k[0]], [-k[1], k[0], 0]])
    return np.eye(3) + math.sin(a) * K + (1 - math.cos(a)) * (K @ K)


def to_world(rig, g):
    rf = axis_rot((-FALL_DIR[1], FALL_DIR[0], 0.0), math.radians(rig.fall))
    slide = FALL_SLIDE * min(1.0, rig.fall / FALL_FULL)

    def pt(p):
        return FALL_PIVOT + slide + rf @ (g @ (p + rig.root) - FALL_PIVOT)

    m = rf @ g
    prims = []
    for pr in rig.prims:
        if pr[0] == "cap":
            prims.append(("cap", pt(pr[1]), pt(pr[2]), pr[3], pr[4]))
        else:
            prims.append((pr[0], pt(pr[1]), pr[2], m @ pr[3]) + pr[4:])
    decals = [(pt(p), c) for p, c in rig.decals]
    return prims, decals


def sdf_all(prims, pts):
    out = np.empty((len(prims), len(pts)))
    for k, pr in enumerate(prims):
        if pr[0] == "cap":
            a, b, r = pr[1], pr[2], pr[3]
            pa, ba = pts - a, b - a
            h = np.clip(pa @ ba / max(ba @ ba, 1e-9), 0.0, 1.0)
            out[k] = np.linalg.norm(pa - h[:, None] * ba, axis=1) - r
        elif pr[0] == "ell":
            q = (pts - pr[1]) @ pr[3]
            r = pr[2]
            k0 = np.linalg.norm(q / r, axis=1)
            k1 = np.linalg.norm(q / (r * r), axis=1)
            out[k] = k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)
        else:
            q = np.abs((pts - pr[1]) @ pr[3]) - (pr[2] - pr[5])
            out[k] = (np.linalg.norm(np.maximum(q, 0.0), axis=1)
                      + np.minimum(q.max(axis=1), 0.0) - pr[5])
    return out


N4 = ((1, 0), (-1, 0), (0, 1), (0, -1))


def render(rig, f, ramps):
    prims, decals = to_world(rig, heading(f))
    ys, xs = np.mgrid[0:H, 0:W]
    u = (xs + 0.5 - FOOT[0]).ravel()
    w = (FOOT[1] - (ys + 0.5)).ravel()
    orig = u[:, None] * RIGHT + w[:, None] * UP - NEAR * VIEW
    t = np.zeros(len(u))
    hit = np.zeros(len(u), bool)
    alive = np.ones(len(u), bool)
    for _ in range(120):
        idx = np.nonzero(alive)[0]
        if not len(idx):
            break
        d = sdf_all(prims, orig[idx] + t[idx, None] * VIEW).min(axis=0)
        t[idx] += d * 0.9
        done = d < 0.02
        hit[idx[done]] = True
        alive[idx[done | (t[idx] > 2 * NEAR)]] = False
    pts = orig + t[:, None] * VIEW
    owner = sdf_all(prims, pts).argmin(axis=0)
    e = 0.25
    n = np.stack([sdf_all(prims, pts + d).min(axis=0) - sdf_all(prims, pts - d).min(axis=0)
                  for d in (np.array([e, 0, 0]), np.array([0, e, 0]), np.array([0, 0, e]))], 1)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    light = 0.18 + 0.9 * np.clip(n @ LIGHT, 0.0, 1.0)

    depth = np.full((H, W), np.inf)
    part = np.full((H, W), -1)
    mat = {}
    level = {}
    for k in np.nonzero(hit)[0]:
        y, x = divmod(int(k), W)
        pr = prims[owner[k]]
        m = pr[4]  # material: índice 4 em cap, ell e box
        ramp = ramps[m]
        mat[(x, y)] = m
        level[(x, y)] = min(len(ramp) - 1, int(light[k] * len(ramp)))
        depth[y, x] = t[k]
        part[y, x] = owner[k]

    def opaque(x, y):
        return 0 <= x < W and 0 <= y < H and part[y, x] >= 0

    # luz de borda: a silhueta do lado da luz (esquerda e alto) sobe um tom; separa o
    # personagem do chão escuro. O lado oposto da silhueta desce um tom (volume).
    for (x, y), m in mat.items():
        top = len(ramps[m]) - 1
        if not opaque(x - 1, y) or not opaque(x, y - 1):
            level[(x, y)] = min(top, level[(x, y)] + 1)
        elif not opaque(x + 1, y) and level[(x, y)] > 0 and m != "lens":
            level[(x, y)] -= 1
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()
    for (x, y), m in mat.items():
        px[x, y] = rgb(ramps[m][level[(x, y)]]) + (255,)
    # contorno interno: pixel atrás de uma borda de profundidade escurece
    dark = []
    for (x, y) in mat:
        for dx, dy in N4:
            xx, yy = x + dx, y + dy
            if (opaque(xx, yy) and part[yy, xx] != part[y, x]
                    and depth[y, x] - depth[yy, xx] > 3.0):
                dark.append((x, y))
                break
    for x, y in dark:
        px[x, y] = rgb(OUTLINE) + (255,)
    # decalques (olhos, sangue) só onde a superfície do ponto está visível
    for p, color in decals:
        x = int(math.floor(FOOT[0] + p @ RIGHT))
        y = int(math.floor(FOOT[1] - p @ UP))
        if opaque(x, y) and p @ VIEW + NEAR <= depth[y, x] + 1.2:
            px[x, y] = rgb(color) + (255,)
    # contorno externo
    for y in range(H):
        for x in range(W):
            if not opaque(x, y) and any(opaque(x + dx, y + dy) for dx, dy in N4):
                px[x, y] = rgb(OUTLINE) + (255,)
    return img


# ---------------------------------------------------------------- folha

def cell(k):
    """Canto (x, y) do quadro k na grade da folha."""
    return (k % COLS) * W, (k // COLS) * H


def sheet_size(n):
    """(largura, altura) da folha com n quadros; nenhuma acima de MAX_SIDE."""
    w, h = W * min(n, COLS), H * -(-n // COLS)
    if max(w, h) > MAX_SIDE:
        raise SystemExit("folha %dx%d passa de %d px" % (w, h, MAX_SIDE))
    return w, h

def frame_list(char):
    """[(direção, animação, quadro, ms)] na ordem da folha (a mesma do modelo .lua)."""
    out = []
    for d, _ in DIRS:
        for anim, ms, _loop in char["anims"]:
            for i, m in enumerate(ms):
                out.append((d, anim, i, m))
    return out


def tags_of(char):
    tags, k = [], 0
    for d, _ in DIRS:
        for anim, ms, loop in char["anims"]:
            tags.append({"name": "%s_%s" % (anim, d), "from": k, "to": k + len(ms) - 1,
                         "loop": loop})
            k += len(ms)
    return tags


def aseprite_json(char, ms_list):
    """Texto JSON igual ao do Aseprite (exportar_iso.lua): json-array, tags, slice `pe`."""
    name, n = char["name"], len(ms_list)
    L = ['{ "frames": [']
    for k, ms in enumerate(ms_list):
        L += ['   {',
              '    "filename": "%s %d.aseprite",' % (name, k),
              '    "frame": { "x": %d, "y": %d, "w": %d, "h": %d },' % (cell(k) + (W, H)),
              '    "rotated": false,',
              '    "trimmed": false,',
              '    "spriteSourceSize": { "x": 0, "y": 0, "w": %d, "h": %d },' % (W, H),
              '    "sourceSize": { "w": %d, "h": %d },' % (W, H),
              '    "duration": %d' % ms,
              '   }' + ("," if k < n - 1 else "")]
    L += [' ],', ' "meta": {',
          '  "app": "https://www.aseprite.org/",',
          '  "version": "%s",' % ASEPRITE_VERSION,
          '  "image": "%s.png",' % name,
          '  "format": "I8",',
          '  "size": { "w": %d, "h": %d },' % sheet_size(n),
          '  "scale": "1",',
          '  "frameTags": [']
    tags = tags_of(char)
    for j, t in enumerate(tags):
        rep = '' if t["loop"] else ' "repeat": "1",'
        L.append('   { "name": "%s", "from": %d, "to": %d, "direction": "forward",%s "color": "%s" }%s'
                 % (t["name"], t["from"], t["to"], rep, TAG_COLOR, "," if j < len(tags) - 1 else ""))
    L += ['  ],', '  "slices": [',
          '   { "name": "pe", "keys": [{ "frame": 0, "bounds": {"x": 0, "y": 0, "w": %d, "h": %d }, '
          '"pivot": {"x": %d, "y": %d } }] }' % (W, H, FOOT[0], FOOT[1]),
          '  ]', ' }', '}', '']
    return "\n".join(L)


def indexed(sheet, char):
    """RGBA -> PNG indexado com a paleta do modelo (0 transparente, cores, guia)."""
    cols = ["000000"] + [c for c, _ in palette_for(char)] + [c for c, _ in GUIDE]
    index = {rgb(c): i for i, c in enumerate(cols) if i}
    a = np.array(sheet)
    out = np.zeros(a.shape[:2], np.uint8)
    for (y, x) in zip(*np.nonzero(a[:, :, 3])):
        key = tuple(int(v) for v in a[y, x, :3])
        if key not in index:
            raise SystemExit("cor fora da paleta: %02x%02x%02x" % key)
        out[y, x] = index[key]
    im = Image.fromarray(out, "P")
    im.putpalette([v for c in cols for v in rgb(c)])
    return im


DIPS = [0.0, -0.8, -1.6, -2.4, -3.2, -4.0, -4.8]


def build(char, rig_fn):
    images, ms_list = [], []
    for d, anim, i, ms in frame_list(char):
        f = dict(DIRS)[d]
        # inclinado para o fundo da cena, o topo sobe na tela: dobra os joelhos até caber
        for dip in DIPS:
            im = render(rig_fn(anim, i, dip), f, char["ramps"])
            if not np.array(im)[0, :, 3].any():
                break
        images.append(im)
        ms_list.append(ms)
    sheet = Image.new("RGBA", sheet_size(len(images)), (0, 0, 0, 0))
    for k, im in enumerate(images):
        sheet.paste(im, cell(k))
    return sheet, ms_list


def check(sheet, char):
    """Avisos: pixel na borda do quadro (corte) e sombra no pé (proibida, decisão 33)."""
    a = np.array(sheet)[:, :, 3]
    ell = []
    for y in range(40, 48):
        for x in range(W):
            gx = x + 0.5 - FOOT[0]
            gy = (FOOT[1] - (y + 0.5)) / math.sin(THETA)
            if (gx / 7.5) ** 2 + (gy / 6.0) ** 2 <= 1.0:
                ell.append((y, x))
    for t in tags_of(char):
        for k in range(t["from"], t["to"] + 1):
            x0, y0 = cell(k)
            fr = a[y0:y0 + H, x0:x0 + W]
            if fr[0].any() or fr[:, 0].any() or fr[:, -1].any():
                print("  aviso: %s quadro %d encosta na borda" % (t["name"], k - t["from"]))
            if t["name"].rsplit("_", 1)[0] not in char.get("sentado", ()) and all(fr[y, x] for y, x in ell):
                raise SystemExit("%s quadro %d cobre a sombra do pé" % (t["name"], k - t["from"]))


# ---------------------------------------------------------------- prévias

def previews(sheet, char, folder, z=4):
    bg = (30, 29, 27, 255)  # chão escuro, como no jogo
    name = char["name"]

    def ground(w, h):
        b = Image.new("RGBA", (w, h), bg)
        dr = ImageDraw.Draw(b)
        for r in range(h // H):
            for k in range(w // W):
                cx, cy = k * W + FOOT[0], r * H + FOOT[1]
                dr.ellipse((cx - 7, cy - 3, cx + 7, cy + 3), fill=(26, 24, 20, 230))
        return b

    def flat(im):
        b = ground(im.width, im.height)
        b.alpha_composite(im)
        return b.resize((im.width * z, im.height * z), Image.NEAREST)

    def crop(k, mirror=False):
        x0, y0 = cell(k)
        im = sheet.crop((x0, y0, x0 + W, y0 + H))
        return im.transpose(Image.FLIP_LEFT_RIGHT) if mirror else im

    flat(sheet).save(os.path.join(folder, name + "_folha_x4.png"))
    tags = {t["name"]: t for t in tags_of(char)}
    order = ["s", "se", "e", "ne", "n", "nw", "w", "sw"]
    for anim, ms, loop in char["anims"]:
        hold = ms if loop else ms[:-1] + [max(ms[-1], 700)]
        for d, _ in DIRS:
            t = tags["%s_%s" % (anim, d)]
            fr = [flat(crop(k)) for k in range(t["from"], t["to"] + 1)]
            fr[0].save(os.path.join(folder, "%s_%s_%s_x4.gif" % (name, anim, d)), save_all=True,
                       append_images=fr[1:], duration=hold, loop=0, disposal=1)
        rows = []
        for i in range(len(ms)):
            row = Image.new("RGBA", (W * 8, H), (0, 0, 0, 0))
            for c, d in enumerate(order):
                t = tags["%s_%s" % (anim, MIRRORS.get(d, d))]
                row.paste(crop(t["from"] + i, d in MIRRORS), (c * W, 0))
            rows.append(flat(row))
        rows[0].save(os.path.join(folder, "%s_8dir_%s_x4.gif" % (name, anim)), save_all=True,
                     append_images=rows[1:], duration=hold, loop=0, disposal=1)
        strip = Image.new("RGBA", (W * 8 * z, H * len(ms) * z))
        for i, r in enumerate(rows):
            strip.paste(r, (0, i * H * z))
        strip.save(os.path.join(folder, "%s_8dir_%s_x4.png" % (name, anim)))


def main():
    root = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
    ap = argparse.ArgumentParser()
    ap.add_argument("--saida", default=os.path.join(root, "assets", "sprites", "iso"))
    ap.add_argument("--modelos", default=os.path.join(root, "art-source", "iso"))
    ap.add_argument("--previa")
    ap.add_argument("--personagem", default="todos",
                    help="protagonista, infectado, ferido ou todos (padrão)")
    a = ap.parse_args()
    os.makedirs(a.saida, exist_ok=True)
    todos = {"protagonista": (PROTAGONIST, protagonist), "infectado": (INFECTED, infected),
             "ferido": (FERIDO, ferido)}
    escolha = list(todos) if a.personagem == "todos" else [a.personagem]
    for char, fn in (todos[k] for k in escolha):
        sheet, ms_list = build(char, fn)
        check(sheet, char)
        indexed(sheet, char).save(os.path.join(a.saida, char["name"] + ".png"), transparency=0)
        with open(os.path.join(a.saida, char["name"] + ".json"), "w", encoding="utf-8",
                  newline="\n") as fh:
            fh.write(aseprite_json(char, ms_list))
        if a.previa:
            os.makedirs(a.previa, exist_ok=True)
            previews(sheet, char, a.previa)
        print(char["name"], sheet.size)
    if a.modelos != "nao":
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        import gerar_modelos_iso
        gerar_modelos_iso.write_all(a.modelos, a.saida)


if __name__ == "__main__":
    main()
