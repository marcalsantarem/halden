#!/usr/bin/env python3
"""Gera os interiores dos 5 estabelecimentos do centro (T-135; decisões 72–75; textos da T-131):
data/mundo/lareira.json, lanchonete_relogio.json, padaria.json, mercearia.json e ferragens.json.

Uso (na raiz do repositório):  python3 scripts/mundo/gerar_interiores_centro.py .
Depois: python3 scripts/mundo/gerar_centro.py . (liga as portas do centro aos interiores que existem).
Determinístico; só usa peças do kit (peças do centro da T-133, docs/arte-kit-iso.md seção 12).
Montagens das prévias do AG08 (scripts/art/iso/gerar_cenario_iso.py, scene_int_lareira/_lojas_a/_lojas_b):
fundo e esquerda cheios, frente e direita só o rodapé. A frente da loja por dentro (vitrine_dia +
porta_vidro) fica na parede da esquerda (x = 0), como a loja do posto: a porta da rua é a célula (0, j)
e a chegada "porta" fica 2 células para dentro, virada para o leste. Só de dia (sem janela_noite).
- Lareira: salão (mesas postas, lareira) e cozinha no fundo; a faca na barra magnética da parede
  (item "faca", peça faca_parede → faca_parede_vazia ao pegar, via "bloqueio"/"peca_aberta") e o
  quadro com o bilhete_cozinha ao lado. Único item novo do centro.
- Lanchonete do Relógio: balcão com xícaras e o caderno (caderno_lanchonete), relógio parado.
- Padaria Aurora: forno, estantes com galões, farinha com pegadas, mesa com o diário (diario_padaria).
- Mercearia da Praça: gôndolas saqueadas e de garrafas da torneira, balcão com balança.
- Ferragens Kell: estantes, painel vazio, caixa com o livro de vendas (caderno_ferragens); escritório
  com o rádio (interação "radio_ferragens": o fim do M9 é ligado a esse id, T-137) e o aviso_delegacia.
Infectados dentro: 2 no total (padaria e mercearia), além dos ~15 da rua.
Ids de interações, entradas e portas são contrato com o jogo, o centro e os testes: não renomear.
"""
import sys

sys.dont_write_bytecode = True

sys.path.insert(0, __file__.rsplit('/', 1)[0] if '/' in __file__ else '.')
from gerar_interiores import Mapa, dump, ROOT  # noqa: E402

EXTRA = {'tarefa': 'T-135', 'fase': 'dia', 'textos': 'centro'}


def frente(m, W, H, j_porta, fala):
    """Rodapé da frente e da direita, canto; porta da rua na parede da esquerda (célula (0, j_porta))."""
    m.cut('x', H, 0, W, 'rodape')
    m.cut('y', W, 0, H, 'rodape')
    m.corner(W, H)
    m.entries.append({'id': 'porta', 'celula': [2.5, j_porta + 0.5], 'dir': 'e', 'fala': fala})
    m.door_out('saida', (0, j_porta), 'centro', m.id)


def vitrines(j0, j1, porta, antes=()):
    """Tipos da parede da esquerda: lisa nas células de antes, vitrine_dia de j0 a j1 e a porta de vidro."""
    t = {j: 'lisa' for j in antes}
    t.update({j: ('porta_vidro' if j == porta else 'vitrine_dia') for j in range(j0, j1)})
    return t


