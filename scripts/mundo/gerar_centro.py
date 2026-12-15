#!/usr/bin/env python3
"""Gera o mapa do centro do M9 (T-134; decisões 71–74; textos da T-131): data/mundo/centro.json —
centro de Ashford, manhã do dia 28 (só de dia, decisão 72).

Uso (na raiz do repositório):  python3 scripts/mundo/gerar_centro.py .
Determinístico (sorteios por hash da célula). Só usa peças do kit (assets/tiles/iso/kit_iso.json); peça
que falta é erro. Mesmo padrão de scripts/mundo/gerar_ruas.py (ruas, casas, cercas).

Traçado (células; x para leste, y para o sul; fachadas para o sul ou para o leste, viradas para a câmera):
- Rua do Mercado (ao longo de y, x 104..116): chegada no norte, descendo das ruas do Bairro Vale Norte
  (trilha "subida_ruas" ↔ trilha "saida_centro" no fim da Rua Alta, gerar_ruas.py).
- Rua das Pedras (ao longo de x, y 18..30, pista de pedra): ao norte, Restaurante Lareira, Padaria Aurora,
  Ferragens Kell e uma loja fechada.
- Praça do Relógio (x 40..103, y 31..69): relógio parado, bancos, canteiros, ponto de embarque dos ônibus;
  no lado norte, Lanchonete do Relógio e Mercearia da Praça com a frente para a praça.
- Travessa do Correio (estreita, ao longo de y, x 31..39): o correio fechado (frente para o leste).
- Avenida Central (ao longo de x, y 70..82): ônibus abandonado; no fim (oeste), a delegacia fechada,
  bloqueada por barreiras e com a porta trancada (gancho do M10). Ao sul, estacionamento.

Portas dos 5 estabelecimentos e da delegacia (interiores da T-135 / M10). Enquanto o mapa do interior
(data/mundo/<destino>.json, INTERIORES) não existir, a porta é uma fala de porta trancada com
"interior": "<destino>"; quando existir, rodar o gerador de novo liga a porta ("tipo": "porta",
"entrada": "porta") e a volta cai na entrada "<destino>" deste mapa (já criada). Os 5 interiores vêm de
scripts/mundo/gerar_interiores_centro.py (T-135); a delegacia (M10) fica trancada com a fala
"delegacia_trancada" (a chave é da T-137).
Arte (T-135): PECAS usa a arte do centro da T-133 (docs/arte-kit-iso.md seção 12: fachadas, letreiros,
toldos, calçamentos, relógio, ônibus, ponto, placas, semáforo, banca, chafariz); delegacia, correio e
loja fechada seguem com peças de outros prédios (sem arte própria).
Ids de interações, entradas, marcos e inimigos são contrato com o jogo e os testes: não renomear.
"""
import os, sys

sys.dont_write_bytecode = True

sys.path.insert(0, __file__.rsplit('/', 1)[0] if '/' in __file__ else '.')
from gerar_interiores import Mapa, dump, ROOT  # noqa: E402
import gerar_ruas  # noqa: E402
from gerar_ruas import Bairro, h, ASF, ASF_W, FUNDO, CHAMINE  # noqa: E402

W, H = 124, 100
PED, AV = 18, 70  # j0 das ruas ao longo de x (calçada j0..j0+1, meio-fio j0+2, pista j0+3..j0+10, calçada j0+11..j0+12)
MER = 104  # i0 da Rua do Mercado (ao longo de y; mesma divisão)
TRV = 31  # Travessa do Correio: calçada 31..32, meio-fio 33, pista 34..37, calçada 38..39
DEL_X = 19  # parede leste da delegacia (fim oeste da Avenida Central)
X_END = MER + 3  # as ruas ao longo de x terminam na pista da Rua do Mercado
PX0, PX1, PY0, PY1 = 40, MER, PED + 13, AV  # Praça do Relógio (com a lanchonete e a mercearia)

GRAMA = ['chao_gramado', 'chao_gramado', 'chao_gramado_b']
CALC = ['chao_calcada_centro', 'chao_calcada_centro_b']  # calçada larga do centro (T-133)
gerar_ruas.CALC = CALC  # Bairro.rua_y (gerar_ruas.py) desenha as calçadas com o CALC do módulo

