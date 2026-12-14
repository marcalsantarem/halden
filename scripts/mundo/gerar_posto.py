#!/usr/bin/env python3
"""Gera o M5 (T-086, decisões 44 e 50, roteiro 7.4): data/mundo/entrada_ashford.json, posto_loja.json
e posto_gerente.json.

Uso (na raiz do repositório):  python3 scripts/mundo/gerar_posto.py .
Determinístico: sem aleatoriedade (sorteios por hash da célula); rodar de novo dá os mesmos arquivos.
Só usa peças do kit (assets/tiles/iso/kit_iso.json; peças do posto da T-084); peça que falta é erro.
Montagens das prévias do AG08 (scripts/art/iso/gerar_cenario_iso.py: scene_entrada, scene_posto,
scene_int_posto), juntadas num mapa de rua (entrada + posto) e dois interiores (loja e gerência).
T-096: a porta dos fundos da loja leva às ruas (data/mundo/ruas.json, entrada "posto").
Contrato (src/match/iso/world_map.gd): portas/entradas (T-077), "comodos"/"so_em"/"fora_de"/"fase"
(T-079) e "inimigos" (T-085, lido pela CAMPANHA do AG01: o homem ferido no fundo da loja).
Ids de interações, entradas, portas e inimigos são contrato com o jogo e os testes: não renomear.
"""
import json, sys

sys.dont_write_bytecode = True

sys.path.insert(0, __file__.rsplit('/', 1)[0] if '/' in __file__ else '.')
from gerar_interiores import Mapa, need, dump, INFO, ROOT  # noqa: E402


def h(x, y, s=0):
    v = (x * 73856093) ^ (y * 19349663) ^ (s * 83492791)
    v = (v * 2654435761) % 4294967296
    return v / 4294967296.0


ASF = ['chao_asfalto_a', 'chao_asfalto_b', 'chao_asfalto_c', 'chao_asfalto_e', 'chao_asfalto_bueiro']
ASF_W = [0.84, 0.06, 0.05, 0.03, 0.02]


