#!/usr/bin/env python3
"""Gera data/mundo/floresta.json (T-072). Determinístico. Peças em P (troque pelas da T-070)."""
import json, math, sys

KIT = json.load(open(sys.argv[1] + '/assets/tiles/iso/kit_iso.json'))
HAS = {p['nome'] for p in KIT['pecas']}
INFO = {p['nome']: p for p in KIT['pecas']}

def pick(*names):
    for n in names:
        if n in HAS:
            return n
    raise SystemExit('nenhuma peça: %s' % (names,))

# Peças (a primeira que existir no kit; as da T-070 primeiro).
P = {
    'grama': [pick('chao_mato', 'chao_grama'), pick('chao_mato_b', 'chao_grama_b'), pick('chao_folhas', 'chao_grama_c'), pick('chao_terra_b')],
    'trilha': [pick('chao_trilha', 'chao_terra'), pick('chao_trilha_b', 'chao_terra_b'), pick('chao_lama')],
    'lama_pneu': pick('chao_lama_pneu', 'chao_lama_trilha'),
    'cascalho': [pick('chao_cascalho'), pick('chao_cascalho_b')],
    'piso_casa': pick('chao_madeira', 'chao_calcada'),
    'arvores': [pick('pinheiro_a'), pick('pinheiro_b'), pick('pinheiro_c'), pick('arvore_a'), pick('arvore_b')],
    'sub': [pick('arbusto_a'), pick('arbusto_b'), pick('samambaia_a', 'tufo_grama_b'), pick('tufo_grama_a'), pick('tufo_grama_c')],
    'cerca_y': pick('cerca_arame_y', 'guard_rail_y'),
    'cerca_x': pick('cerca_arame_x', 'guard_rail_x'),
    'portao_y': pick('portao_cadeado_y', 'cavalete_y'),
    'portao_x': pick('portao_cadeado_x', 'cavalete_x'),
    'portao_aberto_y': pick('portao_aberto_y', 'portao_halden_aberto_y') if 'portao_aberto_y' in HAS else '',
    'portao_aberto_x': pick('portao_aberto_x') if 'portao_aberto_x' in HAS else '',
    'parede': 'manutencao' if 'parede_manutencao_lisa_x' in HAS else 'motel_ext',
    'canto': pick('canto_manutencao', 'canto_motel_ext'),
    'bancada': pick('bancada_x', 'balcao_x'),
    'pe_de_cabra': pick('pe_de_cabra', 'pe_de_cabra_chao', 'caixa_papelao'),
    'toras': pick('pilha_toras_x', 'tronco_x'),
    'maquina': pick('trator_florestal_x', 'maquina_florestal_x', 'cacamba_x'),
    'motosserra': pick('motosserra', 'pneu'),
    'galao': pick('galao', 'caixa_papelao'),
    'lona': pick('lona', 'decal_lixo_a'),
    'cervo': pick('cervo_morto', 'cervo_morto_x', 'decal_terra'),
    'terra_revirada': pick('decal_terra_revirada', 'decal_terra'),
    'placa_halden': pick('placa_halden_y', 'placa_obras_y'),
    'placa_captacao': pick('placa_captacao_x', 'placa_obras_x'),
    'placa_talhao': pick('placa_talhao_x', 'placa_curva_x'),
    'placa_trilha': pick('placa_trilha_ashford_x'),
    'poste': pick('poste_portao', 'poste_madeira'),
}

W, H = 110, 96
CELL = 16
objs, floor, solids, inter = [], [], [], []
occupied = set()

def h(x, y, s=0):
    v = (x * 73856093) ^ (y * 19349663) ^ (s * 83492791)
    v = (v * 2654435761) % 4294967296
    return v / 4294967296.0

def free(cells):
    return all(c not in occupied and 0 <= c[0] < W and 0 <= c[1] < H for c in cells)

def place(name, x, y, predio='', extra=None, force=False):
    cw, ch = INFO[name]['celulas']
    cells = [(x + i, y + j) for i in range(cw) for j in range(ch)]
    if not force and not free(cells):
        return False
    occupied.update(cells)
    o = {'peca': name, 'celula': [x, y]}
    if predio:
        o['predio'] = predio
    if extra:
        o.update(extra)
    objs.append(o)
    return True

