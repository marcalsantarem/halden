#!/usr/bin/env python3
"""Gera data/mundo/floresta.json (T-072; peças reais da T-070 na T-076; T-079: casa fechada, interior em
manutencao.json, gerado por scripts/mundo/gerar_interiores.py).

Uso (na raiz do repositório):  python3 scripts/mundo/gerar_floresta.py .
Determinístico: sem aleatoriedade (sorteios por hash da célula); rodar de novo dá o mesmo arquivo.
Só usa peças do kit (assets/tiles/iso/kit_iso.json); peça que falta é erro.
Ids de interações, bloqueios (portao_cerca, portao_captacao) e marcos (som_1..4,
deslizamento, deslizamento_soterra, ...) são contrato com o jogo e os testes: não renomear.
"""
import json, math, sys

ROOT = sys.argv[1] if len(sys.argv) > 1 else '.'
KIT = json.load(open(ROOT + '/assets/tiles/iso/kit_iso.json'))
INFO = {p['nome']: p for p in KIT['pecas']}

# Peças de sorteio (as demais vão pelo nome no código; place() confere todas no kit).
P = {
    'grama': ['chao_mata', 'chao_mata_b', 'chao_mata_c'],
    'trilha': ['chao_trilha', 'chao_trilha_lama', 'chao_trilha_raizes_x'],
    'clareira': ['chao_terra', 'chao_lama', 'chao_terra_b'],
    'cascalho': ['chao_cascalho', 'chao_cascalho_b'],
    'piso_casa': ['chao_madeira', 'chao_madeira_b'],
    'arvores': ['pinheiro_a', 'pinheiro_b', 'pinheiro_c', 'pinheiro_d', 'pinheiro_e', 'pinheiro_d', 'pinheiro_b',
                'pinheiro_seco', 'arvore_a'],
    'sub': ['samambaia_a', 'samambaia_b', 'samambaia_a', 'arbusto_c', 'arbusto_d', 'arbusto_seco', 'tufo_grama_a',
            'arbusto_a'],
    'sub_bosque': ['sub_bosque_a', 'sub_bosque_b', 'sub_bosque_a'],
    'decal_mata': ['decal_agulhas', 'decal_folhas_mata'],
}


def need(name):
    if name not in INFO:
        raise SystemExit('peça fora do kit: ' + name)
    return name


for v in P.values():
    for n in v:
        need(n)

W, H = 110, 96
objs, floor, solids, inter = [], [], [], []
occupied = set()


def h(x, y, s=0):
    v = (x * 73856093) ^ (y * 19349663) ^ (s * 83492791)
    v = (v * 2654435761) % 4294967296
    return v / 4294967296.0


def free(cells):
    return all(c not in occupied and 0 <= c[0] < W and 0 <= c[1] < H for c in cells)


def place(name, x, y, predio='', extra=None, force=False):
    cw, ch = INFO[need(name)]['celulas']
    cells = [(x + i, y + j) for i in range(cw) for j in range(ch)]
    if not force and not free(cells):
        return False
    if INFO[name]['camada'] != 'decoracao':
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
    [0, 2, 46, 8],      # estrada de serviço
]


def in_rect(x, y, r):
    return r[0] <= x < r[0] + r[2] and r[1] <= y < r[1] + r[3]


FENCE_X = 44   # cerca da Halden (eixo y, x = 44), de y = 0 até o fim
FENCE_Y = 14   # cerca da área de captação (eixo x, y = 14), de x = 0 até 44
ROAD = [0, 3, 46, 6]  # estrada de serviço (cascalho), y 3..8
FL = 6.5 / 16  # linha da cerca dentro da célula (caixa do kit: 6.5..9.5 px)
FT = 3.0 / 16

