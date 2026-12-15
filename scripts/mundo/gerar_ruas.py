#!/usr/bin/env python3
"""Gera o mapa das primeiras ruas do M6 (T-096; decisões 52, 56, 57, 58; roteiro 7.5):
data/mundo/ruas.json — Bairro Vale Norte, 17h–19h (fase "dia" com a luz "fim_tarde").

Uso (na raiz do repositório):  python3 scripts/mundo/gerar_ruas.py .
Determinístico: sem aleatoriedade (sorteios por hash da célula); rodar de novo dá o mesmo arquivo.
Só usa peças do kit (assets/tiles/iso/kit_iso.json; peças do bairro e da igreja da T-094); peça que
falta é erro. Montagens das prévias do AG08 (scripts/art/iso/gerar_cenario_iso.py: scene_bairro,
scene_quintais, scene_igreja), juntadas num mapa de 5 quadras.

Traçado (células; x para leste, y para o sul; todas as casas com a frente para o sul, para a câmera):
- Rua das Tílias (ao longo de x, y 30..42): chegada dos fundos do posto no oeste; viatura da Unidade 4
  com a pistola (antes do 1º grupo de infectados, no cruzamento com a Rua da Igreja).
- Rua do Moinho (ao longo de x, y 69..81); Rua da Igreja (ao longo de y, x 56..68, sobe para o norte);
  Travessa da Fonte (estreita, x 98..105, entre Tílias e Moinho); Rua Alta (ao longo de y, x 122..134).
- Quadras: A (norte da Tílias, oeste): Aldin e Holm; B (norte da Tílias, leste): Igreja da Colina;
  C (entre as ruas, oeste): Varga e Strand; D (entre Igreja e Travessa): Fenwick e Quill;
  E (entre Travessa e Alta): Dunn.

Portas das casas e da igreja (interiores da T-097/T-098). Enquanto o mapa do interior
(data/mundo/<destino>.json, INTERIORES) não existir, a porta é uma fala de porta trancada com
"interior": "<destino>"; quando existir, rodar o gerador de novo liga a porta ("tipo": "porta",
"entrada": "porta") e a volta cai na entrada "<destino>" do mapa das ruas (já criada).
T-134 (M9): trilha "saida_centro" no fim sul da Rua Alta leva ao centro (data/mundo/centro.json, entrada
"ruas"); a volta chega na entrada "centro".
Ids de interações, entradas, marcos e inimigos são contrato com o jogo e os testes: não renomear.
"""
import os, sys

sys.dont_write_bytecode = True

sys.path.insert(0, __file__.rsplit('/', 1)[0] if '/' in __file__ else '.')
from gerar_interiores import Mapa, need, dump, INFO, ROOT  # noqa: E402

W, H = 136, 88
TIL, MOI = 30, 69  # j0 das ruas ao longo de x (calçada j0..j0+1, meio-fio j0+2, pista j0+3..j0+10, calçada j0+11..j0+12)
IGR, ALT = 56, 122  # i0 das ruas ao longo de y (mesma divisão)
TRV = 98  # Travessa da Fonte: calçada 98..99, pista 100..103, calçada 104..105
X_END = ALT + 3  # as ruas ao longo de x terminam na pista da Rua Alta

ASF = ['chao_asfalto_a', 'chao_asfalto_b', 'chao_asfalto_c', 'chao_asfalto_e', 'chao_asfalto_bueiro']
ASF_W = [0.84, 0.06, 0.05, 0.03, 0.02]
CALC = ['chao_calcada', 'chao_calcada_b']
GRAMA = ['chao_gramado', 'chao_gramado', 'chao_gramado_b']

# Interiores futuros (T-097 casas, T-098 igreja): família -> mapa.
INTERIORES = {'aldin': 'casa_aldin', 'holm': 'casa_holm', 'varga': 'casa_varga', 'fenwick': 'casa_fenwick',
              'quill': 'casa_quill', 'dunn': 'casa_dunn', 'strand': 'casa_strand', 'igreja': 'igreja'}
# Fundo (células) do módulo de telhado de cada estilo (kit T-094); laje: por célula.
FUNDO = {'casa_azul': 8, 'casa_tijolo': 8, 'casa_branca': 9, 'casa_chale': 8, 'casa_reboco': 0, 'casa_verde': 7,
         'casa_velha': 8}
CHAMINE = ('casa_tijolo', 'casa_chale')
IGREJA_FUNDO = 10


def h(x, y, s=0):
    v = (x * 73856093) ^ (y * 19349663) ^ (s * 83492791)
    v = (v * 2654435761) % 4294967296
    return v / 4294967296.0


def interior_exists(dest):
    return os.path.exists('%s/data/mundo/%s.json' % (ROOT, dest))