# --- Trilha: polilinha (células) ---
PATH = [(92, 80), (88, 74), (84, 70), (80, 64), (74, 58), (70, 54), (66, 50), (62, 46), (58, 42),
        (56, 38), (54, 32), (54, 28), (50, 28), (46, 28), (42, 28), (36, 26), (30, 22), (24, 19),
        (22, 16), (22, 12), (22, 9)]

def dist_seg(px, py, a, b):
    ax, ay = a; bx, by = b
    dx, dy = bx - ax, by - ay
    t = max(0, min(1, ((px - ax) * dx + (py - ay) * dy) / float(dx * dx + dy * dy or 1)))
    return math.hypot(px - (ax + t * dx), py - (ay + t * dy))

def path_dist(x, y):
    return min(dist_seg(x + 0.5, y + 0.5, PATH[i], PATH[i + 1]) for i in range(len(PATH) - 1))

CLEARINGS = [  # [x, y, w, h]
    [66, 56, 18, 12],   # madeireira
    [50, 34, 10, 8],    # cervo
    [47, 15, 15, 16],   # casa de manutenção
    [86, 76, 12, 8],    # chegada (placa)
    [0, 3, 46, 7],      # estrada de serviço
]
def in_rect(x, y, r):
    return r[0] <= x < r[0] + r[2] and r[1] <= y < r[1] + r[3]

FENCE_X = 44   # cerca da Halden (eixo y, x = 44), de y = 10 até o fim
FENCE_Y = 14   # cerca da área de captação (eixo x, y = 14), de x = 0 até 44
ROAD = [0, 3, 46, 6]

# Chão
floor.append({'area': [0, 0, W, H], 'pecas': P['grama'], 'pesos': [0.45, 0.3, 0.17, 0.08], 'semente': 31})
floor.append({'area': ROAD, 'pecas': P['cascalho'], 'pesos': [0.7, 0.3], 'semente': 32})
trail_cells = [(x, y) for y in range(H) for x in range(W) if path_dist(x, y) <= 1.6]
# trilha em linhas horizontais contíguas (menos entradas no JSON)
rows = {}
for x, y in trail_cells:
    rows.setdefault(y, []).append(x)
for y in sorted(rows):
    xs = sorted(rows[y]); s = xs[0]; prev = s
    for x in xs[1:] + [None]:
        if x is None or x != prev + 1:
            floor.append({'area': [s, y, prev - s + 1, 1], 'pecas': P['trilha'], 'pesos': [0.55, 0.3, 0.15], 'semente': 33})
            if x is not None:
                s = x
        if x is not None:
            prev = x
# lama com marcas de pneu (madeireira)
floor.append({'area': [68, 62, 12, 1], 'peca': P['lama_pneu']})
floor.append({'area': [68, 65, 12, 1], 'peca': P['lama_pneu']})
floor.append({'area': [50, 19, 7, 5], 'peca': P['piso_casa']})

# --- Cercas ---
gate_y = 27  # portão da cerca Halden: células (44, 27..30)
y = 10
while y < H:
    if gate_y <= y < gate_y + 4:
        y += 1; continue
    if y + 1 < H and not (gate_y <= y + 1 < gate_y + 4):
        place(P['cerca_y'], FENCE_X, y, force=True); y += 2
    else:
        solids.append([FENCE_X, y, 0.6, 1]); occupied.add((FENCE_X, y)); y += 1
gate = {'bloqueio': 'portao_cerca'}
if P['portao_aberto_y']:
    gate['peca_aberta'] = P['portao_aberto_y']
place(P['portao_y'], FENCE_X, gate_y, extra=gate, force=True)

gate_x = 20  # portão da captação: células (20..23, 14)
x = 0
while x < FENCE_X:
    if gate_x <= x < gate_x + 4:
        x += 1; continue
    if x + 1 < FENCE_X and not (gate_x <= x + 1 < gate_x + 4):
        place(P['cerca_x'], x, FENCE_Y, force=True); x += 2
    else:
        solids.append([x, FENCE_Y, 1, 0.6]); occupied.add((x, FENCE_Y)); x += 1
gate2 = {'bloqueio': 'portao_captacao'}
if P['portao_aberto_x']:
    gate2['peca_aberta'] = P['portao_aberto_x']
place(P['portao_x'], gate_x, FENCE_Y, extra=gate2, force=True)
# canto das cercas
solids.append([FENCE_X, FENCE_Y, 0.6, 0.6])
# a cerca Halden fecha a estrada a leste (x = 44, y 0..10)
solids.append([FENCE_X + 0.125, 0, 0.5, 10])
# reserva a faixa das cercas
for yy in range(H):
    for dx in (-1, 0, 1):
        occupied.add((FENCE_X + dx, yy)) if yy >= 9 else None
