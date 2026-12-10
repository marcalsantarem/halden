"""Sprites isométricos de teste (T-046, decisão 30) gerados por código.

Modela o protagonista e o infectado comum com sólidos simples (elipsoides, cápsulas e
caixas arredondadas) e os renderiza por ray marching (numpy) com câmera ortográfica
elevada 30° acima do chão. Com 30°, uma direção diagonal do chão aparece com inclinação
2:1 na tela, a mesma do losango do piso isométrico. Cada pixel recebe uma cor das rampas
da paleta do sprite 2D (sem cor nova), conforme a luz; depois vêm contorno e sombra.

Saída, no formato "json-array" do Aseprite (o mesmo que src/match/sprite_sheet.gd lê):
  assets/sprites/iso/protagonista_iso_32x48.png/.json
  assets/sprites/iso/infectado_comum_iso_32x48.png/.json
Tags idle_<d> e walk_<d>, 4 quadros cada, para d em s, se, e, ne, n. As direções
sw, w e nw saem no jogo espelhando se, e e ne (flip_h).

Determinístico: mesma entrada, mesma saída.

Uso: python3 -I gerar_iso.py [--saida <pasta>] [--previa <pasta>]
  --saida: pasta dos PNG/JSON (padrão: assets/sprites/iso do repositório)
  --previa: grava também prévias ×6 (folhas, 8 direções lado a lado, GIFs)
"""
import argparse
import json
import math
import os
import sys

sys.dont_write_bytecode = True

import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

W, H = 32, 48
FOOT = (16, 46)  # pé (origem do modelo) dentro do quadro; igual a SpriteSheet.FOOT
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

# Rampas (escuro -> claro) tiradas das paletas de scripts/art/aseprite/*.lua
PROTAGONIST = {
    "name": "protagonista_iso_32x48",
    "ms": {"idle": [260] * 4, "walk": [140] * 4},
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
}
INFECTED = {
    "name": "infectado_comum_iso_32x48",
    "ms": {"idle": [340] * 4, "walk": [220, 160, 300, 180]},
    "ramps": {
        "skin": ["62594c", "7f7c69", "9d9a85", "b9b6a0"],
        "hair": ["24201b", "2f2a22", "3d362c"],
        "coat": ["222220", "2c2c29", "363632", "46433c", "57554d"],
        "blouse": ["3f4b49", "54635f", "6a7b76", "82958f"],
        "jeans": ["272d31", "374246", "4a575b", "617074"],
        "boots": ["2c2620", "443d33", "6a6152", "8b8270"],
    },
}
EYE_DARK, EYE_LIGHT = "a3201a", "ef4a3a"  # Infected.EYE_COLORS (olhos brilham no jogo)
BLOOD = ["4a1a17", "6e2520", "963528"]


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def rot_x(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]], dtype=float)


def rot_y(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]], dtype=float)


class Rig:
    """Sólidos e decalques em coordenadas locais (x direita do personagem, y frente, z cima)."""

    def __init__(self):
        self.prims = []
        self.decals = []
        self.upper = (np.eye(3), np.zeros(3), np.zeros(3))  # rotação, pivô, deslocamento

    def set_upper(self, rot, pivot, offset):
        self.upper = (rot, np.array(pivot, float), np.array(offset, float))

    def up(self, p):
        """Ponto do tronco para cima: inclinação em torno do pivô + balanço."""
        rot, pivot, off = self.upper
        return pivot + rot @ (np.array(p, float) - pivot) + off

    def ell(self, c, r, mat, upper=False):
        rot = self.upper[0] if upper else np.eye(3)
        c = self.up(c) if upper else np.array(c, float)
        self.prims.append(("ell", c, np.array(r, float), rot, mat))

    def box(self, c, half, rr, mat, upper=False):
        rot = self.upper[0] if upper else np.eye(3)
        c = self.up(c) if upper else np.array(c, float)
        self.prims.append(("box", c, np.array(half, float), rot, mat, rr))

    def cap(self, a, b, r, mat):
        self.prims.append(("cap", np.array(a, float), np.array(b, float), r, mat))

    def decal(self, p, color, upper=False):
        self.decals.append((self.up(p) if upper else np.array(p, float), color))