# Interiores futuros (T-135 estabelecimentos; M10 delegacia): loja -> mapa.
INTERIORES = {'lareira': 'lareira', 'lanchonete_relogio': 'lanchonete_relogio', 'padaria': 'padaria',
              'mercearia': 'mercearia', 'ferragens': 'ferragens', 'delegacia': 'delegacia'}

# Papel -> peça do kit (T-135: arte da T-133; delegacia, correio e loja fechada sem arte própria).
PECAS = {
    'pista_pedra': ['chao_paralelepipedo', 'chao_paralelepipedo_b'],  # Rua das Pedras
    'piso_praca': ['chao_praca', 'chao_praca_b'],  # mosaico da praça
    'relogio': 'relogio_praca',  # relógio da praça parado às 4h10
    'onibus_x': 'onibus_x',  # ônibus de evacuação abandonado
    'ponto_onibus_x': 'ponto_onibus_x',
    'placa_embarque_x': 'placa_embarque_x',
    'placa_mercado_y': 'placa_rua_mercado_y',
    'placa_avenida_x': 'placa_avenida_central_x',
    'placa_pedras_x': 'placa_rua_pedras_x',
    'placa_travessa_y': 'placa_travessa_correio_y',
    'placa_praca_x': 'placa_praca_relogio_x',
    'placa_delegacia_x': 'placa_delegacia_x',  # placa "Delegacia - Avenida Central"
    'placa_centro_y': 'placa_centro_y',
    'lareira': 'lareira',  # fachadas: família parede_<loja>_ext_* (T-133)
    'lanchonete': 'lanchonete_relogio',
    'padaria': 'padaria',
    'mercearia': 'mercearia',
    'ferragens': 'ferragens',
    'delegacia': 'manutencao',  # delegacia (porta com cadeado; M10)
    'correio': 'loja',  # correio fechado
    'fechada': 'casa_azul',  # loja fechada da Rua das Pedras
    'banco_praca_x': 'banco_praca_x',
    'banco_jornal_x': 'banco_praca_jornal_x',
    'saco_lixo': 'saco_lixo',
}
TELHADO = {'casa_reboco': 'telhado_casa_reboco', 'loja': 'telhado_loja', 'lanchonete': 'telhado_lanchonete',
           'manutencao': 'telhado_manutencao', 'lareira': 'telhado_centro_sobrado',
           'padaria': 'telhado_centro_sobrado', 'ferragens': 'telhado_centro_sobrado',
           'lanchonete_relogio': 'telhado_centro_terrea', 'mercearia': 'telhado_centro_terrea'}


def interior_exists(dest):
    return os.path.exists('%s/data/mundo/%s.json' % (ROOT, dest))