# --- Chão ---
floor.append({'area': [0, 0, W, H], 'pecas': P['grama'], 'pesos': [0.5, 0.3, 0.2], 'semente': 31})
floor.append({'area': [66, 56, 18, 12], 'pecas': P['clareira'], 'pesos': [0.5, 0.3, 0.2], 'semente': 34})
floor.append({'area': [48, 17, 11, 10], 'pecas': ['chao_terra', 'chao_terra_b', 'chao_mata_c'], 'pesos': [0.5, 0.2, 0.3], 'semente': 42})
floor.append({'area': ROAD, 'pecas': P['cascalho'], 'pesos': [0.7, 0.3], 'semente': 32})
floor.append({'area': [ROAD[0], ROAD[1] - 1, ROAD[2], 1], 'peca': 'chao_cascalho_borda_n_x'})
floor.append({'area': [ROAD[0], ROAD[1] + ROAD[3], ROAD[2], 1], 'peca': 'chao_cascalho_borda_s_x'})
for yy in (ROAD[1] + 1, ROAD[1] + 4):
    floor.append({'area': [ROAD[0], yy, ROAD[2], 1], 'peca': 'chao_cascalho_sulco_x'})
trail_cells = [(x, y) for y in range(H) for x in range(W) if path_dist(x, y) <= 1.6 and not in_rect(x, y, ROAD)]
rows = {}
for x, y in trail_cells:
    rows.setdefault(y, []).append(x)
for y in sorted(rows):  # trilha em faixas horizontais contíguas (menos entradas no JSON)
    xs = sorted(rows[y]); s = xs[0]; prev = s
    for x in xs[1:] + [None]:
        if x is None or x != prev + 1:
            floor.append({'area': [s, y, prev - s + 1, 1], 'pecas': P['trilha'], 'pesos': [0.72, 0.2, 0.08], 'semente': 33})
            if x is not None:
                s = x
        if x is not None:
            prev = x
# lama com marcas de pneu (madeireira): duas rodas, 3 células entre elas
floor.append({'area': [68, 62, 12, 1], 'peca': 'chao_lama_pneu_x'})
floor.append({'area': [68, 65, 12, 1], 'peca': 'chao_lama_pneu_x'})
floor.append({'area': [50, 19, 7, 5], 'pecas': P['piso_casa'], 'pesos': [0.7, 0.3], 'semente': 43})

# --- Cerca da Halden (x = 44): arame, placa, portão de tela forçável ---
GATE_Y = 27   # portão: células (44, 27..29)
PLACA_Y = 22  # cerca_placa_y: (44, 22..26)
y = 0
while y < H:
    if y == PLACA_Y:
        place('cerca_placa_y', FENCE_X, y, force=True); y += INFO['cerca_placa_y']['celulas'][1]; continue
    if y == GATE_Y:
        place('portao_tela_y', FENCE_X, y, extra={'bloqueio': 'portao_cerca', 'peca_aberta': 'portao_tela_aberto_y'}, force=True)
        y += 3; continue
    place('cerca_arame_caida_y' if y in (60, 76) else 'cerca_arame_y', FENCE_X, y, force=True); y += 2
solids.append([FENCE_X + FL, 0, FT, GATE_Y])
solids.append([FENCE_X + FL, GATE_Y + 3, FT, H - GATE_Y - 3])

# --- Cerca da área de captação (y = 14): arame, placa, portão de tela forçável ---
GATE_X = 20   # portão: células (20..22, 14)
x = 0
while x < FENCE_X:
    if x == GATE_X:
        place('portao_tela_x', x, FENCE_Y, extra={'bloqueio': 'portao_captacao', 'peca_aberta': 'portao_tela_aberto_x'}, force=True)
        x += 3; continue
    if x == GATE_X + 3:  # T-089: placa logo depois do portão (antes, x == 24 nunca caía no passo)
        place('cerca_placa_x', x, FENCE_Y, force=True); x += INFO['cerca_placa_x']['celulas'][0]; continue
    if x + 1 >= FENCE_X or x + 1 == GATE_X:
        place('cerca_arame_fim', x, FENCE_Y, force=True); x += 1; continue
    place('cerca_arame_x', x, FENCE_Y, force=True); x += 2