# ---------------------------------------------------------------- personagens

def legs(rig, mat_leg, mat_boot, feet, hip_z=20.0, hip_x=3.0, r=(2.6, 2.3)):
    """feet: [(passo y, altura) da perna esquerda (x<0), da direita (x>0)]."""
    for side, (step, lift) in zip((-1, 1), feet):
        hip = np.array([side * hip_x, 0.0, hip_z])
        ankle = np.array([side * hip_x, step, 3.0 + lift])
        knee = (hip + ankle) / 2 + np.array([0.0, 1.0 + 0.8 * lift, 0.0])
        rig.cap(hip, knee, r[0], mat_leg)
        rig.cap(knee, ankle, r[1], mat_leg)
        rig.box(ankle + np.array([0.0, 1.2, -1.2]), (2.2, 3.4, 1.9), 1.2, mat_boot)


def protagonist(anim, i):
    rig = Rig()
    if anim == "idle":
        b = [0.0, -0.5, -1.0, -0.5][i]
        feet = [(0.0, 0.0), (0.0, 0.0)]
        swing = [0.0, 0.0]
    else:
        p = i * math.pi / 2
        c, s = math.cos(p), math.sin(p)
        b = -0.9 * abs(c)
        feet = [(5.0 * c, 2.0 * max(0.0, s)), (-5.0 * c, 2.0 * max(0.0, -s))]
        swing = [-3.5 * c, 0.8 * c]
    legs(rig, "pants", "boots", feet)
    rig.set_upper(np.eye(3), (0, 0, 20), (0, 0, b))
    # tronco
    rig.box((0, 0, 29), (6.5, 3.6, 9), 3.0, "jacket", True)
    rig.box((0, 2.9, 29.5), (1.7, 1.0, 7.0), 0.8, "shirt", True)
    rig.cap(rig.up((-4.8, 3.8, 36.5)), rig.up((4.6, 3.8, 22.5)), 0.85, "leather")
    # mochila
    rig.box((0, -5.9, 29.5), (5.0, 2.6, 6.6), 1.8, "pack", True)
    rig.box((0, -8.3, 27.0), (3.2, 0.8, 3.0), 0.6, "pack", True)
    rig.cap(rig.up((-3.6, -3.4, 36.5)), rig.up((-3.6, -6.0, 35.0)), 0.8, "leather")
    rig.cap(rig.up((3.6, -3.4, 36.5)), rig.up((3.6, -6.0, 35.0)), 0.8, "leather")
    # cabeça
    rig.cap(rig.up((0, 0, 37)), rig.up((0, 0.3, 40)), 1.8, "skin")
    rig.ell((0, 0.7, 43.5), (3.9, 3.9, 4.8), "skin", True)
    rig.ell((0, -1.1, 45.4), (4.15, 4.0, 4.3), "hair", True)
    for x in (-1.5, 1.5):
        rig.decal((x, 4.35, 43.2), OUTLINE, True)
    # braço esquerdo solto (balança ao andar)
    sh = rig.up((-7.8, 0, 35.5))
    el = sh + np.array([0.0, swing[0] * 0.5, -7.5])
    ha = el + np.array([0.0, swing[0], -6.5])
    rig.cap(sh, el, 2.2, "jacket")
    rig.cap(el, ha, 2.0, "jacket")
    rig.ell(ha + np.array([0, 0, -1.6]), (1.7, 1.7, 1.8), "skin")
    # braço direito com a lanterna apontada para a frente
    sh = rig.up((7.8, 0, 35.5))
    el = rig.up((8.4, 1.0, 28.5)) + np.array([0, 0, swing[1] * 0.3])
    ha = rig.up((7.4, 6.2, 27.5)) + np.array([0, swing[1], swing[1] * 0.3])
    rig.cap(sh, el, 2.2, "jacket")
    rig.cap(el, ha, 2.0, "jacket")
    rig.ell(ha, (1.8, 1.8, 1.8), "skin")
    rig.box(ha + np.array([0, 2.6, 0.4]), (1.3, 2.2, 1.3), 0.5, "metal")
    rig.ell(ha + np.array([0, 4.7, 0.4]), (1.25, 0.7, 1.25), "lens")
    return rig


