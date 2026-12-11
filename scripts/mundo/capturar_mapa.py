#!/usr/bin/env python3
"""Captura de um mapa de data/mundo/ inteiro (vista iso, sem luz), para conferir o traçado (T-096).

Uso (na raiz do repositório):  python3 scripts/mundo/capturar_mapa.py <mapa> <saída.png> [escala] [cômodo]
Ex.:  python3 scripts/mundo/capturar_mapa.py ruas docs/arte/m6/mapa_ruas_x1.png
cômodo (T-097, interiores): vista com o jogador nesse cômodo ("so_em"/"fora_de" como no jogo; ex.: um
cômodo dos fundos mostra as divisórias cortadas). Sem ele, desenha tudo.
Lê o JSON do mapa e as peças já geradas do kit (assets/tiles/iso/*.png); monta com o compositor das
prévias do AG08 (Scene de scripts/art/iso/gerar_cenario_iso.py, só leitura). Chão com o mesmo
sorteio do WorldMap (weighted/variant); protagonista na chegada e os infectados de "inimigos".
"""
import json, os, sys

sys.dont_write_bytecode = True
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
sys.path.insert(0, os.path.join(ROOT, 'scripts', 'art', 'iso'))
from PIL import Image  # noqa: E402
import gerar_cenario_iso as G  # noqa: E402

M64 = (1 << 64) - 1


def i64(v):
    v &= M64
    return v - (1 << 64) if v >> 63 else v


def gd_mod(a, b):  # % do GDScript (trunca para zero)
    r = abs(a) % abs(b)
    return -r if a < 0 else r


def gd_div(a, b):
    q = abs(a) // abs(b)
    return -q if (a < 0) != (b < 0) else q


def variant(x, y, n):
    if n <= 1:
        return 0
    hh = abs(i64((x * 73856093) ^ (y * 19349663)))
    return 0 if hh % 5 < 3 else 1 + gd_mod(gd_div(hh, 5), n - 1)


def weighted(x, y, seed, weights):
    hh = abs(gd_mod(i64(i64((x * 73856093) ^ (y * 19349663) ^ (seed * 83492791)) * 2654435761), 1000003))
    total = sum(weights)
    r = (hh % 10007) / 10007.0 * total
    acc = 0.0
    for k, w in enumerate(weights):
        acc += w
        if r < acc:
            return k
    return len(weights) - 1


def main():
    ident, out = sys.argv[1], sys.argv[2]
    scale = int(sys.argv[3]) if len(sys.argv) > 3 else 1
    room = sys.argv[4] if len(sys.argv) > 4 else None
    manifest = json.load(open(os.path.join(ROOT, 'assets', 'tiles', 'iso', 'kit_iso.json')))
    data = json.load(open(os.path.join(ROOT, 'data', 'mundo', ident + '.json')))
    imgs = {}
    for p in manifest['pecas']:
        imgs[p['nome']] = Image.open(os.path.join(ROOT, 'assets', 'tiles', 'iso', p['arquivo'])).convert('RGBA')
    s = G.Scene(manifest, imgs, ROOT)
    for a in data.get('chao', []):
        names = a.get('pecas', [a.get('peca')])
        ws = a.get('pesos', [])
        x0, y0, w, h = a['area']
        for y in range(y0, y0 + h):
            for x in range(x0, x0 + w):
                k = weighted(x, y, a.get('semente', 0), ws) if len(ws) == len(names) else variant(x, y, len(names))
                s.floor[(x, y)] = names[k]
    for o in data.get('objetos', []):
        if o.get('fase', 'dia') != 'dia':
            continue
        if room is not None and (('so_em' in o and room not in o['so_em']) or room in o.get('fora_de', [])):
            continue
        s.put(o['peca'], o['celula'][0], o['celula'][1])
    j = data.get('jogador', [0, 0])
    s.actor(j[0], j[1])
    sheet = os.path.join(ROOT, 'assets', 'sprites', 'iso', 'infectado_comum_iso_48x48.png')
    foe = Image.open(sheet).convert('RGBA').crop((0, 0, 48, 48)) if os.path.exists(sheet) else None
    for f in data.get('inimigos', []):
        s.actor(f['celula'][0] + 0.5, f['celula'][1] + 0.5, foe)
    img, _ = s.render()
    if scale != 1:
        img = img.resize((img.width * scale, img.height * scale), Image.NEAREST)
    img.save(out)
    print(out, img.size)


if __name__ == '__main__':
    main()