# --- Restaurante Lareira: salão (frente) e cozinha (fundo) ---
def lareira():
    W, H, J, PJ = 16, 12, 5, 9
    m = Mapa('lareira', W, H, 'lareira')
    m.ground(['chao_cozinha', 'chao_cozinha_ralo'], 0, 0, W, J, 1351, [0.9, 0.1])
    m.ground('chao_restaurante', 0, J, W, H)
    back = ['cozinha']
    m.room('cozinha', 0, 0, W, J)
    m.room('salao', 0, J, W, H - J)
    m.wall('x', 0, 0, W, {i: 'azulejo' for i in range(W)} | {12: 'azulejo_janela_dia'})
    m.wall('y', 0, 0, J, {j: 'azulejo' for j in range(J)})
    m.wall('y', 0, J, H, vitrines(7, H, PJ, (5, 6)))
    m.divider('x', J, 0, W, back, {10: 'porta_aberta'}, (10,))
    frente(m, W, H, PJ, 'lareira_dentro')
    # cozinha: geladeira, bancadas, a faca na barra magnética e o quadro com o bilhete; fogões com a panela
    m.put('geladeira_x', 0, 0)
    for i in (2, 3, 4, 5):
        m.put('bancada_inox_x', i, 0)
    m.put('pratos_sujos', 2, 0)
    m.put('faca_parede_x', 3, 0, bloqueio='faca_parede', peca_aberta='faca_parede_vazia_x')
    m.put('quadro_cozinha_x', 5, 0)
    m.put('fogao_x', 6, 0)
    m.put('fogao_x', 7, 0)
    m.put('chapa_x', 8, 0)
    m.put('pia_cozinha_x', 10, 0)
    m.put('prateleira_cozinha_x', 13, 0)
    m.put('bancada_inox_x', 12, 3)
    m.put('bancada_inox_x', 13, 3)
    m.put('pratos_sujos', 13, 3)
    m.put('decal_manchas', 6, 2)
    m.put('decal_cacos', 3, 3)
    # salão: lareira de tijolo, mesas postas com comida seca, bilhete caído
    m.put('lareira_tijolo_y', 0, J)
    m.put('mesa_posta', 3, 6)
    m.put('mesa_posta', 9, 7)  # longe da porta da cozinha (10, 5)
    m.put('mesa_posta_b_x', 13, 8)
    m.put('mesa_posta_b_y', 6, 10)
    m.put('cadeira_tombada_x', 12, 11)
    m.put('decal_papeis', 2, 10)
    m.put('decal_sujeira', 12, 6)
    m.lights.append({'tipo': 'lampada', 'celula': [8, 8]})
    m.it('faca', (3, 1), 'item', item='faca', fala='faca_achada', abre='faca_parede')
    m.it('bilhete_cozinha', (5, 1), 'documento', documento='bilhete_cozinha')
    m.it('cozinha_lareira', (7, 1), 'fala', fala='lareira_cozinha')
    return m.data('Restaurante Lareira por dentro (T-135; decisões 72–75): salão com mesas postas e comida seca, '
                  'lareira de tijolo e a frente de vidro; cozinha no fundo com a panela no fogão apagado, a faca '
                  'de cozinha na barra magnética (item; fica a barra vazia) e o quadro com o bilhete da Ruth. '
                  'Gerado por scripts/mundo/gerar_interiores_centro.py (T-135).', EXTRA)


# --- Lanchonete do Relógio: salão com balcão, cabines e jukebox ---
def lanchonete_relogio():
    W, H, PJ = 13, 10, 6
    m = Mapa('lanchonete_relogio', W, H, 'lanchonete_relogio')
    m.ground('chao_lanchonete', 0, 0, W, H)
    m.room('salao', 0, 0, W, H)
    m.wall('x', 0, 0, W, {10: 'azulejo_porta_aberta', 11: 'azulejo', 12: 'azulejo'})
    m.wall('y', 0, 0, H, vitrines(3, H, PJ, (0, 1, 2)))
    frente(m, W, H, PJ, 'relogio_lanchonete_dentro')
    m.put('telefone_parede_x', 1, 0)
    m.put('menu_parede_x', 2, 0)
    m.put('relogio_parede_x', 6, 0)
    m.put('prateleira_cozinha_x', 7, 0)
    for i in range(3, 9):
        m.put('balcao_x', i, 3)
    m.put('balcao_ponta_x', 9, 3)
    m.put('caixa_registradora', 4, 3)
    m.put('caderno_balcao', 5, 3)
    m.put('xicaras_balcao', 6, 3)
    m.put('maquina_cafe', 7, 3)
    m.put('vitrine_tortas', 8, 3)
    for i in (3, 5, 7):
        m.put('banquinho', i, 5)
    m.put('cabine_x', 9, 7)
    m.put('cabine_rasgada_x', 4, 8)
    m.put('jukebox', 12, 5)
    m.put('lixeira', 12, 2)
    m.put('decal_sujeira', 3, 6)
    m.put('decal_manchas', 8, 5)
    m.put('decal_papeis', 10, 1)
    m.lights.append({'tipo': 'lampada', 'celula': [6, 6]})
    m.it('caderno_lanchonete', (5, 4), 'documento', documento='caderno_lanchonete')
    m.it('relogio_lanchonete', (6, 1), 'fala', fala='relogio_parado')
    return m.data('Lanchonete do Relógio por dentro (T-135; decisões 72–75): balcão com xícaras de café seco, '
                  'o caixa e o caderno de pedidos da Nell, banquinhos, cabines, jukebox e o relógio de parede '
                  'parado às 4h10. Gerado por scripts/mundo/gerar_interiores_centro.py (T-135).', EXTRA)