def infected(anim, i):
    rig = Rig()
    if anim == "idle":
        lean = math.radians([12, 13, 14, 13][i])
        roll = math.radians([0, 1.5, 0, -1.5][i])
        b = [0.0, -0.3, -0.6, -0.3][i]
        feet = [(0.5, 0.0), (-0.5, 0.0)]
        reach = [0.0, 0.4, 0.8, 0.4][i]
        arm_dz = [0.0, -0.4, -0.8, -0.4][i]
    else:
        p = i * math.pi / 2
        c, s = math.cos(p), math.sin(p)
        lean = math.radians(15 + 2 * s)
        roll = math.radians(5 * c)
        b = -1.0 * abs(c)
        # perna esquerda dá o passo; a direita é arrastada (sem levantar)
        feet = [(5.0 * c, 1.6 * max(0.0, s)), (-3.0 * c, 0.0)]
        reach = 0.6 * s
        arm_dz = -0.8 * abs(c)
    legs(rig, "jeans", "boots", feet, hip_x=3.1)
    rig.set_upper(rot_x(lean) @ rot_y(roll), (0, 0, 20), (0, 0, b))
    # casaco aberto sobre a blusa
    rig.box((0, 0, 28), (6.8, 3.8, 10), 3.0, "coat", True)
    rig.box((0, 3.0, 28.5), (2.4, 1.0, 8.0), 0.8, "blouse", True)
    # cabeça caída para a frente
    rig.cap(rig.up((0, 0.3, 37)), rig.up((0, 1.4, 39.5)), 1.8, "skin")
    rig.ell((0, 2.0, 42.3), (3.9, 3.9, 4.6), "skin", True)
    rig.ell((0, 0.0, 44.0), (4.1, 4.0, 4.2), "hair", True)
    rig.ell((1.6, 0.0, 46.6), (1.6, 1.6, 1.3), "hair", True)  # tufo desgrenhado
    for x in (-1.5, 1.5):
        rig.decal((x, 5.75, 42.0), EYE_LIGHT, True)
        rig.decal((x, 5.75, 41.0), EYE_DARK, True)
    rig.decal((0.4, 5.6, 39.6), BLOOD[1], True)  # boca
    for p, k in [((-1.0, 4.1, 32.0), 2), ((1.2, 4.1, 29.0), 1), ((-0.5, 4.1, 25.5), 0),
                 ((4.5, 4.0, 33.5), 1), ((-5.0, 3.9, 22.5), 0), ((5.5, -3.9, 30.0), 1)]:
        rig.decal(p, BLOOD[k], True)
    # braços estendidos para a frente
    for side in (-1, 1):
        sh = rig.up((side * 7.6, 0.5, 35.0))
        lag = 0.5 * side * (reach if anim == "walk" else 0.0)
        el = sh + np.array([-side * 0.3, 4.2 + lag, -1.2 + arm_dz])
        ha = sh + np.array([-side * 0.8, 8.2 + reach + lag, -1.6 + arm_dz])
        rig.cap(sh, el, 2.2, "coat")
        rig.cap(el, ha, 1.9, "coat")
        rig.ell(ha + np.array([0, 1.6, -0.3]), (1.8, 2.0, 1.6), "skin")
    return rig


# ---------------------------------------------------------------- render

