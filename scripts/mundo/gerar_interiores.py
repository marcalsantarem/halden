#!/usr/bin/env python3
"""Gera os interiores (T-079, decisão 44): data/mundo/lanchonete.json, motel.json e manutencao.json.

Uso (na raiz do repositório):  python3 scripts/mundo/gerar_interiores.py .
Determinístico: sem aleatoriedade; rodar de novo dá os mesmos arquivos.
Só usa peças do kit (assets/tiles/iso/kit_iso.json; peças de interior da T-078); peça que falta é erro.
Montagens das prévias do AG08 (scripts/art/iso/gerar_cenario_iso.py, scene_int_*).
Contrato (src/match/iso/world_map.gd): portas/entradas (T-077) e "comodos"/"so_em"/"fora_de"/"fase" (T-079).
- Paredes cheias do fundo: peça por célula (objetos); janelas em duas peças, "fase" noite/dia.
- Frente do mapa: paredes cortadas do kit (rodapé); divisórias entre cômodos: meia altura.
- Divisória entre o cômodo da frente e os de trás: cheia ("fora_de" os de trás) e meia ("so_em" eles).
Ids de interações, entradas e portas são contrato com o jogo, o prólogo e os testes: não renomear.
"""
import json, sys

ROOT = sys.argv[1] if len(sys.argv) > 1 else '.'
KIT = json.load(open(ROOT + '/assets/tiles/iso/kit_iso.json'))
INFO = {p['nome']: p for p in KIT['pecas']}


def need(name):
    if name not in INFO:
        raise SystemExit('peça fora do kit: ' + name)
    return name


class Mapa:
    def __init__(self, ident, w, h, style):
        self.id, self.w, self.h, self.style = ident, w, h, style
        self.floor, self.objs, self.inter, self.solids, self.lights = [], [], [], [], []
        self.rooms, self.entries = [], []

    def ground(self, names, x0, y0, x1, y1, seed=0, weights=None):
        names = names if isinstance(names, list) else [names]
        for n in names:
            need(n)
        a = {'area': [x0, y0, x1 - x0, y1 - y0]}
        if len(names) == 1:
            a['peca'] = names[0]
        else:
            a['pecas'] = names
            a['pesos'] = weights or [1.0 / len(names)] * len(names)
            a['semente'] = seed
        self.floor.append(a)

    def put(self, name, x, y, **extra):
        o = {'peca': need(name), 'celula': [x, y]}
        o.update(extra)
        self.objs.append(o)

    def _cell(self, axis, line, i):
        return (i, line) if axis == 'x' else (line, i)

    def wall(self, axis, line, a, b, tipos=None, extra=None):
        """Parede cheia: tipos {célula: 'lisa' | 'porta' | 'janela' | 'azulejo' | ...}. 'janela' e
        'azulejo_janela' viram duas peças (_noite e _dia) com "fase"."""
        tipos = tipos or {}
        for i in range(a, b):
            t = tipos.get(i, 'lisa')
            x, y = self._cell(axis, line, i)
            if t.endswith('janela') or t == 'vitrine':  # T-086: vitrine da loja (dia/noite)
                for f in ('noite', 'dia'):
                    self.put('parede_%s_int_%s_%s_%s' % (self.style, t, f, axis), x, y, fase=f, **(extra or {}))
            else:
                self.put('parede_%s_int_%s_%s' % (self.style, t, axis), x, y, **(extra or {}))

    def cut(self, axis, line, a, b, altura, portas=(), extra=None):
        """Parede cortada ('meia' | 'rodape'); portas: vão com soleira."""
        for i in range(a, b):
            x, y = self._cell(axis, line, i)
            self.put('parede_%s_corte_%s%s_%s' % (self.style, altura, '_porta' if i in portas else '', axis), x, y,
                     **(extra or {}))

    def divider(self, axis, line, a, b, back_rooms, tipos=None, abertas=()):
        """Divisória entre o cômodo da frente e os de trás: cheia vista da frente, meia de trás
        (vão só nas portas abertas)."""
        self.wall(axis, line, a, b, tipos, {'fora_de': back_rooms})
        self.cut(axis, line, a, b, 'meia', abertas, {'so_em': back_rooms})

    def corner(self, x, y, altura='rodape'):
        self.put('canto_%s_corte_%s' % (self.style, altura), x, y)

    def it(self, ident, c, tipo, **kw):
        d = {'id': ident, 'celula': list(c), 'tipo': tipo}
        d.update(kw)
        self.inter.append(d)

    def door_out(self, ident, cell, destino, entrada):
        self.it(ident, cell, 'porta', destino=destino, entrada=entrada)

    def room(self, ident, x, y, w, h):
        self.rooms.append({'id': ident, 'area': [x, y, w, h]})

    def data(self, desc, extra=None):
        d = {
            'versao': 1,
            'tarefa': 'T-079',
            'descricao': desc,
            'tamanho': [self.w, self.h],
            'interior': True,
            'luz': {'noite': 'interior_noite', 'dia': 'interior_dia'},
            'telhado_some': False,
        }
        d.update(extra or {})
        d.update({
            'jogador': self.entries[0]['celula'],
            'entradas': self.entries,
            'comodos': self.rooms,
            'chao': self.floor,
            'objetos': self.objs,
            'solidos': self.solids,
            'luzes': self.lights,
            'interacoes': self.inter,
        })
        return d