# --- Entrada de Ashford: rua (x) com casas cercadas ao norte e ao sul; posto no fim, ao norte ---
def entrada():
    W, H = 104, 58
    m = Mapa('entrada_ashford', W, H, '')
    SW_N, CURB, R0, R1, SW_S = 28, 30, 31, 43, 46  # calçada norte 28..30, meio-fio 30, pista 31..42, calçada sul 43..45
    PX = 56  # posto de x = 56 em diante (prévia scene_posto deslocada +56, -1)
    m.ground(['chao_gramado', 'chao_gramado', 'chao_gramado_b'], 0, 0, W, H, 101)
    m.ground(['chao_grama', 'chao_grama_b', 'chao_grama_c'], PX, 0, W, SW_N, 111, [0.55, 0.3, 0.15])
    m.ground(['chao_gramado_b', 'chao_gramado', 'chao_grama_b'], 0, SW_S, W, H, 102)
    m.ground(['chao_posto', 'chao_posto_b', 'chao_posto_c'], PX + 2, 1, PX + 44, SW_N, 112, [0.8, 0.06, 0.14])
    m.ground(['chao_calcada', 'chao_calcada_b'], 0, SW_N, W, CURB, 103, [0.75, 0.25])
    m.ground('chao_calcada_meiofio_x', 0, CURB, W, R0)
    m.ground(ASF, 0, R0, W, R1, 104, ASF_W)
    m.ground('chao_asfalto_borda_x', 0, R0, W, R0 + 1)
    m.ground('chao_asfalto_borda_x', 0, R1 - 1, W, R1)
    m.ground('chao_asfalto_faixa_x', 0, 37, W, 38)
    m.ground(['chao_calcada', 'chao_calcada_b'], 0, R1, W, SW_S, 105, [0.7, 0.3])
    for i0 in (22, 42):  # entradas de garagem
        m.ground('chao_calcada', i0, 17, i0 + 4, SW_N)
    for i0, i1 in ((14, 18), (76, 80)):  # caminhos das casas do sul
        m.ground('chao_calcada', i0, SW_S, i1, H)
    for i0, i1 in ((60, 70), (86, 94)):  # entradas do posto (asfalto sobre a calçada)
        m.ground(ASF[:4], i0, SW_N, i1, R0, 115, [0.86, 0.06, 0.05, 0.03])
    m.ground('chao_calcada', 84, 9, 89, SW_N)  # caminho da porta da loja

    # --- Casas cercadas (fechadas): madeira (estilo manutenção), telhado, porta com cadeado ---
    walls, predios = [], []
    houses = [('casa_1', 4, 9, 10, 7, 8, [6, 11, 12], [11, 13]),
              ('casa_2', 28, 9, 10, 7, 33, [30, 35, 36], [10, 13]),
              ('casa_3', 47, 9, 8, 7, 49, [51, 53], [12])]
    for b, x0, y0, w, hh, door, wins, side in houses:
        x1, y1 = x0 + w, y0 + hh
        walls += [
            {'predio': b, 'estilo': 'manutencao_int', 'eixo': 'x', 'linha': y0, 'de': x0, 'ate': x1},
            {'predio': b, 'estilo': 'manutencao_int', 'eixo': 'y', 'linha': x0, 'de': y0, 'ate': y1},
            {'predio': b, 'estilo': 'manutencao_ext', 'eixo': 'x', 'linha': y1, 'de': x0, 'ate': x1, 'janelas': wins,
             'especiais': {str(door): 'porta_cadeado', str(wins[-1]): 'janela_quebrada'}},
            {'predio': b, 'estilo': 'manutencao_ext', 'eixo': 'y', 'linha': x1, 'de': y0, 'ate': y1, 'janelas': side},
        ]
        m.put('canto_manutencao_ext', x1, y1, predio=b)
        for yy in range(y0, y1):
            for xx in range(x0, x1):
                m.put('telhado_manutencao_b' if h(xx, yy, 44) < 0.2 else 'telhado_manutencao', xx, yy, predio=b)
        predios.append({'id': b, 'area': [x0, y0, w, hh]})
        m.ground('chao_calcada', door, y1, door + 1, 26)  # caminho da porta até a cerca
    # cercas de estacas das casas do norte (y = 26), portões nas garagens e nos caminhos
    for i in range(10, PX - 1, 2):
        if 22 <= i < 26 or 42 <= i < 46:
            continue
        m.put('cerca_madeira_quebrada_x' if i in (30, 52) else 'cerca_madeira_x', i, 26)
    m.put('cerca_madeira_fim_x', 22, 26)
    m.put('cerca_madeira_fim_x', 42, 26)
    for x in (0, PX):  # laterais (eixo y) dos quintais do norte
        for j in range(0, 26, 2):
            m.put('cerca_madeira_y', x, j)
    # casas do sul: só a cerca e o quintal (as casas ficam fora do mapa, ao sul)
    for i in range(0, W - 1, 2):
        if 14 <= i < 18 or 76 <= i < 80:
            continue
        m.put('cerca_madeira_quebrada_x' if i in (8, 36, 64, 92) else 'cerca_madeira_x', i, 47)
    m.put('caixa_correio_x', 21, 27)
    m.put('caixa_correio_aberta_x', 40, 27)
    m.put('caixa_correio_x', 13, 46)
    m.put('caixa_correio_x', 75, 46)
    for i in (10, 24, 38, 52):
        m.put('poste_rua_x', i, SW_N)
    m.put('hidrante', 31, 29)
    m.put('placa_bem_vindo_x', 1, 24)
    # carros abandonados, portas abertas, malas
    m.put('carro_h_x', 4, 32)
    m.put('carro_g_x', 22, 38)
    m.put('carro_i_y', 44, 31)
    m.put('carro_d_x', 51, 38)
    m.put('carro_g_y', 80, 31)
    # barreiras e cavaletes tombados (bloqueio rompido)
    m.put('barreira_concreto_tombada_x', 31, 32)
    m.put('barreira_concreto_x', 34, 39)
    m.put('barreira_plastico_x', 17, 32)
    m.put('barreira_plastico_tombada_x', 15, 39)
    m.put('cavalete_policia_x', 37, 35)
    m.put('cavalete_policia_tombado_y', 58, 32)
    m.put('cone', 40, 38)
    m.put('cone', 13, 36)
    # fim da rua a leste: bloqueio de concreto (fecha o mapa)
    for j in (31, 35, 39):
        m.put('barreira_concreto_y', W - 2, j)
    m.put('cone', W - 4, 34)
    m.put('cone', W - 4, 40)
    for nome, i, j in (('decal_roupas', 12, 37), ('decal_roupas', 29, 40), ('decal_papeis', 39, 35),
                       ('decal_lixo_a', 46, 43), ('decal_rachadura_a', 8, 39), ('decal_poca_b', 26, 34),
                       ('decal_folhas', 4, 44), ('decal_lixo_b', 55, 29), ('decal_roupas', 74, 39),
                       ('decal_rachadura_b', 90, 35), ('decal_poca_b', 66, 40)):
        m.put(nome, i, j)
    m.put('mala_tombada', 14, 37)
    m.put('mala_tombada_b', 13, 41)
    m.put('bolsa_viagem', 28, 36)
    m.put('mala_aberta_x', 31, 42)
    m.put('mala', 19, 43)
    m.put('mala_tombada', 47, 40)
    m.put('mala_tombada_b', 76, 40)
    # árvores e arbustos dos quintais
    trees = [(16, 20), (30, 19), (36, 21), (50, 19), (5, 53), (24, 52), (44, 55), (54, 51), (66, 53),
             (86, 52), (98, 55), (2, 2), (8, 1), (20, 3), (25, 6), (40, 2), (45, 5), (56 - 3, 1), (16, 6)]
    for k, (i, j) in enumerate(trees):
        m.put(('arvore_a', 'arvore_b', 'pinheiro_b')[k % 3], i, j)
    for k, (i, j) in enumerate(((12, 24), (19, 23), (28, 24), (34, 19), (48, 24), (2, 50), (20, 49), (32, 50),
                                (48, 49), (70, 50), (90, 49), (101, 51))):
        m.put(('arbusto_a', 'arbusto_b', 'tufo_grama_b')[k % 3], i, j)

    # --- Posto (prévia scene_posto: x + 56, y - 1) ---
    def P(i, j):
        return i + PX, j - 1
    (LX0, LY0), (LX1, LY1) = P(26, 2), P(40, 10)  # loja: x 82..96, y 1..9
    walls += [
        {'predio': 'loja', 'estilo': 'loja_int', 'eixo': 'x', 'linha': LY0, 'de': LX0, 'ate': LX1},
        {'predio': 'loja', 'estilo': 'loja_int', 'eixo': 'y', 'linha': LX0, 'de': LY0, 'ate': LY1},
    ]
    door_x = P(30, 0)[0]
    front = {str(x): t for x, t in ((door_x, 'porta'), (P(33, 0)[0], 'vitrine_quebrada'),
                                     (P(28, 0)[0], 'vitrine_cartaz'), (P(35, 0)[0], 'vitrine_cartaz'))}
    for x in range(LX0, P(36, 0)[0]):
        front.setdefault(str(x), 'vitrine')
    walls.append({'predio': 'loja', 'estilo': 'loja_ext', 'eixo': 'x', 'linha': LY1, 'de': LX0, 'ate': LX1,
                  'especiais': front})
    back_y = P(0, 4)[1]
    walls.append({'predio': 'loja', 'estilo': 'loja_ext', 'eixo': 'y', 'linha': LX1, 'de': LY0, 'ate': LY1,
                  'especiais': {str(back_y): 'porta_fundos'}})
    m.solids.append([LX1, back_y, 0.25, 1])  # porta dos fundos fechada por fora
    m.put('canto_loja_ext', LX1, LY1, predio='loja')
    for yy in range(LY0, LY1):
        for xx in range(LX0, LX1):
            m.put('telhado_loja_b' if h(xx, yy, 117) < 0.15 else 'telhado_loja', xx, yy, predio='loja')
    predios.append({'id': 'loja', 'area': [LX0, LY0, LX1 - LX0, LY1 - LY0]})
    m.put('letreiro_loja_x', *P(28, 10))
    m.put('bau_gelo_x', *P(37, 10))
    m.put('lixeira_posto', *P(26, 11))
    m.put('compressor_ar', *P(41, 12))
    m.put('decal_lixo_a', *P(34, 12))
    for c in ((6, 13), (15, 13), (6, 21), (15, 21)):
        m.put('pilar_cobertura', *P(*c))
    m.put('ilha_bombas_x', *P(8, 13))
    m.put('ilha_bombas_x', *P(8, 19))
    m.put('bomba_x', *P(9, 13))
    m.put('bomba_x', *P(11, 13))
    m.put('bomba_x', *P(9, 19))
    m.put('bomba_mangueira_x', *P(11, 19))
    m.put('lixeira_posto', *P(13, 14))
    m.put('balde_rodo', *P(13, 20))
    m.put('mangueira_chao_x', *P(11, 21))
    m.put('decal_combustivel', *P(12, 21))
    m.put('carro_posto_x', *P(4, 23))
    m.put('carro_a_y', *P(17, 13))
    for i in range(4, 18):
        for j in range(11, 25):
            if j == 24:
                nome = 'cobertura_posto_luz_x'
            elif i == 17:
                nome = 'cobertura_posto_luz_y'
            else:
                nome = 'cobertura_posto_b' if h(i, j, 118) < 0.06 else 'cobertura_posto'
            m.put(nome, *P(i, j))
    m.put('placa_precos_x', PX + 1, 26)
    for i in (22, 42):
        m.put('poste_rua_x', P(i, 0)[0], SW_N)
    for nome, i, j in (('decal_oleo', 20, 20), ('decal_rachadura_b', 24, 26), ('decal_lixo_b', 2, 24),
                       ('decal_poca_b', 28, 22), ('decal_folhas', 42, 3)):
        m.put(nome, *P(i, j))
    m.put('cone', *P(22, 24))
    for k, (i, j) in enumerate(((1, 1), (20, 1), (44, 1), (46, 8), (45, 22), (1, 12))):
        m.put(('pinheiro_a', 'arvore_a', 'pinheiro_b')[k % 3], *P(i, j))
    for k, (i, j) in enumerate(((3, 8), (23, 4), (42, 18), (46, 27))):
        m.put(('arbusto_a', 'tufo_grama_b', 'arbusto_b')[k % 3], *P(i, j))

    # --- Interações (falas e documento de posto_pt_BR.json) ---
    m.it('carros_abandonados', (7, 37), 'fala', fala='carros_abandonados')
    m.it('malas', (14, 37), 'fala', fala='malas')
    m.it('barreira_tombada', (33, 34), 'fala', fala='barreira_tombada')
    m.it('aviso_evacuacao', (38, 35), 'documento', documento='aviso_evacuacao')
    m.it('cidade_vazia', (40, 28), 'fala', fala='cidade_vazia')
    # T-089: placas de posto_pt_BR.json ("placas") lidas como fala curta (chave "placa:posto.<placa>")
    m.it('placa_posto', (PX + 2, 27), 'fala', fala='placa:posto.posto+posto_avistar')
    m.it('placa_entrada', (3, 25), 'fala', fala='placa:posto.entrada')  # placa BEM-VINDO
    m.it('placa_barreira', (57, 33), 'fala', fala='placa:posto.barreira')  # cavalete da polícia tombado
    m.it('placa_loja', (90, LY1 + 1), 'fala', fala='placa:posto.loja')  # faixa CONVENIÊNCIA
    # porta da loja: célula do vão, do lado de dentro
    m.it('porta_loja', (door_x, LY1 - 1), 'porta', destino='posto_loja', entrada='porta')
    data = {
        'versao': 1,
        'tarefa': 'T-086',
        'descricao': 'Entrada de Ashford (roteiro 7.4, decisão 50), 15h, dia nublado com neblina leve: rua de '
                     'duas faixas com carros abandonados de portas abertas, malas, barreiras e cavaletes tombados, '
                     'placa BEM-VINDO, casas cercadas (fechadas) e, no fim da rua, o Posto Serra Norte (cobertura, '
                     'bombas, carro na bomba, placa de preços e loja de conveniência; a porta leva a posto_loja). '
                     'Peças da T-084. Gerado por scripts/mundo/gerar_posto.py (T-086).',
        'tamanho': [W, H],
        'fase': 'dia',
        'textos': 'posto',
        'jogador': [2.5, 39.5],
        'telhado_some': False,
        'entradas': [
            {'id': 'estrada', 'celula': [2.5, 39.5], 'dir': 'e', 'fala': 'entrada_ashford'},
            {'id': 'posto_loja', 'celula': [door_x + 0.5, LY1 + 1.5], 'dir': 's'},
        ],
        'chao': m.floor,
        'paredes': walls,
        'objetos': m.objs,
        'solidos': m.solids,
        'luzes': [],
        'predios': predios,
        'marcos': {'entrada': [2, 39], 'barreira': [33, 34], 'posto': list(P(12, 18)), 'loja': [door_x, LY1 + 1]},
        'interacoes': m.inter,
    }
    return data