class Centro(Bairro):
    def __init__(self):
        self.m = Mapa('centro', W, H, '')
        self.walls, self.predios, self.entries, self.marks = [], [], [], {}

    def rua_x(self, j0, x0, x1, seed, pista=None):
        m = self.m
        m.ground(CALC, x0, j0, x1, j0 + 2, seed, [0.75, 0.25])
        m.ground('chao_calcada_meiofio_x', x0, j0 + 2, x1, j0 + 3)
        if pista:
            m.ground(pista, x0, j0 + 3, x1, j0 + 11, seed + 1, [0.7, 0.3])
        else:
            m.ground(ASF, x0, j0 + 3, x1, j0 + 11, seed + 1, ASF_W)
            m.ground('chao_asfalto_faixa_trac_x', x0, j0 + 7, x1, j0 + 8)
        m.ground(CALC, x0, j0 + 11, x1, j0 + 13, seed + 2, [0.75, 0.25])

    def predio(self, ident, estilo, i0, j0, w, d, frente, lado=None, fundos=None, oeste=None, chamine=False):
        """Prédio fechado por fora (convenção do kit: fachada na linha j0 + d, lateral na coluna i0 + w).
        Estilos de casa com telhado de duas águas exigem d = FUNDO; os outros têm laje por célula."""
        m = self.m
        lado, fundos, oeste = lado or {}, fundos or {}, oeste or {}
        m.ground(['chao_concreto', 'chao_concreto_b'], i0, j0, i0 + w, j0 + d, 300 + i0, [0.8, 0.2])
        segs = (('x', j0, i0, i0 + w, fundos, '_x'), ('x', j0 + d, i0, i0 + w, frente, '_x'),
                ('y', i0, j0, j0 + d, oeste, '_y'), ('y', i0 + w, j0, j0 + d, lado, '_y'))
        for eixo, linha, a, z, tipos, suf in segs:
            for k in range(a, z):
                t = tipos.get(k, 'lisa')
                c = (k, linha) if eixo == 'x' else (linha, k)
                m.put('parede_%s_ext_%s%s' % (estilo, t, suf), c[0], c[1], predio=ident)
        m.put('canto_%s_ext' % estilo, i0 + w, j0 + d, predio=ident)
        if FUNDO.get(estilo, 0) > 0:
            assert d == FUNDO[estilo], (estilo, d)
            for i in range(i0, i0 + w):
                m.put('telhado_%s%s_x' % (estilo, '_b' if h(i, j0, 1301) < 0.4 else ''), i, j0, predio=ident)
            if chamine and estilo in CHAMINE:
                m.put('chamine_%s' % estilo, i0 + w, j0 + d // 2, predio=ident)
        else:
            base = TELHADO.get(estilo, 'telhado_' + estilo)
            for i in range(i0, i0 + w):
                for j in range(j0, j0 + d):
                    m.put('%s%s' % (base, '_b' if h(i, j, 1300) < 0.12 else ''), i, j, predio=ident)
        m.solids.append([i0, j0, w, d])
        self.predios.append({'id': ident, 'area': [i0, j0, w, d]})

    def fachada(self, loja, ident, i0, i1, fr, letreiro, rasgados=()):
        """Letreiro (começa na célula letreiro da fachada) e toldos (um por célula de i0 a i1; sem toldo
        nas ferragens), na linha da fachada fr (T-133)."""
        self.m.put('letreiro_%s_x' % loja, letreiro, fr, predio=ident)
        if loja == 'ferragens':
            return
        for i in range(i0, i1):
            self.m.put('toldo_%s%s_x' % (loja, '_rasgado' if i in rasgados else ''), i, fr, predio=ident)

    def door(self, ident, cell, fala, dest=None, leste=False):
        """Porta: trancada (fala) até o interior existir; depois, porta de verdade. Volta do interior na
        entrada <dest>, fora da porta (sul ou leste)."""
        if dest and interior_exists(dest):
            self.m.it(ident, cell, 'porta', destino=dest, entrada='porta')
        elif dest:
            self.m.it(ident, cell, 'fala', fala=fala, interior=dest)
        else:
            self.m.it(ident, cell, 'fala', fala=fala)
        if dest:
            if leste:
                self.entries.append({'id': dest, 'celula': [cell[0] + 1.5, cell[1] + 0.5], 'dir': 'e'})
            else:
                self.entries.append({'id': dest, 'celula': [cell[0] + 0.5, cell[1] + 1.5], 'dir': 's'})


def centro():
    C = Centro()
    m = C.m
    it = m.it
    P = PECAS
    # --- chão: gramados (colina ao norte), ruas, praça, cruzamentos ---
    m.ground(GRAMA, 0, 0, W, H, 401)
    m.ground(['chao_grama', 'chao_grama_b', 'chao_grama_c'], 0, 0, MER, 8, 402, [0.55, 0.3, 0.15])
    m.ground(P['piso_praca'], PX0, PY0, PX1, PY1, 403, [0.7, 0.3])
    m.ground(CALC, 0, PED - 2, MER, PED, 404, [0.75, 0.25])  # calçada larga na frente das lojas
    C.rua_x(PED, 0, X_END, 410, pista=P['pista_pedra'])
    C.rua_x(AV, DEL_X, X_END, 420)
    C.rua_y(MER, 0, H, 430, [(PED, PED + 13), (AV, AV + 13)])
    C.rua_y(TRV, PED + 11, AV + 3, 440, [(PED, PED + 13), (AV, AV + 13)], aw=4, line=False)
    m.ground(['chao_asfalto_a', 'chao_asfalto_b', 'chao_asfalto_c'], 22, AV + 15, 100, H - 2, 450, [0.8, 0.12, 0.08])
    for i in range(24, 98, 4):  # vagas do estacionamento
        m.ground('chao_asfalto_vaga_y', i, AV + 16, i + 1, AV + 21)
        m.ground('chao_asfalto_vaga_y', i, H - 8, i + 1, H - 3)
    m.ground('chao_faixa_pedestre_y', MER + 3, PED + 13, MER + 11, PED + 16)
    m.ground('chao_faixa_pedestre_y', MER + 3, AV - 3, MER + 11, AV)
    m.ground('chao_faixa_pedestre_x', MER - 4, AV + 3, MER, AV + 11)
    m.ground('chao_faixa_pedestre_x', TRV + 9, AV + 3, TRV + 13, AV + 11)

    # ================= Norte da Rua das Pedras: loja fechada, Lareira, Padaria, Ferragens =================
    fj = PED - 9  # 9: fundos; fachadas na linha 17 (calçada larga 16..17)
    fr = fj + 8
    C.predio('loja_fechada', P['fechada'], 8, fj, 10, 8, {9: 'janela', 12: 'porta_tabuas', 15: 'janela_quebrada'},
             lado={11: 'janela'})
    C.door('porta_loja_fechada', (12, fr), 'placa:centro.fechado')
    C.marks['loja_fechada'] = [12, fr]
    # Restaurante Lareira: tijolo, chaminé; aviso na porta (documento), letreiro "Só almoço"
    C.predio('loja_lareira', P['lareira'], 42, fj, 12, 8, {43: 'janela', 45: 'vitrine', 46: 'vitrine', 47: 'porta',
                                                           48: 'vitrine', 49: 'vitrine', 51: 'janela',
                                                           52: 'janela_quebrada'},
             lado={11: 'janela', 14: 'janela'})
    C.fachada('lareira', 'loja_lareira', 44, 51, fr, 45)
    C.door('porta_lareira', (47, fr), 'lareira_ver', INTERIORES['lareira'])
    it('aviso_lareira', (45, fr), 'documento', documento='aviso_lareira')
    it('letreiro_lareira', (51, fr), 'fala', fala='placa:centro.lareira+placa:centro.lareira_horario')
    C.marks['loja_lareira'] = [47, fr]
    for i in (43, 49):
        m.put('vasos_flores_x', i, fr + 1)
    # Padaria Aurora: reboco (laje); galões de água na calçada
    C.predio('loja_padaria', P['padaria'], 60, fj, 10, 8, {61: 'vitrine', 62: 'vitrine', 63: 'porta', 64: 'vitrine',
                                                           65: 'tabuas', 67: 'janela'},
             lado={12: 'janela'})
    C.fachada('padaria', 'loja_padaria', 61, 66, fr, 61)
    C.door('porta_padaria', (63, fr), 'padaria_ver', INTERIORES['padaria'])
    it('letreiro_padaria', (67, fr), 'fala', fala='placa:centro.padaria')
    C.marks['loja_padaria'] = [63, fr]
    m.put('galoes_agua_x', 70, fr - 3)
    m.put('caixas_pilha', 71, fr - 6)
    # Ferragens Kell: sobrado velho, porta arrombada, tábuas
    C.predio('loja_ferragens', P['ferragens'], 76, fj, 12, 8, {77: 'vitrine_quebrada', 78: 'vitrine',
                                                               79: 'porta_arrombada', 80: 'vitrine', 81: 'vitrine',
                                                               84: 'tabuas', 86: 'janela'},
             lado={11: 'tabuas', 14: 'janela'})
    C.fachada('ferragens', 'loja_ferragens', 0, 0, fr, 78)
    C.door('porta_ferragens', (79, fr), 'ferragens_ver', INTERIORES['ferragens'])
    it('letreiro_ferragens', (85, fr), 'fala', fala='placa:centro.ferragens')
    C.marks['loja_ferragens'] = [79, fr]
    m.put('decal_serragem', 79, fr + 1)
    m.put('decal_cacos_vitrine', 77, fr + 1)
    for nome, i, j in (('caixas_pilha', 89, fr - 2), ('lixeira_rodas_cinza', 90, fr - 5), ('saco_lixo', 74, fr - 1),
                       ('saco_lixo', 57, fr - 1), ('lixeira', 56, fr - 4), ('saco_lixo', 20, fr - 2)):
        m.put(nome, i, j)
    for k, (i, j) in enumerate(((2, 2), (6, 6), (22, 3), (28, 7), (34, 2), (38, 8), (56, 3), (72, 2), (92, 3),
                                (96, 8), (100, 2), (30, 12), (2, 12))):
        m.put(('arvore_c', 'arvore_a', 'pinheiro_b', 'arvore_d')[k % 4], i, j)

    # ================= Praça do Relógio =================
    pj = PY0 + 2  # 33: fundos da lanchonete e da mercearia; fachadas na linha 41, para a praça
    pf = pj + 8
    # Lanchonete do Relógio (laje, letreiro de letras soltas); mesas na calçada
    C.predio('loja_lanchonete_relogio', P['lanchonete'], 46, pj, 12, 8,
             {47: 'vitrine', 48: 'vitrine', 49: 'vitrine', 50: 'vitrine', 51: 'porta', 52: 'vitrine', 53: 'vitrine',
              54: 'vitrine', 55: 'janela'}, lado={35: 'janela', 38: 'janela'})
    C.fachada('lanchonete_relogio', 'loja_lanchonete_relogio', 47, 55, pf, 48, (53,))
    C.door('porta_lanchonete_relogio', (51, pf), 'relogio_lanchonete_ver', INTERIORES['lanchonete_relogio'])
    it('letreiro_lanchonete', (55, pf), 'fala', fala='placa:centro.lanchonete_relogio')
    C.marks['loja_lanchonete_relogio'] = [51, pf]
    m.put('mesa_cadeiras_x', 46, pf + 2)
    m.put('mesa_cadeiras_x', 55, pf + 2)
    # Mercearia da Praça (vitrines; comunicado da Vigilância Sanitária colado na vitrine)
    C.predio('loja_mercearia', P['mercearia'], 78, pj, 12, 8,
             {79: 'vitrine_cartaz', 80: 'grade', 81: 'grade', 82: 'grade', 83: 'porta', 84: 'vitrine',
              85: 'vitrine_quebrada', 86: 'grade', 87: 'grade'},
             lado={35: 'vitrine', 38: 'vitrine'})
    C.fachada('mercearia', 'loja_mercearia', 79, 88, pf, 81, (80, 86))
    C.door('porta_mercearia', (83, pf), 'mercearia_ver', INTERIORES['mercearia'])
    it('aviso_vigilancia', (79, pf), 'documento', documento='aviso_vigilancia')
    it('letreiro_mercearia', (87, pf), 'fala', fala='placa:centro.mercearia')
    C.marks['loja_mercearia'] = [83, pf]
    m.put('decal_cacos_vitrine', 85, pf + 1)
    m.put('decal_mercadoria', 86, pf + 2)
    m.put('caixas_pilha', 91, pf - 3)
    # relógio no centro da praça, canteiros e bancos em volta
    RX, RY = 70, 55
    m.put(P['relogio'], RX, RY)
    it('relogio', (RX, RY), 'fala', fala='relogio_parado')
    C.marks['relogio'] = [RX, RY]
    for i, j in ((RX - 4, RY - 4), (RX + 3, RY - 4), (RX - 4, RY + 4), (RX + 3, RY + 4)):
        m.put('canteiro_x', i, j)
    for i, j in ((RX - 9, RY - 1), (RX + 7, RY - 1)):
        m.put(P['banco_praca_x'], i, j)
    m.put(P['banco_jornal_x'], 60, 63)
    it('jornal_praca', (61, 64), 'documento', documento='jornal_praca')
    for k, (i, j) in enumerate(((44, 47), (44, 60), (56, 52), (84, 52), (96, 47), (96, 60), (62, 45), (78, 45))):
        m.put(('arvore_a', 'arvore_c')[k % 2], i, j)
    for k, (i, j) in enumerate(((42, 54), (100, 54), (64, 36), (74, 36))):
        m.put(('arbusto_jardim', 'arbusto_a')[k % 2], i, j)
    m.put('chafariz', 48, 52)  # T-133: chafariz, banca de jornal e semáforos
    m.put('banca_jornal_x', 68, 43)
    m.put('decal_jornais', 66, 45)
    m.put('semaforo_x', MER - 3, AV)
    m.put('semaforo_y', MER, PED + 15)
    # ponto de embarque dos ônibus (sul da praça), malas e carrinho de bebê
    m.put(P['ponto_onibus_x'], 70, PY1 - 3)
    m.put(P['placa_embarque_x'], 76, PY1 - 1)
    it('placa_embarque', (78, PY1 - 1), 'fala', fala='placa:centro.embarque')
    for nome, i, j in (('mala_tombada', 64, PY1 - 4), ('carrinho_bebe_x', 66, PY1 - 3), ('mala_aberta_x', 76, PY1 - 4),
                       ('bolsa_viagem', 78, PY1 - 2), ('mala', 62, PY1 - 2), ('decal_roupas', 68, PY1 - 6),
                       ('decal_papeis', 80, PY1 - 6), ('decal_lixo_a', 58, 58)):
        m.put(nome, i, j)
    it('malas_praca', (66, PY1 - 3), 'fala', fala='praca_ver')
    C.marks['praca'] = [70, 62]
    m.put(P['placa_praca_x'], PX1 - 4, 44)
    it('placa_praca', (PX1 - 4, 44), 'fala', fala='placa:centro.praca')
    m.put('placa_agua_x', 86, 60)
    it('placa_agua', (88, 61), 'fala', fala='placa:centro.agua_impropria')
    m.put('galoes_fileira_x', 86, 63)
    m.put(P['placa_delegacia_x'], PX0 + 2, PY1 - 2)
    it('placa_delegacia', (PX0 + 2, PY1 - 2), 'fala', fala='placa:centro.delegacia_rota')
    for i in (PX0 + 1, 58, 84, PX1 - 2):
        m.put('poste_lampiao', i, PY1 - 1)

    # ================= Oeste: correio fechado (Travessa do Correio) =================
    C.predio('correio', P['correio'], 16, 40, 14, 12, {17: 'vitrine', 21: 'vitrine', 26: 'vitrine'},
             lado={42: 'vitrine', 46: 'porta', 49: 'vitrine'})
    C.door('porta_correio', (TRV - 1, 46), 'placa:centro.fechado')
    C.marks['correio'] = [TRV - 1, 46]
    m.put('caixa_correio_x', TRV - 1, 52)
    for k, (i, j) in enumerate(((4, 34), (10, 44), (4, 54), (12, 60), (24, 58), (28, 34))):
        m.put(('arvore_d', 'pinheiro_b', 'arvore_c')[k % 3], i, j)
    m.put('cerca_madeira_x', 2, 63)
    m.put('cerca_madeira_x', 6, 63)
    m.put('lixeira_rodas_verde', 14, 56)
    m.put('saco_lixo', 15, 57)

    # ================= Avenida Central: ônibus, delegacia no fim =================
    # delegacia (fim oeste da avenida): fachada para o leste, porta com cadeado, barreiras na frente
    C.predio('delegacia', P['delegacia'], 3, AV - 6, DEL_X - 3, 24,
             {4: 'janela', 8: 'janela', 12: 'janela', 16: 'janela'},
             lado={AV - 4: 'janela', AV - 1: 'janela', AV + 2: 'janela', AV + 6: 'porta_cadeado', AV + 10: 'janela',
                   AV + 13: 'janela', AV + 16: 'janela'})
    DY = AV + 6
    C.door('porta_delegacia', (DEL_X, DY), 'delegacia_trancada', INTERIORES['delegacia'], leste=True)
    C.marks['delegacia'] = [DEL_X, DY]
    m.ground(CALC, DEL_X, AV - 6, DEL_X + 2, AV + 18, 460, [0.75, 0.25])
    for j in (AV + 1, AV + 9):
        m.put('barreira_concreto_y', DEL_X + 4, j)
    m.put('cavalete_policia_y', DEL_X + 7, AV + 1)
    m.put('cavalete_policia_tombado_y', DEL_X + 7, AV + 9)
    m.put('carro_policia_x', DEL_X + 10, AV + 13)
    m.put('cone', DEL_X + 3, AV + 6)
    m.put('cone', DEL_X + 3, AV + 7)
    m.put('decal_papeis', DEL_X + 2, AV + 4)
    m.put('caixas_doacao', DEL_X + 1, AV - 4)
    # ônibus de evacuação abandonado na frente do ponto de embarque
    m.put(P['onibus_x'], 62, AV + 3)
    m.put('decal_marcas_pneu_x', 56, AV + 4)
    C.marks['onibus'] = [68, AV + 4]
    m.put(P['placa_avenida_x'], 100, AV)
    it('placa_avenida', (100, AV), 'fala', fala='placa:centro.avenida_central')
    # carros, barricadas e lixo
    for nome, i, j in (('carro_a_x', 40, AV + 6), ('carro_h_x', 84, AV + 7), ('carro_c_y', MER + 4, 6),
                       ('carro_b_y', MER + 7, 50), ('carro_g_y', MER + 4, 86), ('carro_d_x', 22, PED + 3),
                       ('carro_f_x', 88, PED + 6), ('carro_i_x', 30, AV + 17), ('carro_e_x', 50, AV + 17),
                       ('carro_c_x', 74, H - 8), ('carro_b_x', 42, H - 8)):
        m.put(nome, i, j)
    for j in (PED + 3, PED + 7):
        m.put('barreira_concreto_y', 1, j)
    for i in (MER + 3, MER + 7):
        m.put('barreira_concreto_x' if i == MER + 3 else 'barreira_concreto_tombada_x', i, H - 2)
    m.put('cone', MER + 9, H - 4)
    for nome, i, j in (('barreira_plastico_x', 44, PED + 4), ('cavalete_x', 96, PED + 3), ('cone', 99, PED + 9),
                       ('barreira_plastico_tombada_x', 90, AV + 3), ('cavalete_policia_tombado_x', 46, AV + 9)):
        m.put(nome, i, j)
    for i in range(22, 100, 2):  # mureta do estacionamento, com vãos
        if i not in (34, 36, 60, 62, 86, 88):
            m.put('muro_baixo_x', i, AV + 14)
    for nome, i, j in (('decal_sangue', 64, AV + 9), ('decal_sangue', 66, AV + 10), ('decal_roupas', 58, AV + 8),
                       ('decal_lixo_b', 80, AV + 11), ('decal_rachadura_a', 30, AV + 5), ('decal_poca_b', 92, AV + 6),
                       ('decal_folhas', 12, PED + 6), ('decal_papeis', 34, PED + 8), ('decal_lixo_a', 70, PED + 9),
                       ('decal_rachadura_b', MER + 6, 30), ('decal_oleo', MER + 8, 60), ('decal_folhas', MER + 5, 90),
                       ('decal_papeis', 50, PED + 12), ('decal_lixo_b', 98, PED + 12), ('decal_poca_a', 60, H - 5),
                       ('decal_oleo', 36, H - 6)):
        m.put(nome, i, j)
    for nome, i, j in (('saco_lixo', 98, AV - 1), ('saco_lixo', 99, AV - 2), ('lixeira_tombada_x', 34, AV + 12),
                       ('mala_tombada_b', 52, AV + 5), ('saco_lixo', MER + 12, 40), ('lixeira', MER + 12, 44)):
        m.put(nome, i, j)

    # ================= Leste da Rua do Mercado =================
    for k, (i, j) in enumerate(((119, 4), (121, 14), (119, 26), (121, 40), (119, 56), (121, 66), (119, 80),
                                (121, 92))):
        m.put(('arvore_c', 'arvore_d', 'pinheiro_b')[k % 3], i, j)
    for j in range(0, H - 1, 2):
        if j not in (30, 32, 70, 72):
            m.put('grade_ferro_y', MER + 14, j)

    # ================= Rua: postes, placas =================
    for i in (10, 36, 58, 92):
        m.put('poste_rua_x', i, PED)
    for i in (30, 56, 80, 96):
        m.put('poste_rua_x', i, AV)
    for j in (10, 48, 88):
        m.put('poste_rua_y', MER, j)
    m.put('hidrante', 26, PED + 1)
    m.put('hidrante', MER + 12, 76)
    m.put(P['placa_mercado_y'], MER + 1, PED - 4)
    it('placa_mercado', (MER + 1, PED - 4), 'fala', fala='placa:centro.rua_mercado')
    m.put(P['placa_pedras_x'], 26, PED + 11)
    it('placa_pedras', (27, PED + 12), 'fala', fala='placa:centro.rua_pedras')
    m.put(P['placa_travessa_y'], TRV, PED + 14)
    it('placa_travessa', (TRV, PED + 15), 'fala', fala='placa:centro.travessa_correio')

    # chegada (das ruas, pela Rua do Mercado) e volta
    EX, EY = MER + 7, 2
    m.put(P['placa_centro_y'], MER + 12, 3)
    it('subida_ruas', (MER + 7, 0), 'trilha', fala='placa:ruas.bairro', destino='ruas', entrada='centro')

    # infectados comuns (decisão 72: uns 15; lentos de dia): vagando ou parados, de costas para ruas largas
    # e calçadas, para dar a volta e chegar por trás (golpe de surpresa da faca, decisão 74)
    foes = [('comum_1', MER + 7, 16, 'n', 'vagando', 3), ('comum_2', MER + 8, 40, 's', 'parado', None),
            ('comum_3', 60, PED + 6, 'e', 'vagando', 3), ('comum_4', 86, PED + 5, 'e', 'parado', None),
            ('comum_5', 18, PED + 6, 'w', 'parado', None), ('comum_6', 66, 49, 'n', 'parado', None),
            ('comum_7', 76, 58, 'e', 'vagando', 2), ('comum_8', 52, 46, 'n', 'parado', None),
            ('comum_9', 92, 50, 's', 'vagando', 3), ('comum_10', TRV + 5, 56, 's', 'parado', None),
            ('comum_11', 56, AV + 7, 'w', 'vagando', 3), ('comum_12', 80, AV + 5, 'w', 'parado', None),
            ('comum_13', 44, AV + 9, 'e', 'parado', None), ('comum_14', DEL_X + 12, AV + 3, 'w', 'parado', None),
            ('comum_15', 60, H - 12, 'n', 'vagando', 3)]
    inimigos = []
    for ident, i, j, d, est, r in foes:
        f = {'id': ident, 'tipo': 'comum', 'celula': [i, j], 'dir': d, 'estado': est}
        if r:
            f['raio'] = r
        inimigos.append(f)

    data = {
        'versao': 1,
        'tarefa': 'T-134',  # arte da T-133 e interiores ligados na T-135
        'descricao': 'Centro de Ashford (M9; decisões 71–74; textos da T-131): manhã do dia 28, só de dia. Praça do '
                     'Relógio (relógio parado, ponto de embarque dos ônibus), Rua do Mercado, Rua das Pedras, Avenida '
                     'Central (ônibus abandonado; no fim, a delegacia fechada e bloqueada, gancho do M10) e Travessa do '
                     'Correio. Restaurante Lareira, Lanchonete do Relógio, Padaria Aurora, Mercearia da Praça e '
                     'Ferragens Kell com portas para os interiores (T-135); ~15 infectados comuns. Chegada das ruas '
                     'do Bairro Vale Norte pela Rua do Mercado. Gerado por scripts/mundo/gerar_centro.py (T-134).',
        'tamanho': [W, H],
        'fase': 'dia',
        'luz': {'dia': 'dia', 'noite': 'noite'},
        'textos': 'centro',
        'jogador': [EX + 0.5, EY + 0.5],
        'telhado_some': False,
        'entradas': [{'id': 'ruas', 'celula': [EX + 0.5, EY + 0.5], 'dir': 's',
                      'fala': 'placa:centro.centro+centro_entrada+infectados_dia'}] + C.entries,
        'chao': m.floor,
        'paredes': C.walls,
        'objetos': m.objs,
        'solidos': m.solids,
        'luzes': [],
        'predios': C.predios,
        'marcos': dict({'entrada': [EX, EY]}, **C.marks),
        'interacoes': m.inter,
        'inimigos': inimigos,
    }
    return data


if __name__ == '__main__':
    d = centro()
    open('%s/data/mundo/centro.json' % ROOT, 'w').write(dump(d))
    print('centro', 'objetos', len(d['objetos']), 'interacoes', len(d['interacoes']), 'inimigos', len(d['inimigos']))