# --- Lanchonete: salão (frente), cozinha, 2 banheiros e depósito (fundos) ---
def lanchonete():
    W, H, J = 26, 18, 7  # divisória salão | fundos na linha y = 7
    m = Mapa('lanchonete', W, H, 'lanchonete')
    m.ground(['chao_lanchonete', 'chao_lanchonete_b'], 0, J, W, H, 61, [0.75, 0.25])
    m.ground(['chao_cozinha', 'chao_cozinha_ralo'], 0, 0, 12, J, 62, [0.9, 0.1])
    m.ground('chao_banheiro', 12, 0, 18, J)
    m.ground(['chao_concreto', 'chao_concreto_b'], 18, 0, W, J, 63, [0.8, 0.2])
    back = ['cozinha', 'banheiro_1', 'banheiro_2', 'deposito']
    m.room('salao', 0, J, W, H - J)
    m.room('cozinha', 0, 0, 12, J)
    m.room('banheiro_1', 12, 0, 3, J)
    m.room('banheiro_2', 15, 0, 3, J)
    m.room('deposito', 18, 0, W - 18, J)
    # paredes do fundo (cheias)
    m.wall('x', 0, 0, 18, {i: 'azulejo' for i in range(18)} | {4: 'azulejo_janela', 13: 'azulejo_janela'})
    m.wall('x', 0, 18, W, {22: 'janela'})
    m.wall('y', 0, 0, J, {j: 'azulejo' for j in range(J)})
    m.wall('y', 0, J, H, {12: 'janela', 15: 'janela'})
    # divisória salão | fundos: cozinha (porta vaivém aberta), banheiros (WC), depósito (aberta)
    m.divider('x', J, 0, W, back, {6: 'porta_aberta', 13: 'porta_banheiro', 16: 'porta_banheiro', 21: 'porta_aberta'},
              (6, 13, 16, 21))
    for i in (12, 15, 18):  # entre os cômodos de trás
        m.cut('y', i, 0, J, 'meia')
    # frente e lateral direita cortadas (rodapé); porta da rua em x = 8
    m.cut('x', H, 0, W, 'rodape', (8,))
    m.cut('y', W, 0, H, 'rodape')
    m.corner(W, H)
    # cozinha
    m.put('geladeira_x', 0, 0)
    m.put('prateleira_cozinha_x', 2, 0)
    m.put('fogao_x', 5, 0)
    m.put('chapa_x', 6, 0)
    m.put('fritadeira_x', 8, 0)
    m.put('pia_cozinha_x', 9, 0)
    for j in (2, 3, 4):
        m.put('bancada_inox_y', 0, j)
    m.put('pratos_sujos', 0, 3)
    for i in (4, 5, 6):
        m.put('bancada_inox_x', i, 3)
    m.put('pratos_sujos', 5, 3)
    m.put('decal_manchas', 7, 4)
    m.put('decal_cacos', 2, 5)
    # banheiros
    for i0, esp in ((12, 'espelho_x'), (15, 'espelho_quebrado_x')):
        m.put('vaso_x', i0, 0)
        m.put('pia_banheiro_x', i0 + 2, 0)
        m.put(esp, i0 + 2, 0)
    m.put('decal_cacos', 15, 2)
    m.put('decal_papeis', 12, 3)
    # depósito
    m.put('freezer_deposito_x', 18, 0)
    m.put('caixas_pilha', 20, 0)
    m.put('caixas_pilha', 21, 0)
    m.put('caixas_pilha', 20, 1)
    m.put('vassoura_x', 23, 0)
    m.put('sacos', 24, 0)
    m.put('sacos', 25, 1)
    m.put('prateleira_cozinha_y', 18, 2)
    m.put('esfregao_balde', 19, 5)
    m.put('caixa_papelao', 23, 4)
    m.put('caixa_papelao', 25, 5)
    m.put('decal_sujeira', 21, 3)
    # salão: cardápio, balcão com o caixa aberto, bilhete, rádio e prato; banquinhos entre eles
    m.put('menu_parede_y', 0, 8)
    for i in range(2, 12):
        m.put('balcao_x', i, 10)
    m.put('balcao_ponta_x', 12, 10)
    m.put('vitrine_tortas', 2, 10)
    m.put('caixa_registradora', 3, 10)
    m.put('maquina_cafe', 4, 10)
    m.put('bilhete_balcao', 5, 10)
    m.put('radio', 7, 10)
    m.put('prato', 9, 10)
    m.put('maquina_cafe', 11, 10)
    for i in (4, 6, 8, 10):
        m.put('banquinho', i, 11)
    m.put('cabine_y', 0, 11)
    m.put('cabine_rasgada_y', 0, 14)
    m.put('mesa_cadeiras_x', 14, 10)
    m.put('mesa_cadeiras_x', 19, 10)
    m.put('mesa_cadeiras_x', 15, 14)
    m.put('bilhete_balcao', 20, 10)  # panfleto da Halden em cima da mesa
    m.put('cadeira_tombada_x', 20, 15)
    m.put('cadeira_lanchonete', 22, 13)
    m.put('jukebox', 24, 8)
    m.put('lixeira', 25, 12)
    m.put('telefone_parede_x', 18, J, fora_de=back)
    m.put('decal_sujeira', 7, 14)
    m.put('decal_sujeira', 8, 15)
    m.put('decal_papeis', 12, 12)
    m.put('decal_manchas', 4, 15)
    m.put('decal_manchas', 15, 11)
    m.put('bilhete', 9, 16)  # aviso da água, caído da porta de dentro
    m.lights.append({'tipo': 'lampada', 'celula': [7, 12]})
    # interações (ids e textos do prólogo, T-063)
    m.it('aviso_agua', (9, 16), 'documento', documento='aviso_agua')
    m.it('caixa_aberto', (3, 10), 'fala', fala='caixa_aberto')
    m.it('bilhete_caixa', (5, 10), 'documento', documento='bilhete_caixa')
    m.it('radio', (7, 10), 'fala', fala='radio')
    m.it('pratos', (9, 10), 'fala', fala='pratos')
    m.it('telefone', (18, J), 'fala', fala='telefone')
    m.it('panfleto_halden', (20, 10), 'documento', documento='panfleto_halden')
    # porta da rua: célula do vão (dentro), entrada duas células para dentro, virada para o salão
    m.entries.append({'id': 'porta', 'celula': [8.5, H - 2.5], 'dir': 'n'})
    m.door_out('saida', (8, H - 1), 'prologo', 'lanchonete')
    return m.data('Lanchonete por dentro (roteiro 7.1, decisão 44): salão com cabines e mesas, balcão com o caixa '
                  'aberto, bilhete, rádio e prato, cozinha, 2 banheiros e depósito; telefone na parede, panfleto numa '
                  'mesa, aviso da água na porta de dentro. Gerado por scripts/mundo/gerar_interiores.py (T-079).')