# --- Loja do posto por dentro: salão, banheiro e estoque (fundos); a gerência é outro mapa ---
def loja():
    W, H, J = 22, 16, 6  # divisória salão | fundos em y = 6; gerência (x 13..22) fica fora deste mapa
    GX = 13
    m = Mapa('posto_loja', W, H, 'loja')
    m.ground(['chao_loja', 'chao_loja_b'], 0, J, W, H, 121, [0.7, 0.3])
    m.ground('chao_banheiro', 0, 0, 5, J)
    m.ground(['chao_concreto', 'chao_concreto_b'], 5, 0, GX, J, 122, [0.7, 0.3])
    m.ground('chao_escritorio', GX, 0, W, J)
    back = ['banheiro', 'estoque']
    m.room('salao', 0, J, W, H - J)
    m.room('banheiro', 0, 0, 5, J)
    m.room('estoque', 5, 0, GX - 5, J)
    # paredes do fundo (cheias); à esquerda a vitrine (dia/noite) e a porta de vidro da rua
    m.wall('x', 0, 0, 5, {i: 'azulejo' for i in range(5)})
    m.wall('x', 0, 5, GX, {9: 'porta_fundos', 6: 'cartazes'})
    m.wall('x', 0, GX, W, {18: 'janela'})
    m.wall('y', 0, 0, J, {j: 'azulejo' for j in range(J)})
    m.wall('y', 0, J, H, {j: ('porta_vidro' if j == 12 else 'vitrine') for j in range(J, H)})
    # divisória: banheiro e estoque (cheia do salão, meia de dentro); gerência sempre cheia
    m.divider('x', J, 0, GX, back, {2: 'porta_banheiro', 7: 'porta_aberta'}, (2, 7))
    m.wall('x', J, GX, W, {15: 'cartazes', 17: 'janela_interna', 18: 'janela_interna', 20: 'porta'})
    m.cut('y', 5, 0, J, 'meia')
    m.cut('y', GX, 0, J, 'meia')
    m.solids += [[GX, 0, W - GX, J - 1], [GX, J - 1, 20 - GX, 1], [21, J - 1, W - 21, 1]]  # gerência: só a porta
    m.cut('x', H, 0, W, 'rodape')
    m.cut('y', W, 0, H, 'rodape')
    m.corner(W, H)
    # banheiro
    m.put('vaso_x', 1, 0)
    m.put('pia_banheiro_x', 3, 0)
    m.put('espelho_quebrado_x', 3, 0)
    m.put('decal_cacos', 2, 2)
    # estoque (porta dos fundos em x = 9)
    m.put('prateleira_cozinha_x', 5, 0)
    m.put('caixas_pilha', 7, 0)
    m.put('caixas_pilha', 8, 0)
    m.put('caixas_pilha', 7, 1)
    m.put('fardos_agua', 11, 0)
    m.put('fardos_agua', 12, 0)
    m.put('fardos_agua', 11, 1)
    m.put('caixa_papelao', 10, 3)
    m.put('decal_papeis', 6, 3)
    # gerência vista da porta (mesa ao fundo, atrás da janela interna)
    m.put('quadro_avisos_x', 14, 0)
    m.put('arquivo_x', 20, 0)
    m.put('mesa_escritorio_x', 15, 2)
    # salão: geladeiras, cigarros e balcão no fundo; café e revistas na vitrine; gôndolas saqueadas
    m.put('geladeira_bebidas_x', 9, J)
    m.put('geladeira_bebidas_aberta_x', 11, J)
    m.put('prateleira_cigarros_x', 13, J)
    for i in range(13, 17):
        m.put('balcao_loja_x', i, 9)
    m.put('balcao_loja_ponta_x', 17, 9)
    m.put('caixa_loja', 14, 9)
    m.put('expositor_balas', 16, 9)
    m.put('bilhete_balcao', 13, 9)
    m.put('estacao_cafe_y', 0, 7)
    m.put('revisteiro_y', 0, 14)
    m.put('gondola_x', 3, 11)
    m.put('gondola_saqueada_x', 3, 14)
    m.put('gondola_saqueada_x', 9, 11)
    m.put('gondola_tombada_x', 13, 12)
    m.put('gondola_y', 19, 11)
    m.put('cesta_compras', 7, 9)
    # saque e o rastro de sangue da porta da rua até o fundo (homem ferido diante das geladeiras)
    for nome, i, j in (('decal_mercadoria', 7, 12), ('decal_mercadoria_b', 16, 14), ('decal_mercadoria_b', 2, 9),
                       ('decal_sangue', 1, 11), ('decal_sangue', 5, 8), ('decal_sangue', 8, 7),
                       ('decal_sujeira', 4, 12), ('decal_cacos', 1, 8), ('decal_papeis', 18, 10)):
        m.put(nome, i, j)
    m.lights.append({'tipo': 'lampada', 'celula': [9, 10]})
    # interações
    m.it('sinais_recentes', (0, 8), 'fala', fala='sinais_recentes')
    m.it('bilhete_funcionario', (13, 9), 'documento', documento='bilhete_funcionario')
    m.it('gaveta_caixa', (14, 9), 'item', item='curativo', fala='gaveta_caixa', fala_depois='gaveta_vazia')
    m.it('porta_fundos', (9, 0), 'trilha', fala='placa:posto.fundos+fim_trecho', destino='ruas', entrada='posto')  # T-096
    m.it('placa_gerente', (19, J), 'fala', fala='placa:posto.gerente')  # T-089: porta da gerência
    m.entries.append({'id': 'porta', 'celula': [2.5, 12.5], 'dir': 'e', 'fala': 'loja_aberta'})
    m.entries.append({'id': 'gerente', 'celula': [20.5, J + 1.5], 'dir': 's'})
    m.door_out('saida', (0, 12), 'entrada_ashford', 'posto_loja')
    m.door_out('porta_gerente', (20, J - 1), 'posto_gerente', 'porta')
    d = m.data('Loja do Posto Serra Norte por dentro (roteiro 7.4, decisões 44 e 50): salão saqueado (gôndolas, '
               'geladeiras, cigarros), balcão com o caixa aberto (só um curativo na gaveta) e o bilhete do '
               'funcionário, rastro de sangue da porta até o fundo, onde o homem ferido está sentado ("inimigos"), '
               'banheiro, estoque com a porta dos fundos (para as ruas, T-096) e a porta da gerência (posto_gerente). '
               'Gerado por scripts/mundo/gerar_posto.py (T-086).',
               {'tarefa': 'T-086', 'fase': 'dia', 'textos': 'posto'})
    d['inimigos'] = [{'id': 'ferido', 'tipo': 'ferido', 'celula': [10, J + 1], 'dir': 's'}]
    return d