def heading(f):
    fx, fy = f
    n = math.hypot(fx, fy)
    fx, fy = fx / n, fy / n
    # colunas: direita local, frente local, cima
    return np.array([[fy, fx, 0.0], [-fx, fy, 0.0], [0.0, 0.0, 1.0]])


def to_world(rig, g):
    prims = []
    for pr in rig.prims:
        if pr[0] == "cap":
            prims.append(("cap", g @ pr[1], g @ pr[2], pr[3], pr[4]))
        else:
            prims.append((pr[0], g @ pr[1], pr[2], g @ pr[3]) + pr[4:])
    decals = [(g @ p, c) for p, c in rig.decals]
    return prims, decals


def sdf_all(prims, pts):
    out = np.empty((len(prims), len(pts)))
    for k, pr in enumerate(prims):
        if pr[0] == "cap":
            a, b, r = pr[1], pr[2], pr[3]
            pa, ba = pts - a, b - a
            h = np.clip(pa @ ba / (ba @ ba), 0.0, 1.0)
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
    dists = sdf_all(prims, pts)
    owner = dists.argmin(axis=0)
    e = 0.25
    n = np.stack([sdf_all(prims, pts + d).min(axis=0) - sdf_all(prims, pts - d).min(axis=0)
                  for d in (np.array([e, 0, 0]), np.array([0, e, 0]), np.array([0, 0, e]))], 1)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    light = 0.2 + 0.85 * np.clip(n @ LIGHT, 0.0, 1.0)

    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()
    depth = np.full((H, W), np.inf)
    part = np.full((H, W), -1)
    for k in np.nonzero(hit)[0]:
        y, x = divmod(int(k), W)
        mat = prims[owner[k]][-1] if prims[owner[k]][0] != "box" else prims[owner[k]][4]
        ramp = ramps[mat]
        level = min(len(ramp) - 1, int(light[k] * len(ramp)))
        px[x, y] = rgb(ramp[level]) + (255,)
        depth[y, x] = t[k]
        part[y, x] = owner[k]
    # contorno interno: pixel atrás de uma borda de profundidade escurece
    dark = []
    for y in range(H):
        for x in range(W):
            if part[y, x] < 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                xx, yy = x + dx, y + dy
                if (0 <= xx < W and 0 <= yy < H and part[yy, xx] >= 0
                        and part[yy, xx] != part[y, x] and depth[y, x] - depth[yy, xx] > 3.0):
                    dark.append((x, y))
                    break
    for x, y in dark:
        px[x, y] = rgb(OUTLINE) + (255,)
    # decalques (olhos, sangue) só onde a superfície do ponto está visível
    for p, color in decals:
        x = int(math.floor(FOOT[0] + p @ RIGHT))
        y = int(math.floor(FOOT[1] - p @ UP))
        if 0 <= x < W and 0 <= y < H and part[y, x] >= 0 and p @ VIEW + NEAR <= depth[y, x] + 1.2:
            px[x, y] = rgb(color) + (255,)
    # contorno externo
    mask = [[part[y, x] >= 0 for x in range(W)] for y in range(H)]
    for y in range(H):
        for x in range(W):
            if mask[y][x]:
                continue
            if any(0 <= x + dx < W and 0 <= y + dy < H and mask[y + dy][x + dx]
                   for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                px[x, y] = rgb(OUTLINE) + (255,)
    # sombra no chão (opaca na cor do contorno, como na folha 2D), por baixo de tudo
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sp = out.load()
    for y in range(H):
        for x in range(W):
            gx = x + 0.5 - FOOT[0]
            gy = (FOOT[1] - (y + 0.5)) / math.sin(THETA)
            if (gx / 7.5) ** 2 + (gy / 6.0) ** 2 <= 1.0:
                sp[x, y] = rgb(OUTLINE) + (255,)
    out.alpha_composite(img)
    return out


# ---------------------------------------------------------------- folha

def build(char, rig_fn):
    frames, tags, images = [], [], []
    for d, f in DIRS:
        for anim in ("idle", "walk"):
            start = len(images)
            for i in range(4):
                images.append(render(rig_fn(anim, i), f, char["ramps"]))
                frames.append(char["ms"][anim][i])
            tags.append({"name": "%s_%s" % (anim, d), "from": start, "to": len(images) - 1,
                         "direction": "forward", "color": "#000000ff"})
    sheet = Image.new("RGBA", (W * len(images), H), (0, 0, 0, 0))
    for k, im in enumerate(images):
        sheet.paste(im, (k * W, 0))
    data = {
        "frames": [{
            "filename": "%s %d.aseprite" % (char["name"], k),
            "frame": {"x": k * W, "y": 0, "w": W, "h": H},
            "rotated": False,
            "trimmed": False,
            "spriteSourceSize": {"x": 0, "y": 0, "w": W, "h": H},
            "sourceSize": {"w": W, "h": H},
            "duration": ms,
        } for k, ms in enumerate(frames)],
        "meta": {
            "app": "scripts/art/iso/gerar_iso.py",
            "version": "1",
            "image": char["name"] + ".png",
            "format": "RGBA8888",
            "size": {"w": sheet.width, "h": H},
            "scale": "1",
            "frameTags": tags,
        },
    }
    return sheet, data


def tag_frames(sheet, data, name):
    tag = next(t for t in data["meta"]["frameTags"] if t["name"] == name)
    return [sheet.crop((k * W, 0, k * W + W, H)) for k in range(tag["from"], tag["to"] + 1)]


def previews(sheet, data, name, folder, z=6):
    bg = (58, 60, 68, 255)

    def flat(im):
        b = Image.new("RGBA", im.size, bg)
        b.alpha_composite(im)
        return b.resize((im.width * z, im.height * z), Image.NEAREST)

    flat(sheet).save(os.path.join(folder, name + "_folha_x6.png"))
    order = ["s", "se", "e", "ne", "n", "nw", "w", "sw"]
    for anim in ("idle", "walk"):
        strips = []
        for i in range(4):
            row = Image.new("RGBA", (W * 8, H), (0, 0, 0, 0))
            for k, d in enumerate(order):
                im = tag_frames(sheet, data, "%s_%s" % (anim, MIRRORS.get(d, d)))[i]
                if d in MIRRORS:
                    im = im.transpose(Image.FLIP_LEFT_RIGHT)
                row.paste(im, (k * W, 0))
            strips.append(flat(row))
        strips[0].save(os.path.join(folder, "%s_8dir_%s_x6.png" % (name, anim)))
        ms = [f["duration"] for f in data["frames"][:4]] if anim == "idle" else \
            [f["duration"] for f in data["frames"][4:8]]
        strips[0].save(os.path.join(folder, "%s_8dir_%s_x6.gif" % (name, anim)),
                       save_all=True, append_images=strips[1:], duration=ms, loop=0)


def main():
    root = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
    ap = argparse.ArgumentParser()
    ap.add_argument("--saida", default=os.path.join(root, "assets", "sprites", "iso"))
    ap.add_argument("--previa")
    a = ap.parse_args()
    os.makedirs(a.saida, exist_ok=True)
    for char, fn in ((PROTAGONIST, protagonist), (INFECTED, infected)):
        sheet, data = build(char, fn)
        sheet.save(os.path.join(a.saida, char["name"] + ".png"))
        with open(os.path.join(a.saida, char["name"] + ".json"), "w", encoding="utf-8") as fh:
            json.dump(data, fh, indent=1, ensure_ascii=False)
            fh.write("\n")
        if a.previa:
            os.makedirs(a.previa, exist_ok=True)
            previews(sheet, data, char["name"], a.previa)
        print(char["name"], sheet.size)


if __name__ == "__main__":
    main()