for xx in range(FENCE_X + 1):
    for dy in (-1, 0, 1):
        occupied.add((xx, FENCE_Y + dy))

# --- Casa de manutenção [50, 18, 7, 6] (paredes x nas linhas 18 e 24, y nas 50 e 57) ---
walls = [
    {'predio': 'manutencao', 'estilo': P['parede'], 'eixo': 'x', 'linha': 19, 'de': 50, 'ate': 57, 'janelas': [52, 55]},
    {'predio': 'manutencao', 'estilo': P['parede'], 'eixo': 'y', 'linha': 50, 'de': 19, 'ate': 24},
    {'predio': 'manutencao', 'estilo': P['parede'], 'eixo': 'x', 'linha': 24, 'de': 50, 'ate': 57, 'portas': [53], 'janelas': [51, 55]},
    {'predio': 'manutencao', 'estilo': P['parede'], 'eixo': 'y', 'linha': 57, 'de': 19, 'ate': 24, 'portas': [21]},
]
solids.append([53, 23.9, 1, 0.35])  # porta da frente trancada
for yy in range(17, 26):
    for xx in range(49, 59):
        occupied.add((xx, yy))
objs.append({'peca': P['canto'], 'celula': [57, 24], 'predio': 'manutencao'})
place(P['bancada'], 51, 20, 'manutencao', force=True)
place(P['bancada'], 52, 20, 'manutencao', force=True)
place(P['bancada'], 53, 20, 'manutencao', force=True)
place(P['pe_de_cabra'], 52, 20, 'manutencao', force=True) if P['pe_de_cabra'] != 'caixa_papelao' else None
place(P['galao'], 55, 22, 'manutencao', force=True)

# --- Madeireira (clareira [66, 56, 18, 12]) ---
place(P['toras'], 70, 57); place(P['toras'], 70, 58); place(P['toras'], 75, 57)
place(P['maquina'], 78, 59)
place(P['motosserra'], 74, 61)
place(P['galao'], 76, 61)
place(P['lona'], 71, 60)
place('pneu', 81, 62); place('toco', 68, 60); place('toco', 82, 58); place('toco', 72, 66)
place(P['placa_talhao'], 84, 68)

# --- Cervo (clareira [50, 34, 10, 8]) ---
place(P['terra_revirada'], 52, 35, force=True)
if P['cervo'] != P['terra_revirada']:
    place(P['cervo'], 53, 36, force=True)
place('decal_terra', 55, 37, force=True)

# --- Chegada: placa da trilha ---
place(P['placa_trilha'], 88, 82, force=True)

# --- Placas da cerca e estrada (portões abertos: postes) ---
place(P['placa_halden'], FENCE_X + 1, 24, force=True)
place(P['placa_captacao'], 25, FENCE_Y + 1, force=True)
for gx in (18, 26):
    place(P['poste'], gx, 9, force=True)
place(P['poste'], 2, 2, force=True); place(P['poste'], 2, 9, force=True)

# --- Mata: árvores e sub-bosque ---
def clear(x, y):
    if any(in_rect(x, y, r) for r in CLEARINGS):
        return True
    return path_dist(x, y) <= 2.6

for yy in range(H):
    for xx in range(W):
        if (xx, yy) in occupied or clear(xx, yy):
            continue
        r = h(xx, yy, 7)
        near = path_dist(xx, yy)
        dens = 0.18 if near <= 6 else (0.30 if near <= 14 else 0.22)
        if r < dens:
            k = int(h(xx, yy, 8) * 100)
            name = P['arvores'][0 if k < 34 else 1 if k < 60 else 2 if k < 75 else 3 if k < 85 else 4]
            place(name, xx, yy)
        elif r < dens + 0.10:
            k = int(h(xx, yy, 9) * len(P['sub']))
            place(P['sub'][k], xx, yy)
        elif r < dens + 0.11:
            place('pedra_a', xx, yy)
# troncos caídos e tocos perto da trilha
for (xx, yy, n) in [(86, 66, 'tronco_x'), (60, 50, 'tronco_y'), (40, 34, 'tronco_x'), (28, 28, 'tronco_y'), (90, 72, 'toco'), (63, 41, 'toco')]:
    place(n, xx, yy)