# --- Motel: 6 quartos com banheiro (fundos), corredor e recepção (frente, à esquerda) ---
# Livro de hóspedes: 3 (D. Marsh) e 5 (família Corwin) saíram às pressas (abertos, bagunça de
# fuga); 6 (técnico da Halden), 2 e 4 trancados; 1 é o do jogador (aberto, cama arrumada).
ROOMS, RW = 6, 10
OPEN = {1: 'arrumado', 3: 'fuga_casal', 5: 'fuga_familia'}


def motel():
    W, J, R0, H, RX = ROOMS * RW, 10, 14, 20, 16  # quartos y 0..10, corredor 10..14, recepção x 0..16, y 14..20
    m = Mapa('motel', W, H, 'motel')
    m.ground(['chao_motel_carpete', 'chao_motel_carpete_b'], 0, 0, W, J, 71, [0.8, 0.2])
    m.ground('chao_motel_corredor', 0, J, W, R0)
    m.ground('chao_motel_recepcao', 0, R0, RX, H)
    rooms = ['quarto_%d' % (q + 1) for q in range(ROOMS)]
    for q in range(ROOMS):
        i0 = q * RW
        m.ground('chao_motel_banheiro', i0, 0, i0 + 5, 5)
        m.room(rooms[q], i0, 0, RW, J)
    m.room('corredor', 0, J, W, R0 - J)
    m.room('recepcao', 0, R0, RX, H - R0)
    # fundo: banheiro (azulejo) e quarto (janela com cortina)
    for q in range(ROOMS):
        i0 = q * RW
        m.wall('x', 0, i0, i0 + 5, {i: 'azulejo' for i in range(i0, i0 + 5)})
        m.wall('x', 0, i0 + 5, i0 + RW, {i0 + 8: 'janela'})
        m.put('cortina_x', i0 + 8, 0)
        if q:
            m.cut('y', i0, 0, J, 'meia')
        m.cut('y', i0 + 5, 0, 5, 'meia', (2,))
        m.cut('x', 5, i0, i0 + 5, 'meia', (i0 + 3,))
    m.wall('y', 0, 0, 5, {j: 'azulejo' for j in range(5)})
    m.wall('y', 0, 5, H, {16: 'janela'})
    # parede dos quartos (portas numeradas): cheia do corredor, meia de dentro dos quartos
    tipos, abertas = {}, []
    for q in range(ROOMS):
        n, d = q + 1, q * RW + 7
        if n in OPEN:
            tipos[d] = 'porta_aberta'
            abertas.append(d)
        else:
            tipos[d] = 'porta_quarto_%d' % n
            m.solids.append([d, J, 1, 0.25])  # trancada: a folha fechada é sólida
            m.it('porta_interna_%d' % n, (d, J), 'fala', fala='porta_trancada')
    m.divider('x', J, 0, W, rooms, tipos, abertas)
    # corredor | recepção (meia, vão largo), frente (rodapé) com a porta da rua em x = 7
    m.cut('x', R0, 0, RX, 'meia', (8, 9, 10))
    m.cut('x', R0, RX, W, 'rodape')
    m.cut('y', RX, R0, H, 'rodape')
    m.cut('x', H, 0, RX, 'rodape', (7,))
    m.cut('y', W, 0, R0, 'rodape')
    m.corner(W, R0)
    m.corner(RX, H)
    # corredor
    for i in (4, 13, 23, 33, 43, 55):
        m.put('luminaria_parede_x', i, J, fora_de=rooms)
    m.put('extintor_x', 30, J, fora_de=rooms)
    m.put('maquina_gelo_x', 52, J)
    m.put('vaso_planta', W - 1, R0 - 1)
    m.put('decal_sujeira', 20, 11)
    m.put('decal_sujeira', 41, 11)
    m.put('decal_papeis', 35, 12)
    # quartos e banheiros
    for q in range(ROOMS):
        i0, n = q * RW, q + 1
        m.put('box_chuveiro_y', i0, 0)
        m.put('pia_banheiro_x', i0 + 2, 0)
        m.put('espelho_quebrado_x' if n == 5 else 'espelho_x', i0 + 2, 0)
        m.put('vaso_x', i0 + 3, 0)
        m.put('toalha_x', i0 + 4, 0)
        kind = OPEN.get(n, 'trancado')
        if kind == 'fuga_familia':
            m.put('cama_solteiro_desfeita_y', i0 + 5, 1)
            m.put('criado_mudo_abajur_x', i0 + 7, 1)
            m.put('cama_solteiro_desfeita_y', i0 + 8, 1)
            m.put('comoda_aberta_y', i0 + 9, 5)
            m.put('mala_aberta_x', i0 + 5, 6)
            m.put('decal_roupas', i0 + 6, 4)
            m.put('decal_lencol', i0 + 2, 7)
            m.put('decal_papeis', i0 + 7, 7)
            m.put('cadeira', i0 + 1, 8)
        elif kind == 'fuga_casal':
            m.put('cama_casal_desfeita_y', i0 + 6, 1)
            m.put('criado_mudo_abajur_x', i0 + 9, 1)
            m.put('comoda_aberta_y', i0 + 9, 5)
            m.put('mala_aberta_x', i0 + 5, 6)
            m.put('decal_roupas', i0 + 7, 5)
            m.put('decal_lencol', i0 + 1, 6)
            m.put('cadeira', i0 + 2, 8)
            m.put('quadro_x', i0 + 6, 0)
        else:  # arrumado (o do jogador) e os trancados
            m.put('cama_casal_y', i0 + 6, 1)
            m.put('criado_mudo_abajur_x', i0 + 9, 1)
            m.put('comoda_y', i0 + 9, 5)
            m.put('tv_tubo_y', i0 + 9, 5)
            m.put('quadro_x', i0 + 6, 0)
            m.put('cadeira', i0 + 2, 8)
            if n == 6:
                m.put('mala', i0 + 1, 6)
    # recepção
    for i in range(2, 8):
        m.put('balcao_recepcao_x', i, 16)
    m.put('folhetos', 2, 16)
    m.put('livro_hospedes', 4, 16)
    m.put('campainha', 6, 16)
    m.put('quadro_chaves_y', 0, 15)
    m.put('cadeira', 4, 15)
    m.put('poltrona_y', 0, 18)
    m.put('vaso_planta', 0, 19)
    m.put('vaso_planta', RX - 1, R0)
    m.put('poltrona_y', 12, 17)
    m.put('bilhete', 11, 18)
    m.put('decal_sujeira', 6, 17)
    m.lights.append({'tipo': 'lampada', 'celula': [9, 6]})
    # interações
    m.it('livro_motel', (4, 16), 'documento', documento='livro_motel')
    m.it('cama', (7, 4), 'cama', fala='cama', so_noite=True)
    m.entries.append({'id': 'porta', 'celula': [7.5, H - 2.5], 'dir': 'n'})
    m.door_out('saida', (7, H - 1), 'prologo', 'motel')
    return m.data('Motel por dentro (roteiro 7.1, decisão 44), um prédio só: recepção com balcão e livro de '
                  'hóspedes, corredor e os 6 quartos com banheiro. Coerente com o livro: 1 é o do jogador (cama), '
                  '3 e 5 abertos com bagunça de fuga, 2, 4 e 6 trancados. Gerado por scripts/mundo/gerar_interiores.py (T-079).')