solids.append([0, FENCE_Y + FL, GATE_X, FT])
solids.append([GATE_X + 3, FENCE_Y + FL, FENCE_X + FL + FT - GATE_X - 3, FT])
# reserva a faixa das cercas
for yy in range(H):
    for dx in (-1, 0, 1):
        occupied.add((FENCE_X + dx, yy))
for xx in range(FENCE_X + 1):
    for dy in (-1, 0, 1):
        occupied.add((xx, FENCE_Y + dy))

# --- Casa de manutenção [50, 19, 7, 5]: fundo (int) nas linhas x 19 e y 50, frente (ext) em x 24 e y 57 ---
B = 'manutencao'
walls = [
    {'predio': B, 'estilo': 'manutencao_int', 'eixo': 'x', 'linha': 19, 'de': 50, 'ate': 57, 'janelas': [56],
     'especiais': {'54': 'ferramentas', '55': 'ferramentas'}},
    {'predio': B, 'estilo': 'manutencao_int', 'eixo': 'y', 'linha': 50, 'de': 19, 'ate': 24, 'janelas': [21]},
    {'predio': B, 'estilo': 'manutencao_ext', 'eixo': 'x', 'linha': 24, 'de': 50, 'ate': 57, 'janelas': [51, 55],
     'especiais': {'53': 'porta_cadeado'}},
    {'predio': B, 'estilo': 'manutencao_ext', 'eixo': 'y', 'linha': 57, 'de': 19, 'ate': 24, 'portas': [21],
     'janelas': [19], 'especiais': {'23': 'janela_quebrada'}},
]
for yy in range(17, 26):
    for xx in range(49, 59):
        occupied.add((xx, yy))
place('canto_manutencao_ext', 57, 24, B, force=True)
# T-079: prédio fechado; bancada, pé de cabra e anotação estão no interior (manutencao.json).
for yy in range(19, 24):
    for xx in range(50, 57):
        place('telhado_manutencao_b' if h(xx, yy, 44) < 0.2 else 'telhado_manutencao', xx, yy, B, force=True)
place('motosserra_y', 58, 17, force=True)
place('toco_serrado', 48, 17, force=True)

# --- Madeireira (clareira [66, 56, 18, 12]) ---
place('decal_serragem', 67, 60); place('decal_serragem', 73, 56); place('decal_marcas_pneu_x', 74, 63)
place('pilha_toras_x', 67, 57)
place('maquina_florestal_x', 75, 57)
place('lona_x', 68, 60)
place('motosserra_x', 72, 61)
place('galao', 75, 61); place('galao_tombado_x', 76, 61)
place('pneu', 81, 62)
for (xx, yy) in [(66, 63), (82, 66), (72, 66), (83, 56), (66, 56)]:
    place('toco_serrado', xx, yy)

# --- Cervo (clareira [50, 34, 10, 8]) ---
place('decal_terra_revirada', 52, 35, force=True)
place('cervo_morto_x', 53, 36, force=True)

# --- Chegada: placa da trilha ---
place('placa_trilha_ashford_x', 88, 82, force=True)
# --- T-089: placa da madeireira (talhão 7), na borda da clareira junto da trilha ---
place('placa_trilha', 84, 66, force=True)

# --- Estrada de serviço: portão da Halden aberto atravessando a pista, cerca dos dois lados ---
GH = 30
place('portao_halden_aberto_y', GH, ROAD[1], force=True)
place('cerca_arame_y', GH, 0, force=True); place('cerca_arame_fim', GH, 2, force=True)
place('cerca_arame_y', GH, 9, force=True); place('cerca_arame_y', GH, 11, force=True)
place('cerca_arame_fim', GH, 13, force=True)
solids.append([GH + FL, 0, FT, ROAD[1]])
solids.append([GH + FL, ROAD[1] + ROAD[3], FT, FENCE_Y - ROAD[1] - ROAD[3]])
for yy in range(H):
    for xx in range(GH - 1, GH + 3):
        if yy < FENCE_Y:
            occupied.add((xx, yy))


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
        k = int(h(xx, yy, 8) * 1000)
        if r < dens:
            place(P['arvores'][k % len(P['arvores'])], xx, yy)
        elif r < dens + 0.02 and not clear(xx + 1, yy + 1):
            place(P['sub_bosque'][k % 3], xx, yy) or place(P['sub'][k % len(P['sub'])], xx, yy)
        elif r < dens + 0.10:
            place(P['sub'][k % len(P['sub'])], xx, yy)
        elif r < dens + 0.11:
            place('pedra_a', xx, yy)
        elif r < dens + 0.12:
            place(P['decal_mata'][k % 2], xx, yy)
