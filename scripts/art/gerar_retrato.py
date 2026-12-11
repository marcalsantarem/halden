"""Retrato do protagonista para a UI (T-060): rosto e busto 64 x 64, expressão cansada.

Mesma paleta e roupa do sprite iso (assets/sprites/iso/protagonista_iso_48x48.png): gorro escuro,
cabelo castanho, pele em 4 tons, jaqueta oliva, camisa cinza e a alça marrom da bolsa na diagonal.
Desenho só por código (Python + Pillow), pixel a pixel, luz do alto à esquerda, contorno 1a1814,
fundo transparente (a moldura é da UI). Determinístico: mesma entrada, mesma saída.

Uso: python3 -I scripts/art/gerar_retrato.py [--saida <arquivo.png>] [--previa <pasta>]
"""
import argparse
import math
import os
import sys

sys.dont_write_bytecode = True

from PIL import Image  # noqa: E402

N = 64
OFF = 5  # desloca o desenho para cima (mais busto no quadro)
# Cores do sprite do protagonista (nenhuma nova).
CORES = {
    "contorno": "1a1814",
    "gorro 0": "24201b", "gorro 1": "2f2a22", "gorro 2": "3d362c",
    "cabelo 0": "463126", "cabelo 1": "593f30", "cabelo 2": "6e4c36",
    "pele 0": "875641", "pele 1": "ab765a", "pele 2": "cb9674", "pele 3": "dda884",
    "jaqueta 0": "2d2e21", "jaqueta 1": "393a2a", "jaqueta 2": "484734", "jaqueta 3": "51503b",
    "jaqueta 4": "5f5d46",
    "camisa 0": "453f36", "camisa 1": "555046", "camisa 2": "62594c",
    "olho": "fcfaef", "olho 1": "ddd9c1",
}


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def rnd(*v):
    h = 2166136261
    for x in v:
        h = ((h ^ (int(x) & 0xFFFFFFFF)) * 16777619) & 0xFFFFFFFF
    h ^= h >> 13
    h = (h * 0x5BD1E995) & 0xFFFFFFFF
    h ^= h >> 15
    return h / 4294967296.0


def head_half_width(y):
    """Meia largura do rosto na linha y (crânio largo, queixo estreito)."""
    if y < 12 or y > 46:
        return -1
    if y <= 30:
        t = (y - 30) / 18.0
        return 12.0 * math.sqrt(max(0.0, 1 - t * t))
    t = (y - 30) / 16.5
    return 12.0 - 6.5 * t ** 1.5