# --- Padaria Aurora: loja (frente) e área do forno atrás dos balcões ---
def padaria():
    W, H, PJ = 12, 10, 6
    m = Mapa('padaria', W, H, 'padaria')
    m.ground('chao_padaria', 0, 0, W, H)
    m.room('padaria', 0, 0, W, H)
    m.wall('x', 0, 0, W, {4: 'azulejo', 5: 'azulejo', 6: 'azulejo', 7: 'azulejo', 8: 'azulejo', 10: 'porta'})
    m.wall('y', 0, 0, H, vitrines(4, H, PJ, (0, 1, 2, 3)))
    frente(m, W, H, PJ, 'padaria_dentro')
    m.put('prateleira_pao_galoes_x', 0, 0)
    m.put('prateleira_pao_x', 2, 0)
    m.put('forno_padaria_x', 4, 0)
    m.put('sacos_farinha', 8, 0)
    m.put('sacos_farinha', 9, 0)
    m.put('prateleira_pao_galoes_y', 0, 2)
    m.put('mesa_farinha', 8, 3)
    for i in (3, 5):
        m.put('vitrine_padaria_x', i, 5)
    m.put('decal_farinha', 4, 6)
    m.put('mesa', 10, 7)
    m.put('bilhete', 10, 7)
    m.put('cadeira', 10, 8)
    m.put('decal_sujeira', 2, 8)
    m.lights.append({'tipo': 'lampada', 'celula': [6, 5]})
    m.it('diario_padaria', (10, 7), 'documento', documento='diario_padaria')
    d = m.data('Padaria Aurora por dentro (T-135; decisões 72–75): forno de lastro, estantes com galões de água '
               'no lugar do pão, balcões-vitrine vazios, farinha no chão com pegadas, sacos e a mesa de trabalho; '
               'mesa com o diário da Ada. Um infectado parado junto do forno. '
               'Gerado por scripts/mundo/gerar_interiores_centro.py (T-135).', EXTRA)
    d['inimigos'] = [{'id': 'padaria_1', 'tipo': 'comum', 'celula': [6, 3], 'dir': 'n', 'estado': 'parado'}]
    return d


# --- Mercearia da Praça: salão saqueado ---
def mercearia():
    W, H, PJ = 13, 10, 6
    m = Mapa('mercearia', W, H, 'mercearia')
    m.ground('chao_mercearia', 0, 0, W, H)
    m.room('mercearia', 0, 0, W, H)
    m.wall('x', 0, 0, W, {11: 'porta'})
    m.wall('y', 0, 0, H, vitrines(3, H, PJ, (0, 1, 2)))
    frente(m, W, H, PJ, 'mercearia_dentro')
    m.put('prateleira_cozinha_x', 1, 0)
    m.put('caixas_pilha', 4, 0)
    m.put('caixote_frutas_x', 6, 0)
    m.put('caixote_frutas_x', 8, 0)
    m.put('gondola_garrafas_x', 3, 3)
    m.put('gondola_saqueada_x', 7, 3)
    m.put('gondola_saqueada_x', 3, 6)
    m.put('gondola_tombada_x', 7, 5)
    for i in (10, 11):
        m.put('balcao_loja_x', i, 8)
    m.put('balanca', 10, 8)
    m.put('caixa_loja', 11, 8)
    m.put('decal_mercadoria', 5, 8)
    m.put('decal_mercadoria_b', 1, 4)
    m.put('decal_cacos', 2, 7)
    m.lights.append({'tipo': 'lampada', 'celula': [6, 5]})
    m.it('garrafas_mercearia', (4, 4), 'fala', fala='mercearia_dentro')
    d = m.data('Mercearia da Praça por dentro (T-135; decisões 72–75): gôndolas saqueadas, uma tombada, a de '
               'garrafas de água da torneira (só elas sobraram), caixotes de frutas podres e o balcão com a '
               'balança. Um infectado vagando. Gerado por scripts/mundo/gerar_interiores_centro.py (T-135).', EXTRA)
    d['inimigos'] = [{'id': 'mercearia_1', 'tipo': 'comum', 'celula': [10, 2], 'dir': 'w', 'estado': 'vagando',
                      'raio': 2}]
    return d