# --- Sala do gerente: mesa com o rádio oficial, arquivos, cofre, quadro de avisos ---
def gerente():
    W, H = 9, 7
    m = Mapa('posto_gerente', W, H, 'loja')
    m.ground('chao_escritorio', 0, 0, W, H)
    m.room('sala', 0, 0, W, H)
    m.wall('x', 0, 0, W, {5: 'janela'})
    m.wall('y', 0, 0, H, {3: 'cartazes'})
    m.cut('x', H, 0, W, 'rodape', (7,))
    m.cut('y', W, 0, H, 'rodape')
    m.corner(W, H)
    m.put('quadro_avisos_x', 1, 0)
    m.put('arquivo_aberto_x', 6, 0)
    m.put('arquivo_x', 7, 0)
    m.put('cofre_x', 8, 0)
    m.put('cadeira_escritorio_x', 2, 1)
    m.put('mesa_escritorio_x', 2, 2)
    m.put('radio_comunicacao_x', 3, 2)
    m.put('fardos_agua', 0, 5)  # galões da Halden (registro de entregas)
    m.put('fardos_agua', 1, 5)
    m.put('fardos_agua', 0, 4)
    m.put('caixa_papelao', 8, 3)
    m.put('decal_papeis', 5, 3)
    m.put('decal_papeis', 3, 4)
    m.lights.append({'tipo': 'lampada', 'celula': [4, 3]})
    m.it('radio_oficial', (3, 2), 'fala', fala='radio_oficial', fala_depois='radio_depois')
    m.it('registro_entregas', (6, 0), 'documento', documento='registro_entregas')
    m.entries.append({'id': 'porta', 'celula': [7.5, H - 2.5], 'dir': 'n', 'fala': 'sala_gerente'})
    m.door_out('saida', (7, H - 1), 'posto_loja', 'gerente')
    return m.data('Sala do gerente do posto (roteiro 7.4, decisão 50): mesa com o rádio de comunicação (mensagem '
                  'oficial interrompida), registro de entregas da Halden no arquivo, cofre, quadro de avisos e '
                  'galões de água. Gerado por scripts/mundo/gerar_posto.py (T-086).',
                  {'tarefa': 'T-086', 'fase': 'dia', 'textos': 'posto'})


if __name__ == '__main__':
    for name, fn in (('entrada_ashford', entrada), ('posto_loja', loja), ('posto_gerente', gerente)):
        d = fn()
        open('%s/data/mundo/%s.json' % (ROOT, name), 'w').write(dump(d))
        print(name, 'objetos', len(d['objetos']), 'interacoes', len(d['interacoes']))