def cor(x, y):
    """Nome da cor do pixel (x, y) ou None (transparente). x, y no centro do pixel."""
    cx = 32.0
    dx = x - cx
    hw = head_half_width(y)
    in_head = hw > 0 and abs(dx) <= hw

    # --- gorro (por cima de tudo na cabeça) ---
    if 9 <= y < 25:
        gw = 14.5 * math.sqrt(max(0.0, 1 - ((y - 25) / 16.0) ** 2))
        if abs(dx) <= gw:
            if y >= 21:  # barra dobrada
                if int(x) % 3 == 0:
                    return "gorro 0"
                return "gorro 1" if dx > 4 else "gorro 2"
            if int(x + (y // 2)) % 4 == 0:
                return "gorro 1"  # tricô
            if dx < -4 and y < 17:
                return "gorro 2"
            return "gorro 1" if dx > 6 else "gorro 2"

    # --- orelhas ---
    if 28 <= y < 36 and 11.5 <= abs(dx) < 14.5 - abs(y - 31.5) * 0.25:
        return "pele 1" if dx < 0 else "pele 0"

    # --- pescoço ---
    if 42 <= y < 54 and abs(dx) < 6.5 and not in_head:
        return "pele 0" if dx > 1 or y < 47 else "pele 1"

    # --- rosto ---
    if in_head and y >= 25:
        ax, ay = abs(dx), y
        # cabelo nas têmporas, saindo do gorro
        if y < 29 and ax > hw - 2.5:
            return "cabelo 1" if dx < 0 else "cabelo 0"
        # sobrancelhas: a ponta de dentro sobe (cansado, preocupado)
        if 28 <= y < 30 and 3 <= ax < 9:
            lift = 1 if ax < 5 else 0
            if y == 28 + (0 if lift else 1) or (y == 29 and lift == 0):
                return "cabelo 0"
        # olhos semicerrados: pálpebra pesada, íris escura, um pixel de brilho
        if 30 <= y < 33 and 3.5 <= ax < 8.5:
            if y == 30:
                return "pele 0"  # pálpebra
            if y == 31:
                if 5 <= ax < 7:
                    return "contorno"
                return "olho 1" if ax < 7.5 else "pele 1"
            return "pele 0" if 4 <= ax < 8 else "pele 1"  # olheira
        if y == 33 and 4 <= ax < 8:
            return "pele 1"  # olheira (embaixo)
        # nariz: luz à esquerda, sombra à direita, narinas
        if 31 <= y < 38 and 0 <= dx < 1.5:
            return "pele 1"
        if y == 38 and -2 <= dx < 3:
            return "pele 0" if abs(dx) > 0.5 else "pele 1"
        # boca reta, cantos caídos
        if y == 41 and -3.5 <= dx < 4:
            return "cabelo 0"
        if y == 42 and 4 <= ax < 5:
            return "pele 0"
        if y == 43 and -2 <= dx < 2:
            return "pele 1"  # lábio de baixo
        # barba por fazer (queixo e maxilar)
        if y >= 39 and ax > hw - 3 and rnd(int(x), int(y), 7) < 0.4:
            return "pele 0"
        if y >= 44 and rnd(int(x), int(y), 8) < 0.35:
            return "pele 1" if dx < 0 else "pele 0"
        if y >= 40 and ax < hw - 2 and rnd(int(x), int(y), 11) < 0.12:
            return "pele 1"
        # luz: borda esquerda clara, direita escura
        e = dx / max(hw, 1)
        if e > 0.72:
            return "pele 0"
        if e > 0.35:
            return "pele 1"
        if e < -0.55 and y < 40:
            return "pele 3"
        if y > 44:
            return "pele 1"
        return "pele 2" if e > -0.2 or y > 38 else "pele 3"

    # --- busto: jaqueta, gola, camisa, alça ---
    if y >= 50:
        sh = 12 + (y - 50) * 4.0  # ombros abrem
        sh = min(sh, 30.5)
        if abs(dx) <= sh:
            # camisa no V da gola
            if y >= 54 and abs(dx) < 5 - (y - 54) * 0.4:
                return "camisa 2" if dx < 0 else "camisa 1"
            if abs(dx) < 8 and y < 57 and abs(dx) > 5 - (y - 54) * 0.4 and abs(dx) > 4:
                return "jaqueta 4" if dx < 0 else "jaqueta 2"  # gola
            # alça: do ombro direito (da tela) ao quadril esquerdo
            s = (dx - 14) + (y - 50) * 1.2
            if -2 <= s < 2.5:
                return "cabelo 2" if s < 0 else ("cabelo 1" if s < 1.5 else "cabelo 0")
            # costura do ombro e dobras
            if abs(abs(dx) - 20) < 0.6 and y > 55:
                return "jaqueta 1"
            if int(x * 0.7 + y) % 9 == 0 and abs(dx) > 8 and rnd(int(x), int(y), 9) < 0.6:
                return "jaqueta 2"
            e = dx / sh
            if e < -0.7:
                return "jaqueta 4"
            if e < -0.1:
                return "jaqueta 3" if rnd(int(x), int(y), 10) < 0.2 else "jaqueta 4"
            if e < 0.6:
                return "jaqueta 3"
            return "jaqueta 2" if e < 0.85 else "jaqueta 1"
    return None


def gerar():
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    px = img.load()
    for y in range(N):
        for x in range(N):
            c = cor(x + 0.5, y + OFF)
            if c:
                px[x, y] = rgb(CORES[c])
    # contorno externo
    out = img.copy()
    po = out.load()
    for y in range(N):
        for x in range(N):
            if px[x, y][3]:
                continue
            for ddx, ddy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                xx, yy = x + ddx, y + ddy
                if 0 <= xx < N and 0 <= yy < N and px[xx, yy][3]:
                    po[x, y] = rgb(CORES["contorno"])
                    break
    # linhas internas: queixo sobre o pescoço e borda do gorro sobre a testa
    for x in range(N):
        for y in range(1, N):
            a, b = px[x, y - 1], px[x, y]
            if a[3] and b[3]:
                ca = [k for k, v in CORES.items() if rgb(v) == a][0]
                cb = [k for k, v in CORES.items() if rgb(v) == b][0]
                if (ca.startswith("pele") and cb.startswith(("jaqueta", "camisa"))) or \
                        (ca.startswith("gorro") and (cb.startswith("pele") or cb.startswith("cabelo"))):
                    po[x, y] = rgb(CORES["contorno"])
    # queixo: separa rosto do pescoço
    for y in range(40 - OFF, 49 - OFF):
        for x in range(N):
            hw = head_half_width(y + OFF)
            if hw > 0 and abs(x + 0.5 - 32) <= hw and y + 1 < N and not (
                    abs(x + 0.5 - 32) <= head_half_width(y + 1 + OFF)) and abs(x + 0.5 - 32) < 7 and po[x, y + 1][3]:
                po[x, y + 1] = rgb(CORES["contorno"])
    return out


def main():
    repo = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--saida", default=os.path.join(repo, "assets", "ui", "retrato_protagonista.png"))
    ap.add_argument("--previa", default=None)
    a = ap.parse_args()
    img = gerar()
    os.makedirs(os.path.dirname(a.saida), exist_ok=True)
    img.save(a.saida, optimize=False)
    print(f"retrato em {a.saida}")
    if a.previa:
        os.makedirs(a.previa, exist_ok=True)
        fundo = (40, 38, 34, 255)
        x4 = Image.new("RGBA", (N, N), fundo)
        x4.alpha_composite(img)
        x4.resize((N * 4, N * 4), Image.NEAREST).save(os.path.join(a.previa, "retrato_x4.png"))
        # ao lado do protagonista (quadro idle_s), ambos x4
        sprite = os.path.join(repo, "assets", "sprites", "iso", "protagonista_iso_48x48.png")
        lado = Image.new("RGBA", (N + 8 + 48, N), fundo)
        lado.alpha_composite(img, (0, 0))
        if os.path.exists(sprite):
            lado.alpha_composite(Image.open(sprite).convert("RGBA").crop((0, 0, 48, 48)), (N + 8, N - 48))
        lado.resize((lado.width * 4, lado.height * 4), Image.NEAREST).save(
            os.path.join(a.previa, "retrato_e_protagonista_x4.png"))
        print(f"prévias em {a.previa}")


if __name__ == "__main__":
    main()