# --- Casa de manutenção (floresta): madeira e concreto, bancada com o pé de cabra ---
def manutencao():
    W, H = 12, 9
    m = Mapa('manutencao', W, H, 'manutencao')
    m.ground(['chao_madeira', 'chao_madeira_b'], 0, 0, 7, H, 91, [0.7, 0.3])
    m.ground(['chao_concreto', 'chao_concreto_b'], 7, 0, W, H, 92, [0.8, 0.2])
    m.room('casa', 0, 0, W, H)
    m.wall('x', 0, 0, W, {2: 'ferramentas', 3: 'ferramentas', 7: 'janela'})
    m.wall('y', 0, 0, H, {2: 'janela'})
    m.cut('x', H, 0, W, 'rodape', (5,))
    m.cut('y', W, 0, H, 'rodape')
    m.corner(W, H)
    m.put('bancada_x', 1, 0)
    m.put('pe_de_cabra_bancada_x', 1, 0, bloqueio='pe_de_cabra_bancada')  # "sobre" a bancada
    m.put('prateleira_latas_x', 4, 0)
    m.put('quadro_ferramentas_x', 8, 0)
    m.put('gerador_x', 8, 0)
    m.put('tambor', 10, 0)
    m.put('tambor_b', 11, 0)
    m.put('tambor_tombado_y', 10, 2)
    m.put('armario_metal_y', 0, 3)
    m.put('beliche_y', 0, 5)
    m.put('mesa_mapa_x', 3, 4)
    m.put('lampiao_mesa', 4, 4)
    m.put('cadeira', 3, 6)
    m.put('lampiao', 7, 7)
    m.put('galao', 11, 5)
    m.put('galao_tombado_x', 9, 6)
    m.put('caixa_papelao', 11, 7)
    m.put('decal_sujeira', 6, 5)
    m.put('decal_papeis', 2, 6)
    m.it('pe_de_cabra', (2, 1), 'item', item='pe_de_cabra', fala='pe_de_cabra', abre='pe_de_cabra_bancada')
    m.it('anotacao_trabalhador', (4, 5), 'documento', documento='anotacao_trabalhador')
    m.entries.append({'id': 'porta', 'celula': [5.5, H - 2.5], 'dir': 'n'})
    m.door_out('saida', (5, H - 1), 'floresta', 'manutencao')
    return m.data('Casa de manutenção por dentro (roteiro 7.3, decisões 41 e 44): bancada com o pé de cabra, '
                  'prateleira, painel de ferramentas, gerador, tambores, armário, beliche e mesa com o mapa e a '
                  'anotação do trabalhador. Gerado por scripts/mundo/gerar_interiores.py (T-079).',
                  {'fase': 'dia', 'textos': 'floresta'})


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


if __name__ == '__main__':  # T-086: gerar_posto.py importa Mapa/dump daqui
    for name, fn in (('lanchonete', lanchonete), ('motel', motel), ('manutencao', manutencao)):
        d = fn()
        open('%s/data/mundo/%s.json' % (ROOT, name), 'w').write(dump(d))
        print(name, 'objetos', len(d['objetos']), 'interacoes', len(d['interacoes']))