# pinheiros caídos e tocos perto da trilha
for (xx, yy, n) in [(84, 64, 'arvore_caida_x'), (60, 50, 'arvore_caida_y'), (36, 32, 'arvore_caida_x'),
                    (28, 26, 'arvore_caida_y'), (90, 72, 'toco'), (63, 41, 'toco_serrado')]:
    place(n, xx, yy)
# decalques de agulhas, folhas e raízes na trilha
for i, (xx, yy) in enumerate([(88, 76), (80, 66), (70, 55), (60, 44), (55, 30), (40, 27), (28, 21), (21, 11)]):
    objs.append({'peca': ('decal_agulhas', 'decal_folhas_mata', 'decal_galhos')[i % 3], 'celula': [xx, yy]})
for (xx, yy, n) in [(86, 71, 'decal_raizes_x'), (57, 39, 'decal_raizes_y'), (33, 23, 'decal_raizes_x')]:
    objs.append({'peca': need(n), 'celula': [xx, yy]})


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
it('placa_halden', (45, 25), 'fala', fala='placa:floresta.halden+placa_halden')
it('aviso_cerca', (45, 23), 'documento', documento='aviso_cerca')
it('casa_porta', (53, 25), 'fala', fala='placa:floresta.manutencao+casa_manutencao_trancada')
it('casa_fundos', (58, 21), 'fala', fala='casa_manutencao_aberta')
# T-079: porta dos fundos (aberta) leva ao interior; célula do vão, do lado de dentro.
it('porta_manutencao', (56, 21), 'porta', destino='manutencao', entrada='porta')
it('portao_cerca', (45, 28), 'forcar', fala_sem='cadeado_sem_ferramenta', fala='forcar_cadeado', abre='portao_cerca')
it('portao_captacao', (21, 15), 'forcar', fala_sem='cadeado_sem_ferramenta', fala='forcar_cadeado', abre='portao_captacao')
it('portoes_estrada', (29, 6), 'fala', fala='placa:floresta.estrada_servico+estrada_servico')
# T-089: placas de floresta_pt_BR.json ("placas") como fala curta
it('placa_talhao', (83, 67), 'fala', fala='placa:floresta.talhao')
it('placa_captacao', (25, 15), 'fala', fala='placa:floresta.captacao')
it('saida_estrada', (1, 6), 'trilha', fala='fim_trecho', destino='entrada_ashford', entrada='estrada')  # T-086

data = {
    'versao': 1,
    'tarefa': 'T-086',
    'descricao': 'Floresta (roteiro 7.3, decisão 41): trilha sinuosa da placa (SE) até a estrada de serviço (NO); madeireira, cervo morto, cerca da Halden com placa e portão de tela forçável, casa de manutenção (fechada por fora; a porta dos fundos leva ao interior, com o pé de cabra na bancada), cerca da área de captação com portão de tela, estrada de serviço de cascalho com o portão da Halden aberto (a oeste, leva à entrada de Ashford). Peças da T-070. Gerado por scripts/mundo/gerar_floresta.py (T-072/T-076/T-079/T-086).',
    'tamanho': [W, H],
    'fase': 'dia',
    'textos': 'floresta',
    'jogador': [91.5, 79.5],
    'telhado_some': False,
    'entradas': {'trilha': {'celula': [91.5, 79.5], 'fala': 'entrar_trilha'},
                 'manutencao': {'celula': [58.5, 21.5], 'dir': 'e'}},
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

open(ROOT + '/data/mundo/floresta.json', 'w').write(dump(data))
print('objetos', len(objs), 'chao', len(floor), 'interacoes', len(inter))