class Bairro:
    def __init__(self):
        self.m = Mapa('ruas', W, H, '')
        self.walls, self.predios, self.entries, self.marks = [], [], [], {}

    # --- ruas ---
    def rua_x(self, j0, x0, x1, seed):
        m = self.m
        m.ground(CALC, x0, j0, x1, j0 + 2, seed, [0.75, 0.25])
        m.ground('chao_calcada_meiofio_x', x0, j0 + 2, x1, j0 + 3)
        m.ground(ASF, x0, j0 + 3, x1, j0 + 11, seed + 1, ASF_W)
        m.ground('chao_asfalto_faixa_trac_x', x0, j0 + 7, x1, j0 + 8)
        m.ground(CALC, x0, j0 + 11, x1, j0 + 13, seed + 2, [0.75, 0.25])

    def rua_y(self, i0, y0, y1, seed, cross, aw=8, west=True, east=True, line=True):
        """Rua ao longo de y: calçadas e meio-fio só fora das pistas das ruas de x (cross: [(a, b)]),
        pista na extensão toda (cruza as calçadas delas)."""
        m = self.m
        a0, a1 = i0 + 3, i0 + 3 + aw
        segs, y = [], y0
        for a, b in sorted(cross):
            if a > y:
                segs.append((y, min(a, y1)))
            y = max(y, b)
        if y < y1:
            segs.append((y, y1))
        for s0, s1 in segs:
            if west:
                m.ground(CALC, i0, s0, i0 + 2, s1, seed, [0.75, 0.25])
                m.ground('chao_calcada_meiofio_y', i0 + 2, s0, i0 + 3, s1)
            if east:
                m.ground(CALC, a1, s0, a1 + 2, s1, seed + 2, [0.75, 0.25])
        m.ground(ASF, a0, y0, a1, y1, seed + 1, ASF_W)
        if line:
            for s0, s1 in segs:
                m.ground('chao_asfalto_faixa_trac_y', a0 + aw // 2, s0, a0 + aw // 2 + 1, s1)

    # --- casas (convenção do kit: fachada na linha j0 + d, lateral na coluna i0 + w) ---
    def casa(self, fam, estilo, i0, j0, w, d, frente, lado=None, fundos=None, oitao=False, porta=None, fala='casa_silencio',
             entra_fundos=None):
        m, b = self.m, 'casa_' + fam
        lado, fundos = lado or {}, fundos or {}
        m.ground('chao_entrada', i0, j0, i0 + w, j0 + d)
        segs = (('x', j0, i0, i0 + w, fundos, '_x'), ('x', j0 + d, i0, i0 + w, frente, '_x'),
                ('y', i0, j0, j0 + d, {}, '_y'), ('y', i0 + w, j0, j0 + d, lado, '_y'))
        for eixo, linha, a, z, tipos, suf in segs:
            for k in range(a, z):
                t = tipos.get(k, 'lisa')
                c = (k, linha) if eixo == 'x' else (linha, k)
                m.put('parede_%s_ext_%s%s' % (estilo, t, suf), c[0], c[1], predio=b)
        m.put('canto_%s_ext' % estilo, i0 + w, j0 + d, predio=b)
        if FUNDO[estilo] == 0:  # laje
            for i in range(i0, i0 + w):
                for j in range(j0, j0 + d):
                    m.put('telhado_%s%s' % (estilo, '_b' if h(i, j, 1200) < 0.12 else ''), i, j, predio=b)
        elif oitao:
            assert w == FUNDO[estilo], (estilo, w)
            for j in range(j0, j0 + d):
                m.put('telhado_%s%s_y' % (estilo, '_b' if h(i0, j, 1201) < 0.4 else ''), i0, j, predio=b)
        else:
            assert d == FUNDO[estilo], (estilo, d)
            for i in range(i0, i0 + w):
                m.put('telhado_%s%s_x' % (estilo, '_b' if h(i, j0, 1201) < 0.4 else ''), i, j0, predio=b)
            if estilo in CHAMINE:
                m.put('chamine_%s' % estilo, i0 + w, j0 + d // 2, predio=b)
        m.solids.append([i0, j0, w, d])  # casa fechada por fora (portas não são sólidas)
        self.predios.append({'id': b, 'area': [i0, j0, w, d]})
        px = porta if porta is not None else [k for k, t in frente.items() if t.startswith('porta')][0]
        if entra_fundos is None:
            self.door(fam, (px, j0 + d), fala)
        else:  # T-097: frente pregada (fala para sempre); entra-se pela porta dos fundos (x = entra_fundos)
            m.it('porta_' + fam, (px, j0 + d), 'fala', fala=fala)
            self.door(fam, (entra_fundos, j0 - 1), fala, fundos=True)
        self.marks[b] = [px, j0 + d]
        return px

    def door(self, fam, cell, fala, fundos=False):
        """Porta de casa/igreja: trancada (fala) até o interior existir; depois, porta de verdade.
        fundos (T-097): porta na parede de trás (célula ao norte da casa), id porta_<fam>_fundos, volta ao norte."""
        dest = INTERIORES[fam]
        ident = 'porta_' + fam + ('_fundos' if fundos else '')
        if interior_exists(dest):
            self.m.it(ident, cell, 'porta', destino=dest, entrada='porta')
        else:
            self.m.it(ident, cell, 'fala', fala=fala, interior=dest)
        if fundos:
            self.entries.append({'id': dest, 'celula': [cell[0] + 0.5, cell[1] - 0.5], 'dir': 'n'})
        else:
            self.entries.append({'id': dest, 'celula': [cell[0] + 0.5, cell[1] + 1.5], 'dir': 's'})

    def varanda(self, i0, i1, j, colunas=(), guarda=(), madeira=False, metal=False):
        m = self.m
        m.ground('chao_deck_x', i0, j, i1, j + 3)
        for i in range(i0, i1):
            m.put('varanda_cobertura_metal_x' if metal else 'varanda_cobertura_x', i, j)
        for i in colunas:
            m.put('varanda_coluna_madeira' if madeira else 'varanda_coluna', i, j + 2)
        for i in guarda:
            m.put('varanda_guarda_corpo_madeira_x' if madeira else 'varanda_guarda_corpo_x', i, j + 2)

    def cerca_x(self, peca, j, i0, i1, especiais=None, fim=None):
        """Cerca de módulos de 2 células ao longo de x (i0..i1); especiais {i: peça} ou None (vão)."""
        especiais = especiais or {}
        i = i0
        while i < i1:
            p = especiais.get(i, peca)
            if p:
                self.m.put(p, i, j)
            i += 2
        if fim:
            self.m.put(fim, i1, j)

    def cerca_y(self, peca, i, j0, j1, especiais=None):
        especiais = especiais or {}
        for j in range(j0, j1, 2):
            p = especiais.get(j, peca)
            if p:
                self.m.put(p, i, j)


def ruas():
    B = Bairro()
    m = B.m
    it = m.it
    # --- chão: gramados, ruas, cruzamentos ---
    m.ground(GRAMA, 0, 0, W, H, 201)
    m.ground(['chao_gramado_b', 'chao_grama_b', 'chao_grama'], 0, MOI + 13, W, H, 202, [0.5, 0.3, 0.2])
    m.ground(['chao_grama', 'chao_grama_b', 'chao_grama_c'], IGR + 13, 0, ALT, TIL, 203, [0.55, 0.3, 0.15])  # colina da igreja
    B.rua_x(TIL, 0, X_END, 210)
    B.rua_x(MOI, 0, X_END, 220)
    B.rua_y(IGR, 0, MOI + 11, 230, [(TIL, TIL + 13), (MOI, MOI + 13)])
    B.rua_y(TRV - 1, TIL + 11, MOI + 3, 240, [(TIL, TIL + 13), (MOI, MOI + 13)], aw=4, line=False)
    B.rua_y(ALT, 0, H, 250, [(TIL, TIL + 13), (MOI, MOI + 13)], east=False)
    m.ground(CALC, ALT + 11, 0, ALT + 13, H, 252, [0.75, 0.25])  # calçada leste da Rua Alta (contínua)
    # faixas de pedestre nos cruzamentos da Rua da Igreja
    m.ground('chao_faixa_pedestre_x', IGR - 4, TIL + 3, IGR, TIL + 11)
    m.ground('chao_faixa_pedestre_y', IGR + 3, TIL + 13, IGR + 11, TIL + 16)
    m.ground('chao_faixa_pedestre_x', IGR - 4, MOI + 3, IGR, MOI + 11)
    m.ground('chao_faixa_pedestre_y', ALT + 3, TIL - 3, ALT + 11, TIL)

    # ================= Quadra A (norte da Tílias, oeste): Aldin e Holm =================
    # Aldin: casa azul (térrea, varanda); pátio de criança: balanço, escorregador, bicicletas
    m.ground('chao_caminho', 10, 23, 11, TIL)
    B.casa('aldin', 'casa_azul', 4, 12, 10, 8, {6: 'janela', 8: 'janela', 10: 'porta', 12: 'janela'},
           lado={14: 'janela', 17: 'janela'})
    B.varanda(5, 13, 20, colunas=(5, 9, 12), guarda=(5, 6, 7, 12))
    B.cerca_x('cerca_madeira_x', 27, 0, 22, {10: 'cerca_madeira_portao_aberto_x'}, fim='cerca_madeira_fim_x')
    B.cerca_y('cerca_madeira_y', 0, 2, 27)
    B.cerca_y('cerca_madeira_y', 22, 2, 27)
    m.put('balanco_x', 15, 13)
    m.put('escorregador_x', 16, 18)
    m.put('caixa_areia', 18, 23)
    m.put('decal_bicicleta_infantil', 2, 23)
    m.put('decal_bicicleta', 14, 24)
    m.put('decal_brinquedos', 6, 24)
    m.put('caixa_correio_x', 12, 29)
    m.put('lixeira_rodas_azul', 20, 28)
    it('correio_aldin', (12, 29), 'fala', fala='placa:ruas.casa_aldin')
    # Holm: sobrado branco (oitão na frente), varanda com a cadeira de balanço e galões de água fervida
    m.ground('chao_caminho', 38, 23, 39, TIL)
    B.casa('holm', 'casa_branca', 34, 11, 9, 9, {35: 'janela', 38: 'porta', 40: 'janela', 41: 'janela'},
           lado={13: 'janela', 16: 'janela', 18: 'porta_fundos'}, oitao=True)
    B.varanda(35, 42, 20, colunas=(35, 37, 41), guarda=(35, 36, 41))
    m.put('cadeira_balanco_x', 36, 20)
    m.put('galoes_agua_x', 39, 20)
    m.put('galoes_agua_x', 39, 21)
    it('galoes_holm', (40, 22), 'fala', fala='agua_galoes')
    B.cerca_x('cerca_viva_x', 27, 26, 54, {38: None, 48: 'cerca_viva_falha_x'})
    m.put('caixa_correio_casinha_x', 40, 29)
    it('correio_holm', (40, 29), 'fala', fala='placa:ruas.casa_holm')
    m.put('vasos_flores_x', 44, 21)
    m.put('arbusto_jardim', 46, 18)
    m.put('cortador_grama_x', 48, 23)
    it('cortador_holm', (48, 23), 'item', item='balas', balas=3, fala='carro_policia_balas')  # T-104
    for k, (i, j) in enumerate(((2, 3), (8, 2), (18, 4), (26, 3), (30, 8), (44, 4), (50, 2), (52, 10), (28, 18), (52, 20))):
        m.put(('arvore_c', 'arvore_a', 'pinheiro_b', 'arvore_d')[k % 4], i, j)
    for k, (i, j) in enumerate(((24, 22), (30, 24), (46, 25), (1, 18))):
        m.put(('arbusto_jardim', 'arbusto_a', 'arbusto_b')[k % 3], i, j)

    # ================= Quadra B (norte da Tílias, leste): Igreja da Colina =================
    gi0, gj0, gd = 84, 5, 16  # nave: x 84..93, y 5..20; fachada (oitão) na linha 21
    gf = gj0 + gd
    m.ground(['chao_adro', 'chao_adro_b'], 76, gf, 102, gf + 6, 261, [0.7, 0.3])
    m.ground(['chao_adro', 'chao_adro_b'], 87, gf + 6, 91, TIL, 262, [0.7, 0.3])
    m.ground('chao_calcada', gi0, gj0, gi0 + IGREJA_FUNDO, gf)
    porta_i = gi0 + 4
    for i in range(gi0, gi0 + IGREJA_FUNDO):
        m.put('parede_igreja_ext_lisa_x', i, gj0, predio='igreja')
        t = {gi0 + 1: 'janela', gi0 + 4: 'porta_dupla_aberta_esq', gi0 + 5: 'porta_dupla_aberta_dir',
             gi0 + 8: 'janela'}.get(i, 'lisa')
        m.put('parede_igreja_ext_%s_x' % t, i, gf, predio='igreja')
    for j in range(gj0, gf):
        m.put('parede_igreja_ext_lisa_y', gi0, j, predio='igreja')
        k = j - gj0
        t = 'contraforte' if k % 3 == 0 else ('janela' if k % 3 == 1 else 'lisa')
        t = {gj0 + 7: 'janela_quebrada', gj0 + 13: 'tabuas', gj0 + 5: 'porta'}.get(j, t)
        m.put('parede_igreja_ext_%s_y' % t, gi0 + IGREJA_FUNDO, j, predio='igreja')
    m.put('canto_igreja_ext', gi0 + IGREJA_FUNDO, gf, predio='igreja')
    for j in range(gj0, gf):
        m.put('telhado_igreja_y', gi0, j, predio='igreja')
    m.put('torre_igreja', gi0 - 3, gf - 3, predio='igreja')
    m.solids.append([gi0, gj0, IGREJA_FUNDO, gd])
    B.predios.append({'id': 'igreja', 'area': [gi0 - 3, gj0, IGREJA_FUNDO + 3, gd]})
    B.door('igreja', (porta_i, gf), 'igreja_ver')
    B.marks['igreja'] = [porta_i, gf]
    m.put('bilhete', porta_i + 1, gf)
    it('bilhete_igreja', (porta_i + 1, gf + 1), 'documento', documento='bilhete_igreja')
    m.put('placa_igreja_x', 78, gf + 3)
    it('placa_igreja', (80, gf + 4), 'fala', fala='placa:ruas.igreja')
    for i in (79, 95):
        m.put('banco_adro_x', i, gf + 1)
    for i in (82, 98):
        m.put('poste_lampiao', i, gf + 5)
    B.cerca_x('grade_ferro_x', gf + 6, 74, 104, {86: None, 88: 'portao_ferro_aberto_x', 90: None})
    for j in range(2, gf + 6, 2):
        m.put('grade_ferro_y', 74, j)
        m.put('grade_ferro_y', 104, j)
    m.put('placa_agua_x', 106, 26)
    it('placa_agua', (108, 27), 'fala', fala='placa:ruas.agua_impropria')
    m.put('carro_e_y', 112, 8)
    for nome, i, j in (('decal_folhas', 92, gf + 3), ('decal_galhos', 77, gf + 2), ('decal_folhas', 100, 12)):
        m.put(nome, i, j)
    for k, (i, j) in enumerate(((72, 3), (76, 10), (78, 16), (98, 4), (100, 16), (108, 3), (116, 6), (110, 16),
                                (118, 20), (72, 22))):
        m.put(('pinheiro_a', 'arvore_c', 'pinheiro_b', 'arvore_d')[k % 4], i, j)
    for k, (i, j) in enumerate(((76, gf + 1), (100, gf + 2), (114, 24), (70, 14))):
        m.put(('arbusto_jardim', 'arbusto_a')[k % 2], i, j)

    # ================= Quadra C (entre as ruas, oeste): Varga e Strand (frente para o Moinho) =================
    yb = TIL + 13  # 43: fundos das casas encostam na calçada sul da Tílias (cercas)
    # Varga: sobrado velho barricado (tábuas, porta pregada, caixas e móveis contra a porta)
    B.casa('varga', 'casa_velha', 6, 51, 10, 8, {7: 'tabuas', 9: 'porta_tabuas', 12: 'tabuas', 14: 'janela_quebrada'},
           lado={53: 'tabuas', 56: 'tabuas'}, fundos={10: 'porta_fundos', 13: 'tabuas'}, fala='casa_barricada',
           entra_fundos=10)
    m.ground('chao_caminho', 9, 60, 10, MOI)
    m.put('caixas_pilha', 8, 59)
    m.put('caixa_papelao', 11, 60)
    m.put('cadeira_jardim_tombada_x', 13, 61)
    m.put('caixa_correio_aberta_x', 11, MOI - 1)
    it('correio_varga', (11, MOI - 1), 'fala', fala='placa:ruas.casa_varga')
    m.put('varal_x', 4, 46)
    m.put('balanco_x', 12, 45)
    m.put('galoes_agua_y', 18, 52)
    B.cerca_x('cerca_madeira_x', yb, 0, 24, {8: 'cerca_madeira_quebrada_x'}, fim='cerca_madeira_fim_x')
    B.cerca_y('cerca_madeira_y', 24, yb, MOI - 2, {55: 'cerca_madeira_quebrada_y'})
    # Strand: térrea de reboco (Rua do Moinho, 12), garagem, mureta com portão; garrafas e galões
    B.casa('strand', 'casa_reboco', 32, 51, 12, 8, {33: 'janela', 35: 'porta', 37: 'janela', 39: 'garagem',
                                                    40: 'garagem', 41: 'garagem', 42: 'janela'},
           lado={53: 'janela', 56: 'janela'}, fundos={34: 'porta_fundos'})
    m.ground(['chao_entrada', 'chao_entrada_b'], 39, 59, 42, MOI, 271, [0.7, 0.3])
    m.ground('chao_caminho', 35, 60, 36, MOI)
    for i in (28, 31):
        m.put('muro_baixo_x', i, MOI - 2)
    m.put('portao_ferro_aberto_x', 33, MOI - 2)
    m.put('muro_baixo_x', 36, MOI - 2)
    for i in (28, 33, 38):
        m.put('muro_pilar', i, MOI - 2)
    m.put('caixa_correio_tijolo_x', 43, MOI - 2)
    it('correio_strand', (43, MOI - 2), 'fala', fala='placa:ruas.casa_strand')
    m.put('lixeira_rodas_verde', 44, 60)
    m.put('lixeira_rodas_tombada_x', 45, 62)
    m.put('galoes_agua_x', 33, 47)
    m.put('mesa_jardim', 38, 46)
    m.put('churrasqueira_tijolo_x', 42, 48)
    it('churrasqueira_strand', (42, 48), 'item', item='balas', balas=3, fala='carro_policia_balas')  # T-104
    B.cerca_x('cerca_ripas_x', yb, 26, 50, {34: 'cerca_ripas_portao_x'}, fim='cerca_ripas_fim_x')
    B.cerca_y('cerca_ripas_y', 26, yb, MOI - 2)
    B.cerca_y('cerca_ripas_y', 50, yb, MOI - 2)
    m.put('placa_agua_x', 46, MOI + 11)
    for k, (i, j) in enumerate(((2, 55), (20, 46), (22, 64), (29, 47), (48, 52), (53, 60), (2, 66))):
        m.put(('arvore_c', 'arvore_a', 'pinheiro_b')[k % 3], i, j)
    for k, (i, j) in enumerate(((18, 62), (30, 64), (47, 66))):
        m.put(('arbusto_jardim', 'arbusto_b')[k % 2], i, j)

    # ================= Quadra D (entre a Rua da Igreja e a Travessa): Fenwick e Quill =================
    # Fenwick: sobrado de tijolo com garagem; caixas de mudança fechadas
    B.casa('fenwick', 'casa_tijolo', 71, 51, 12, 8, {72: 'janela', 74: 'porta', 76: 'janela', 78: 'garagem_aberta',
                                                     79: 'garagem_aberta', 80: 'garagem_aberta', 81: 'janela'},
           lado={53: 'janela', 56: 'janela'})
    m.ground(['chao_entrada', 'chao_entrada_b'], 78, 59, 81, MOI, 281, [0.7, 0.3])
    m.ground('chao_caminho', 74, 60, 75, MOI)
    for nome, i, j in (('caixas_pilha', 78, 60), ('caixa_papelao', 80, 61), ('caixas_pilha', 81, 63),
                       ('caixa_papelao', 77, 64)):
        m.put(nome, i, j)
    it('caixas_fenwick', (81, 63), 'item', item='balas', balas=3, fala='carro_policia_balas')  # T-104
    m.put('caixa_correio_x', 76, MOI - 1)
    it('correio_fenwick', (76, MOI - 1), 'fala', fala='placa:ruas.casa_fenwick')
    m.put('lixeira_rodas_azul', 83, 60)
    m.put('piscina_inflavel', 74, 46)
    m.put('decal_brinquedos', 79, 46)
    # Quill: chalé (chaminé de pedra), vasos de planta por toda parte
    B.casa('quill', 'casa_chale', 87, 51, 8, 8, {88: 'janela', 90: 'porta', 93: 'janela'}, lado={53: 'janela'})
    m.ground('chao_caminho', 90, 60, 91, MOI)
    for nome, i, j in (('vasos_flores_x', 88, 60), ('vasos_flores_x', 92, 60), ('vaso_planta_ext', 87, 62),
                       ('vaso_planta_ext', 94, 62), ('canteiro_x', 92, 64), ('canteiro_x', 87, 64),
                       ('vasos_flores_y', 96, 54), ('canteiro_y', 96, 47), ('arbusto_jardim', 89, 46)):
        m.put(nome, i, j)
    m.put('caixa_correio_casinha_x', 92, MOI - 1)
    it('correio_quill', (92, MOI - 1), 'fala', fala='placa:ruas.casa_quill')
    B.cerca_x('cerca_madeira_x', yb, IGR + 13, TRV, fim='cerca_madeira_fim_x')
    B.cerca_y('cerca_ripas_y', 85, yb, MOI - 3, {57: 'cerca_ripas_portao_y'})
    for k, (i, j) in enumerate(((70, 46), (84, 47), (96, 65), (70, 64))):
        m.put(('arvore_d', 'arvore_c')[k % 2], i, j)

    # ================= Quadra E (entre a Travessa e a Rua Alta): Dunn =================
    # Dunn: bangalô verde (oitão na frente); farda no varal, casinha de cachorro vazia
    B.casa('dunn', 'casa_verde', 111, 51, 7, 9, {112: 'janela', 114: 'porta', 116: 'janela'}, lado={54: 'janela'},
           oitao=True)
    m.ground('chao_caminho', 114, 61, 115, MOI)
    m.put('varal_uniforme_x', 108, 46)
    m.put('casinha_cachorro_x', 118, 46)
    it('casinha_dunn', (118, 46), 'item', item='balas', balas=3, fala='carro_policia_balas')  # T-104
    m.put('lixeira_rodas_cinza', 119, 58)
    m.put('lixeira_rodas_tombada_x', 108, 62)
    m.put('caixa_correio_x', 116, MOI - 1)
    it('correio_dunn', (116, MOI - 1), 'fala', fala='placa:ruas.casa_dunn')
    B.cerca_x('cerca_ripas_x', yb, TRV + 8, ALT, {112: 'cerca_ripas_portao_x'})
    for k, (i, j) in enumerate(((107, 55), (120, 64), (108, 66))):
        m.put(('arvore_a', 'pinheiro_b', 'arvore_c')[k % 3], i, j)

    # ================= Sul do Moinho: cercas dos quintais (casas fora do mapa) =================
    B.cerca_x('cerca_madeira_x', MOI + 14, 0, ALT, {16: None, 40: 'cerca_madeira_quebrada_x', 64: None,
                                                     88: 'cerca_madeira_quebrada_x', 104: None})
    for k, (i, j) in enumerate(((6, 85), (22, 86), (44, 85), (70, 86), (92, 85), (112, 86), (130, 84))):
        m.put(('arvore_c', 'arvore_a', 'pinheiro_b', 'arvore_d')[k % 4], i, j)

    # ================= Rua: postes, placas, carros, barricadas, lixo =================
    for i in (8, 30, 50, 76, 110):
        m.put('poste_rua_x', i, TIL)
    for i in (20, 48, 84, 112):
        m.put('poste_rua_x', i, MOI)
    for j in (8, 50):
        m.put('poste_rua_y', IGR, j)
        m.put('poste_rua_y', ALT, j + 6)
    m.put('hidrante', 26, TIL + 1)
    m.put('hidrante', 96, MOI + 1)
    # placas de nome de rua (esquinas) e do bairro
    m.put('placa_rua_tilias_x', 3, TIL + 11)
    it('placa_tilias', (3, TIL + 12), 'fala', fala='placa:ruas.bairro+placa:ruas.rua_tilias')
    m.put('placa_rua_igreja_y', IGR + 1, TIL - 1)
    it('placa_rua_igreja', (IGR, TIL - 2), 'fala', fala='placa:ruas.rua_igreja')
    m.put('placa_rua_moinho_x', IGR - 2, MOI + 11)
    it('placa_rua_moinho', (IGR - 2, MOI + 12), 'fala', fala='placa:ruas.rua_moinho')
    m.put('placa_travessa_fonte_y', TRV - 1, TIL + 13)
    it('placa_travessa', (TRV - 2, TIL + 14), 'fala', fala='placa:ruas.travessa_fonte')
    m.put('placa_rua_alta_y', ALT + 1, TIL - 2)
    it('placa_rua_alta', (ALT, TIL - 3), 'fala', fala='placa:ruas.rua_alta')
    m.put('placa_evacuacao_x', 70, TIL + 11)
    it('placa_evacuacao', (72, TIL + 12), 'fala', fala='placa:ruas.evacuacao_rota')
    m.put('placa_evacuacao_y', ALT + 11, MOI + 2)
    it('placa_onibus', (ALT + 12, MOI + 1), 'fala', fala='placa:ruas.evacuacao_onibus')
    m.put('placa_velocidade_x', ALT + 12, 14)
    it('placa_escola', (ALT + 12, 15), 'fala', fala='placa:ruas.escola')
    # aviso de evacuação colado no poste da Tílias (documento)
    it('aviso_bairro', (30, TIL + 2), 'documento', documento='aviso_bairro')
    # viatura da Unidade 4 (pistola, decisões 52 e 57): na Tílias, antes do 1º grupo (cruzamento)
    VX, VY = 22, TIL + 3
    m.put('carro_policia_aberto_x', VX, VY)
    m.put('decal_marcas_pneu_x', VX - 4, VY + 1)
    it('carro_policia', (VX + 2, VY + 5), 'item', item='pistola', fala='carro_policia_ver+carro_policia_pistola+carro_policia_balas',
       fala_depois='carro_policia_ver')
    it('prancheta_viatura', (VX + 7, VY + 1), 'documento', documento='prancheta_viatura')
    B.marks['viatura'] = [VX + 2, VY + 5]
    # carros abandonados
    for nome, i, j in (('carro_h_x', 40, TIL + 6), ('carro_a_y', IGR + 4, 10), ('carro_g_x', 78, TIL + 3),
                       ('carro_d_x', 104, TIL + 6), ('carro_i_y', TRV + 2, 49), ('carro_c_x', 26, MOI + 6),
                       ('carro_b_x', 66, MOI + 3), ('carro_f_y', ALT + 7, 54), ('carro_g_y', ALT + 4, 74)):
        m.put(nome, i, j)
    # barricadas: bloqueios nas pontas das ruas (o mapa acaba ali) e a dos moradores no Moinho
    for j in (MOI + 3, MOI + 7):
        m.put('barreira_concreto_y', 1, j)
    for i in (IGR + 3, IGR + 7):
        m.put('barreira_concreto_x', i, 1)
    m.put('cavalete_policia_x', IGR + 5, 3)
    for i in (ALT + 3, ALT + 7):
        m.put('barreira_concreto_x', i, 1)
        m.put('barreira_concreto_tombada_x' if i == ALT + 7 else 'barreira_concreto_x', i, H - 2)
    m.put('cone', ALT + 5, 3)
    m.put('cone', ALT + 9, H - 4)
    # T-134 (M9): descida para o centro pelo fim da Rua Alta (calçada leste, ao lado da barreira tombada);
    # a volta do centro chega ali ("centro"). "requer": só no Ato II (a campanha decide; decisão 72).
    m.put('placa_velocidade_x', ALT + 11, H - 4)
    it('saida_centro', (ALT + 12, H - 1), 'trilha', fala='placa:centro.centro', destino='centro', entrada='ruas',
       requer='ato2_iniciado')
    for nome, i, j in (('carro_e_x', 52, MOI + 4), ('barreira_plastico_x', 50, MOI + 9), ('cavalete_policia_tombado_x', 47, MOI + 4),
                       ('barreira_plastico_tombada_x', 60, MOI + 9), ('cone', 55, MOI + 8), ('lixeira_tombada_x', 46, MOI + 6),
                       ('cavalete_x', 104, MOI + 4), ('barreira_plastico_x', 107, MOI + 8)):
        m.put(nome, i, j)
    # malas, roupas, sangue da briga no Moinho, lixo e folhas
    for nome, i, j in (('mala_tombada', 14, TIL + 8), ('mala', 34, TIL + 4), ('bolsa_viagem', 46, TIL + 9),
                       ('mala_aberta_x', 86, TIL + 7), ('mala_tombada_b', 116, MOI + 5)):
        m.put(nome, i, j)
    for nome, i, j in (('decal_roupas', 16, TIL + 5), ('decal_papeis', 36, TIL + 8), ('decal_folhas', 10, TIL + 1),
                       ('decal_lixo_a', 52, TIL + 12), ('decal_rachadura_a', 70, TIL + 5), ('decal_poca_b', 90, TIL + 9),
                       ('decal_folhas', 118, TIL + 4), ('decal_papeis', 62, 20), ('decal_folhas', 60, 48),
                       ('decal_rachadura_b', 64, 58), ('decal_sangue', 44, MOI + 5), ('decal_sangue', 42, MOI + 7),
                       ('decal_roupas', 38, MOI + 6), ('decal_lixo_b', 30, MOI + 9), ('decal_poca_b', 12, MOI + 5),
                       ('decal_folhas', 100, 58), ('decal_lixo_a', 128, 34), ('decal_rachadura_a', 127, 60),
                       ('decal_papeis', 84, MOI + 9), ('decal_folhas', 72, MOI + 7)):
        m.put(nome, i, j)
    for k, (i, j) in enumerate(((16, TIL - 1), (44, TIL - 1), (72, TIL - 1), (100, TIL - 1), (20, MOI + 12),
                                (64, MOI + 12), (100, MOI + 12), (IGR - 1, 16), (IGR + 12, 46), (ALT - 1, 44))):
        m.put(('arvore_c', 'arvore_d')[k % 2], i, j)

    # infectados comuns (decisão 56, T-099): ~10, vagando ou parados; 1º grupo no cruzamento
    # Tílias × Igreja, depois da viatura; ruas largas e quintais deixam contornar
    foes = [('comum_1', 58, TIL + 5, 'w', 'parado', None), ('comum_2', 61, TIL + 8, 'sw', 'parado', None),
            ('comum_3', 64, TIL + 4, 'w', 'vagando', 2), ('comum_4', 62, 54, 'n', 'vagando', 3),
            ('comum_5', 18, MOI + 6, 'e', 'vagando', 3), ('comum_6', 12, 48, 's', 'parado', None),
            ('comum_7', TRV + 2, 60, 'n', 'parado', None), ('comum_8', 100, MOI + 6, 'w', 'vagando', 3),
            ('comum_9', ALT + 6, 40, 's', 'vagando', 3), ('comum_10', 99, TIL - 4, 'w', 'parado', None)]
    inimigos = []
    for ident, i, j, d, est, r in foes:
        f = {'id': ident, 'tipo': 'comum', 'celula': [i, j], 'dir': d, 'estado': est}
        if r:
            f['raio'] = r
        inimigos.append(f)
    B.marks['grupo'] = [61, TIL + 6]

    data = {
        'versao': 1,
        'tarefa': 'T-096',
        'descricao': 'Primeiras ruas (roteiro 7.5; decisões 52, 56, 57, 58): Bairro Vale Norte, 17h–19h, luz de fim '
                     'de tarde. Cinco quadras entre a Rua das Tílias, a Rua do Moinho, a Rua da Igreja, a Travessa '
                     'da Fonte e a Rua Alta; sete casas com pátios das famílias Aldin, Holm, Varga, Fenwick, Quill, '
                     'Dunn e Strand (portas ligadas aos interiores que existem, T-097; Varga pelos fundos); Igreja da Colina no alto (porta '
                     'para o interior da T-098); viatura da Unidade 4 com a pistola antes do primeiro grupo de '
                     'infectados; carros abandonados, barricadas e ~10 infectados comuns. Chegada pelos fundos do '
                     'posto. Gerado por scripts/mundo/gerar_ruas.py (T-096).',
        'tamanho': [W, H],
        'fase': 'dia',
        'luz': {'dia': 'fim_tarde', 'noite': 'noite'},
        'textos': 'ruas',
        'jogador': [1.5, TIL + 6.5],
        'telhado_some': False,
        'entradas': [{'id': 'posto', 'celula': [1.5, TIL + 6.5], 'dir': 'e', 'fala': 'ruas_entrada'},
                     {'id': 'centro', 'celula': [ALT + 12.5, H - 3.5], 'dir': 'n'}] + B.entries,
        'chao': m.floor,
        'paredes': B.walls,
        'objetos': m.objs,
        'solidos': m.solids,
        'luzes': [],
        'predios': B.predios,
        'marcos': dict({'entrada': [1, TIL + 6]}, **B.marks),
        'interacoes': m.inter,
        'inimigos': inimigos,
    }
    return data


if __name__ == '__main__':
    d = ruas()
    open('%s/data/mundo/ruas.json' % ROOT, 'w').write(dump(d))
    print('ruas', 'objetos', len(d['objetos']), 'interacoes', len(d['interacoes']), 'inimigos', len(d['inimigos']))