# --- Ferragens Kell: loja (frente) e escritório com o rádio (fundo, à direita) ---
def ferragens():
    W, H, PJ, EX, EJ = 14, 10, 7, 9, 4  # escritório: x 9..14, y 0..4
    m = Mapa('ferragens', W, H, 'ferragens')
    m.ground(['chao_concreto', 'chao_concreto_b'], 0, 0, W, H, 1355, [0.8, 0.2])
    m.ground('chao_escritorio', EX, 0, W, EJ)
    back = ['escritorio']
    m.room('escritorio', EX, 0, W - EX, EJ)
    m.room('loja', 0, 0, W, H)
    m.wall('x', 0, 0, W, {11: 'janela_dia'})
    m.wall('y', 0, 0, H, vitrines(4, H, PJ, (0, 1, 2, 3)))
    # escritório: parede da esquerda cheia de dentro (porta aberta), meia de fora; frente pela divisória
    m.wall('y', EX, 0, EJ, {2: 'porta_aberta'}, {'so_em': back})
    m.cut('y', EX, 0, EJ, 'meia', (2,), {'fora_de': back})
    m.divider('x', EJ, EX, W, back)
    frente(m, W, H, PJ, 'ferragens_dentro')
    # loja: estantes (uma saqueada), painel com o contorno das ferramentas, carretéis vazios, balcão
    m.put('prateleira_ferragens_x', 0, 0)
    m.put('prateleira_ferragens_vazia_x', 2, 0)
    m.put('painel_ferramentas_x', 4, 0)
    m.put('carretel', 6, 0)
    m.put('carretel', 7, 0)
    m.put('prateleira_ferragens_vazia_y', 0, 2)
    m.put('latas_tinta', 3, 3)
    for i in range(4, 8):
        m.put('balcao_loja_x', i, 6)
    m.put('caixa_loja', 5, 6)
    m.put('decal_papeis', 3, 8)
    m.put('decal_serragem', 9, 7)
    m.put('caixas_pilha', 12, 6)
    # escritório: mesa com o rádio da delegacia, cadeira, arquivo aberto, quadro de avisos
    m.put('mesa_escritorio_x', 11, 1)  # vão livre da porta (9, 2) até o fundo
    m.put('radio_comunicacao_x', 12, 1)
    m.put('cadeira_escritorio_x', 12, 2)
    m.put('quadro_avisos_x', 9, 0)
    m.put('arquivo_aberto_x', 10, 0)
    m.lights.append({'tipo': 'lampada', 'celula': [6, 6]})
    m.it('caderno_ferragens', (5, 7), 'documento', documento='caderno_ferragens')
    m.it('aviso_delegacia', (9, 1), 'documento', documento='aviso_delegacia')
    m.it('radio_ferragens', (12, 1), 'fala', fala='radio_achado+radio_delegacia')
    return m.data('Ferragens Kell por dentro (T-135; decisões 72–75): estantes de aço, uma saqueada, o painel com o '
                  'contorno do que levaram (cadeado, corrente), carretéis vazios e o balcão com o livro de vendas; '
                  'escritório no fundo com o rádio da delegacia (fim do M9) e o aviso da polícia no quadro. '
                  'Gerado por scripts/mundo/gerar_interiores_centro.py (T-135).', EXTRA)


MAPS = (('lareira', lareira), ('lanchonete_relogio', lanchonete_relogio), ('padaria', padaria),
        ('mercearia', mercearia), ('ferragens', ferragens))

if __name__ == '__main__':
    for name, fn in MAPS:
        d = fn()
        open('%s/data/mundo/%s.json' % (ROOT, name), 'w').write(dump(d))
        print(name, 'objetos', len(d['objetos']), 'interacoes', len(d['interacoes']))