# decalques de folhas e galhos na trilha
for i, (xx, yy) in enumerate([(88, 76), (80, 66), (70, 55), (60, 44), (55, 30), (40, 27), (28, 21), (21, 11)]):
    objs.append({'peca': 'decal_folhas' if i % 2 == 0 else 'decal_galhos', 'celula': [xx, yy]})

# --- Interações ---
def it(id_, c, tipo, **kw):
    d = {'id': id_, 'celula': list(c), 'tipo': tipo}
    d.update(kw)
    inter.append(d)

it('placa_entrada', (89, 81), 'fala', fala='entrar_trilha')
it('marcas_pneu', (74, 64), 'fala', fala='marcas_pneu')
it('equipamentos', (77, 61), 'fala', fala='equipamentos')
it('ordem_servico', (72, 62), 'documento', documento='ordem_servico')
it('cervo', (54, 38), 'fala', fala='cervo_morto')
it('cerca_halden', (45, 34), 'fala', fala='cerca_halden')
it('placa_halden', (45, 25), 'fala', fala='placa_halden')
it('aviso_cerca', (45, 23), 'documento', documento='aviso_cerca')
it('casa_porta', (53, 25), 'fala', fala='casa_manutencao_trancada')
it('casa_fundos', (58, 21), 'fala', fala='casa_manutencao_aberta')
it('pe_de_cabra', (52, 21), 'item', item='pe_de_cabra', fala='pe_de_cabra')
it('anotacao_trabalhador', (55, 21), 'documento', documento='anotacao_trabalhador')
it('portao_cerca', (45, 28), 'forcar', fala_sem='cadeado_sem_ferramenta', fala='forcar_cadeado', abre='portao_cerca')
it('portao_captacao', (21, 15), 'forcar', fala_sem='cadeado_sem_ferramenta', fala='forcar_cadeado', abre='portao_captacao')
it('portoes_estrada', (22, 8), 'fala', fala='estrada_servico')
it('saida_estrada', (1, 6), 'trilha', fala='fim_trecho', destino='fim')

data = {
    'versao': 1,
    'tarefa': 'T-072',
    'descricao': 'Floresta (roteiro 7.3, decisão 41): trilha sinuosa da placa (SE) até a estrada de serviço (NO); madeireira, cervo morto, cerca da Halden com portão de cadeado, casa de manutenção (pé de cabra), cerca da área de captação com portão, estrada de serviço com portões abertos (fim provisório a oeste). Gerado por gerar_floresta.py (peças provisórias até a T-070).',
    'tamanho': [W, H],
    'fase': 'dia',
    'textos': 'floresta',
    'jogador': [91.5, 79.5],
    'entradas': {'trilha': {'celula': [91.5, 79.5], 'fala': 'entrar_trilha'}},
    'chao': floor,
    'paredes': walls,
    'objetos': objs,
    'solidos': solids,
    'luzes': [],
    'predios': [{'id': 'manutencao', 'area': [50, 19, 7, 5]}],
    'marcos': {
        'entrada': [91, 79], 'madeireira': [75, 61], 'cervo': [54, 37], 'cerca_halden': [44, 28],
        'casa_manutencao': [53, 21], 'deslizamento': [64, 48], 'deslizamento_soterra': [70, 54],
        'portao_captacao': [21, 14], 'estrada_servico': [22, 6], 'fim': [1, 6],
        'som_1': [84, 70], 'som_2': [62, 46], 'som_3': [40, 27], 'som_4': [24, 19],
    },
    'interacoes': inter,
}

def dump(d):
    out = ['{']
    keys = list(d)
    for i, k in enumerate(keys):
        v = d[k]
        comma = ',' if i < len(keys) - 1 else ''
        if isinstance(v, list) and v and isinstance(v[0], dict):
            out.append('  %s: [' % json.dumps(k))
            for j, e in enumerate(v):
                out.append('    ' + json.dumps(e, ensure_ascii=False) + (',' if j < len(v) - 1 else ''))
            out.append('  ]' + comma)
        else:
            out.append('  %s: %s%s' % (json.dumps(k), json.dumps(v, ensure_ascii=False), comma))
    out.append('}')
    return '\n'.join(out) + '\n'

open(sys.argv[1] + '/data/mundo/floresta.json', 'w').write(dump(data))
print('objetos', len(objs), 'chao', len(floor), 'interacoes', len(inter))
