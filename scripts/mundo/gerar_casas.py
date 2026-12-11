#!/usr/bin/env python3
"""Gera os interiores das casas 1–3 das ruas (T-097; decisões 44, 56, 58; docs/narrativa.md, casas):
data/mundo/casa_aldin.json, casa_holm.json (+ casa_holm_cima.json), casa_varga.json (+ casa_varga_cima.json).

Uso (na raiz do repositório):  python3 scripts/mundo/gerar_casas.py .
Depois: python3 scripts/mundo/gerar_ruas.py . (liga as portas das ruas aos interiores que existem).
Determinístico; só usa peças do kit (peças das casas da T-095, docs/arte-kit-iso.md seção 11).
Arquitetura interna = fachada da T-096 (gerar_ruas.py):
- Aldin: casa_azul, térrea; cozinha, banheiro, quarto do casal, sala e o quarto dos meninos.
- Holm: casa_branca, sobrado; térreo (cozinha, hall da escada, sala com a poltrona, os remédios e a
  agenda; galões por toda parte) e andar de cima (banheiro, corredor, quarto, quarto de costura).
- Varga: casa_velha, sobrado barricado; entra-se pelos FUNDOS (a porta da frente está pregada e com
  móveis contra ela por dentro); térreo com o quarto da avó acamada (cama hospitalar, soro, cadeira
  de rodas) e andar de cima (banheiro, corredor, quarto do casal com a gaveta das balas, quarto).
Andar de cima = mapa próprio ("<casa>_cima"): a porta "escada" fica no pé da escada_casa (ponta +L)
e a volta no topo da escada_casa_descida (ponta -L), mesma posição nos dois andares.
Ids de interações, entradas e portas são contrato com o jogo, as ruas e os testes: não renomear.
"""
import sys

sys.dont_write_bytecode = True

sys.path.insert(0, __file__.rsplit('/', 1)[0] if '/' in __file__ else '.')
from gerar_interiores import Mapa, dump, ROOT  # noqa: E402

EXTRA = {'tarefa': 'T-097', 'fase': 'dia', 'textos': 'ruas'}


def stairs(m, x0, cima, dest, entry_dir='s'):
    """Escada ao longo de x encostada na parede do fundo (células x0..x0+5, y 0..1).
    Térreo: porta no pé (x0 + 6, 1) para o andar de cima; cima: porta no topo (x0 - 1, 2) para baixo.
    Entrada "escada" dos dois lados, 1,5 célula para a frente da porta (centro)."""
    if cima:
        m.put('escada_casa_descida_x', x0, 0)
        door = (x0 - 1, 2)  # ao lado do topo (o vão avança 4 px na célula x0 - 1)
    else:
        m.put('escada_casa_x', x0, 0)
        door = (x0 + 6, 1)
    m.door_out('escada', door, dest, 'escada')
    m.entries.append({'id': 'escada', 'celula': [door[0] + 0.5, door[1] + 2.0], 'dir': entry_dir})


# --- Aldin: casa azul térrea; casal e dois meninos, saíram correndo (porta destrancada) ---
def aldin():
    W, H, J = 14, 11, 5
    m = Mapa('casa_aldin', W, H, 'casa_azul')
    m.ground('chao_linoleo', 0, 0, 5, J)
    m.ground('chao_banheiro', 5, 0, 9, J)
    m.ground('chao_carpete_bege', 9, 0, W, J)
    m.ground('chao_assoalho', 0, J, 10, H)
    m.ground('chao_carpete_azul', 10, J, W, H)
    back = ['cozinha', 'banheiro', 'quarto_casal']
    m.room('cozinha', 0, 0, 5, J)
    m.room('banheiro', 5, 0, 4, J)
    m.room('quarto_casal', 9, 0, W - 9, J)
    m.room('sala', 0, J, 10, H - J)
    m.room('quarto_meninos', 10, J, W - 10, H - J)
    m.wall('x', 0, 0, 9, {i: 'azulejo' for i in range(9)} | {2: 'azulejo_janela'})
    m.wall('x', 0, 9, W, {11: 'janela'})
    m.wall('y', 0, 0, J, {j: 'azulejo' for j in range(J)})
    m.wall('y', 0, J, H, {8: 'janela'})
    m.divider('x', J, 0, W, back, {2: 'porta_aberta', 3: 'porta_aberta', 7: 'porta', 9: 'porta'}, (2, 3, 7, 9))
    m.cut('y', 5, 0, J, 'meia')
    m.cut('y', 9, 0, J, 'meia')
    m.cut('y', 10, J, H, 'meia', (9,))
    m.cut('x', H, 0, W, 'rodape', (6,))
    m.cut('y', W, 0, H, 'rodape')
    m.corner(W, H)
    # cozinha: geladeira com os desenhos dos meninos
    m.put('geladeira_desenhos_x', 0, 0)
    m.put('armario_cozinha_x', 1, 0)
    m.put('armario_parede_x', 1, 0)
    m.put('pia_casa_x', 2, 0)
    m.put('fogao_casa_x', 3, 0)
    m.put('armario_cozinha_x', 4, 0)
    m.put('armario_parede_x', 4, 0)
    m.put('mesa_jantar', 1, 2)
    m.put('decal_papeis', 3, 3)
    # banheiro
    m.put('banheira_x', 5, 0)
    m.put('pia_banheiro_x', 7, 0)
    m.put('espelho_x', 7, 0)
    m.put('vaso_x', 8, 0)
    m.put('toalha_x', 8, 0)
    # quarto do casal: guarda-roupa aberto, roupas no chão (saíram às pressas)
    m.put('criado_mudo_abajur_x', 9, 0)
    m.put('cama_casal_b_x', 10, 0)
    m.put('criado_mudo_abajur_x', 13, 0)
    m.put('guarda_roupa_aberto_x', 12, 3)
    m.put('decal_roupas', 10, 3)
    # sala
    m.put('sofa_y', 0, 6)
    m.put('cortina_casa_y', 0, 8)
    m.put('abajur_pe', 0, 9)
    m.put('decal_tapete', 2, 6)
    m.put('mesa_centro_y', 2, 7)
    m.put('rack_tv_x', 4, J)
    m.put('quadros_familia_x', 8, J, fora_de=back)
    m.put('decal_brinquedos_quarto', 6, 8)
    m.put('decal_papeis', 8, 9)
    # quarto dos meninos: beliche, pôster de foguete, escrivaninha, baú e tapete de ruas
    m.put('escrivaninha_x', 10, J)
    m.put('poster_foguete_x', 11, J, fora_de=back)
    m.put('beliche_meninos_y', 12, J)
    m.put('decal_tapete_estrada', 10, 8)
    m.put('bau_brinquedos_x', 13, 9)
    m.put('decal_brinquedos_quarto', 11, 9)
    m.lights.append({'tipo': 'lampada', 'celula': [5, 8]})
    m.entries.append({'id': 'porta', 'celula': [6.5, H - 2.5], 'dir': 'n', 'fala': 'casa_aberta'})
    m.door_out('saida', (6, H - 1), 'ruas', 'casa_aldin')
    return m.data('Casa dos Aldin por dentro (T-097; decisões 44 e 56): casa azul térrea; cozinha com os desenhos '
                  'na geladeira, banheiro, quarto do casal com o guarda-roupa aberto, sala e o quarto dos meninos '
                  '(beliche, pôster, escrivaninha, baú e brinquedos). Porta destrancada: saíram correndo. '
                  'Gerado por scripts/mundo/gerar_casas.py (T-097).', EXTRA)


# --- Holm: sobrado branco; Sr. Edgar Holm, viúvo, ficou; remédios, agenda e galões de água fervida ---
def holm():
    W, H, J = 13, 11, 5
    m = Mapa('casa_holm', W, H, 'casa_branca')
    m.ground('chao_hidraulico', 0, 0, 6, J)
    m.ground('chao_assoalho', 6, 0, W, J)
    m.ground('chao_assoalho', 0, J, W, H)
    back = ['cozinha', 'hall']
    m.room('cozinha', 0, 0, 6, J)
    m.room('hall', 6, 0, W - 6, J)
    m.room('sala', 0, J, W, H - J)
    m.wall('x', 0, 0, 6, {i: 'azulejo' for i in range(6)} | {3: 'azulejo_janela'})
    m.wall('x', 0, 6, W, {12: 'janela'})
    m.wall('y', 0, 0, J, {j: 'azulejo' for j in range(J)})
    m.wall('y', 0, J, H, {8: 'janela'})
    m.divider('x', J, 0, W, back, {2: 'porta_aberta', 9: 'porta_aberta', 10: 'porta_aberta'}, (2, 9, 10))
    m.cut('y', 6, 0, J, 'meia', (3,))
    m.cut('x', H, 0, W, 'rodape', (4,))
    m.cut('y', W, 0, H, 'rodape')
    m.corner(W, H)
    # cozinha: panelão de água fervendo, galões enfileirados
    m.put('armario_cozinha_x', 0, 0)
    m.put('armario_parede_x', 0, 0)
    m.put('pia_casa_x', 1, 0)
    m.put('armario_cozinha_x', 2, 0)
    m.put('armario_parede_x', 2, 0)
    m.put('fogao_casa_panela_x', 4, 0)
    m.put('geladeira_casa_x', 5, 0)
    m.put('galoes_fileira_y', 0, 2)
    m.put('mesa_jantar_toalha', 3, 2)
    # hall da escada
    stairs(m, 6, False, 'casa_holm_cima')
    m.put('vaso_planta', 7, 3)
    # sala: poltrona com manta junto da janela, mesinha dos remédios com a agenda, TV, estante
    m.put('abajur_pe', 0, 6)
    m.put('poltrona_manta_y', 0, 7)
    m.put('cortina_casa_y', 0, 8)
    m.put('mesinha_remedios', 1, 8)
    m.put('decal_tapete_oval', 2, 7)
    m.put('rack_tv_x', 4, J)
    m.put('quadros_familia_x', 6, J, fora_de=back)
    m.put('quadros_familia_x', 7, J, fora_de=back)
    m.put('estante_livros_x', 11, J)
    m.put('sofa_c_x', 7, 7)
    m.put('galoes_fileira_x', 9, 9)
    m.put('decal_papeis', 6, 9)
    m.lights.append({'tipo': 'lampada', 'celula': [5, 8]})
    m.it('agenda_holm', (1, 8), 'documento', documento='agenda_holm')
    m.it('galoes_cozinha', (0, 3), 'fala', fala='agua_galoes')
    m.entries.append({'id': 'porta', 'celula': [4.5, H - 2.5], 'dir': 'n', 'fala': 'casa_silencio'})
    m.door_out('saida', (4, H - 1), 'ruas', 'casa_holm')
    return m.data('Casa do Sr. Holm por dentro, térreo (T-097; decisões 44 e 56): sobrado branco; cozinha com o '
                  'panelão de água fervida e galões enfileirados, hall com a escada, sala com a poltrona da manta, '
                  'a mesinha dos remédios com a agenda, TV, estante e mais galões. '
                  'Gerado por scripts/mundo/gerar_casas.py (T-097).', EXTRA)


def holm_cima():
    W, H, J = 13, 11, 5
    m = Mapa('casa_holm_cima', W, H, 'casa_branca')
    m.ground('chao_hidraulico', 0, 0, 4, J)
    m.ground('chao_assoalho', 4, 0, W, J)
    m.ground('chao_carpete_bege', 0, J, 7, H)
    m.ground('chao_assoalho', 7, J, W, H)
    back = ['banheiro', 'corredor']
    m.room('banheiro', 0, 0, 4, J)
    m.room('corredor', 4, 0, W - 4, J)
    m.room('quarto', 0, J, 7, H - J)
    m.room('quarto_costura', 7, J, W - 7, H - J)
    m.wall('x', 0, 0, 4, {i: 'azulejo' for i in range(4)} | {2: 'azulejo_janela'})
    m.wall('x', 0, 4, W, {12: 'janela'})
    m.wall('y', 0, 0, J, {j: 'azulejo' for j in range(J)})
    m.wall('y', 0, J, H, {8: 'janela'})
    m.divider('x', J, 0, W, back, {6: 'porta', 10: 'porta_aberta'}, (6, 10))
    m.cut('y', 4, 0, J, 'meia', (3,))
    m.cut('y', 7, J, H, 'meia')
    m.cut('x', H, 0, W, 'rodape')
    m.cut('y', W, 0, H, 'rodape')
    m.corner(W, H)
    stairs(m, 6, True, 'casa_holm')
    m.put('vaso_planta', 12, 3)
    # banheiro
    m.put('banheira_x', 0, 0)
    m.put('pia_banheiro_x', 2, 0)
    m.put('espelho_x', 2, 0)
    m.put('vaso_x', 3, 0)
    m.put('toalha_x', 3, 0)
    # quarto: cama de casal arrumada só de um lado, retratos, guarda-roupa
    m.put('criado_mudo_abajur_x', 0, 6)
    m.put('cama_casal_b_x', 1, 6)
    m.put('cortina_casa_y', 0, 8)
    m.put('quadros_familia_x', 2, J, fora_de=back)
    m.put('guarda_roupa_x', 4, J)
    m.put('cadeira', 5, 9)
    # quarto de costura (era da esposa): poltrona, cômoda, caixas
    m.put('poltrona_casa_x', 8, J)
    m.put('comoda_y', 12, 6)
    m.put('caixas_pilha', 8, 9)
    m.put('caixa_papelao', 11, 9)
    m.put('decal_papeis', 9, 7)
    m.put('decal_tapete_oval', 2, 9)
    m.put('decal_sujeira', 8, 2)
    return m.data('Casa do Sr. Holm, andar de cima (T-097): banheiro, corredor com o vão da escada, o quarto dele '
                  '(cama de casal, retratos, guarda-roupa) e o quarto de costura da esposa. '
                  'Gerado por scripts/mundo/gerar_casas.py (T-097).', EXTRA)


# --- Varga: sobrado velho barricado; pai, mãe e a avó acamada ficaram; entra-se pelos fundos ---
def varga():
    W, H, J = 14, 11, 5
    m = Mapa('casa_varga', W, H, 'casa_velha')
    m.ground('chao_hidraulico', 0, 0, 7, J)
    m.ground('chao_assoalho_escuro', 7, 0, W, J)
    m.ground('chao_assoalho_escuro', 0, J, 9, H)
    m.ground('chao_carpete_bege', 9, J, W, H)
    back = ['cozinha', 'hall']
    m.room('cozinha', 0, 0, 7, J)
    m.room('hall', 7, 0, W - 7, J)
    m.room('sala', 0, J, 9, H - J)
    m.room('quarto_avo', 9, J, W - 9, H - J)
    m.wall('x', 0, 0, 7, {i: 'azulejo' for i in range(7)} | {1: 'tabuas', 4: 'azulejo_porta'})
    m.wall('x', 0, 7, W, {13: 'tabuas'})
    m.wall('y', 0, 0, J, {j: 'azulejo' for j in range(J)})
    m.wall('y', 0, J, H, {7: 'tabuas', 9: 'tabuas'})
    m.divider('x', J, 0, W, back, {3: 'porta_aberta', 8: 'porta_aberta'}, (3, 8))
    m.cut('y', 7, 0, J, 'meia', (3,))
    m.cut('y', 9, J, H, 'meia', (9,))
    m.cut('x', H, 0, W, 'rodape', (3,))  # porta da frente pregada, com a barricada por dentro
    m.cut('y', W, 0, H, 'rodape')
    m.corner(W, H)
    # cozinha (porta dos fundos em x = 4)
    m.put('armario_cozinha_x', 0, 0)
    m.put('pia_casa_x', 1, 0)
    m.put('fogao_casa_x', 2, 0)
    m.put('armario_cozinha_x', 5, 0)
    m.put('armario_parede_x', 5, 0)
    m.put('geladeira_casa_x', 6, 0)
    m.put('mesa_jantar', 0, 2)
    m.put('decal_sujeira', 4, 3)
    # hall da escada
    stairs(m, 7, False, 'casa_varga_cima')
    m.put('lampiao', 8, 3)
    # sala: barricada contra a porta da frente, tábuas nas janelas, colchão e cobertores no chão
    m.put('barricada_x', 3, H - 1)
    m.put('caixas_pilha', 2, H - 1)
    m.put('caixa_papelao', 5, H - 1)
    m.put('sofa_c_y', 0, J)
    m.put('cadeira', 4, 7)
    m.put('colchao_chao_x', 5, 7)
    m.put('decal_cobertores', 1, 8)
    m.put('decal_papeis', 3, 6)
    # quarto da avó: cama hospitalar, soro, remédios, cadeira de rodas vazia
    m.put('mesinha_remedios', 9, J)
    m.put('cama_hospitalar_x', 10, J)
    m.put('suporte_soro', 13, J)
    m.put('cadeira_rodas_x', 12, 8)
    m.put('decal_lencol', 10, 8)
    m.lights.append({'tipo': 'lampada', 'celula': [5, 6]})
    m.it('barricada_varga', (3, H - 1), 'fala', fala='casa_barricada')
    m.entries.append({'id': 'porta', 'celula': [4.5, 2.5], 'dir': 's', 'fala': 'casa_silencio'})
    m.door_out('saida', (4, 0), 'ruas', 'casa_varga')
    return m.data('Casa dos Varga por dentro, térreo (T-097; decisões 44 e 56): sobrado velho barricado; entra-se '
                  'pela porta dos fundos (cozinha); sala com a barricada contra a porta da frente, tábuas nas '
                  'janelas, colchão e cobertores no chão; quarto da avó acamada (cama hospitalar, soro, cadeira de '
                  'rodas vazia); hall com a escada. Gerado por scripts/mundo/gerar_casas.py (T-097).', EXTRA)


def varga_cima():
    W, H, J = 14, 11, 5
    m = Mapa('casa_varga_cima', W, H, 'casa_velha')
    m.ground('chao_hidraulico', 0, 0, 5, J)
    m.ground('chao_assoalho_escuro', 5, 0, W, J)
    m.ground('chao_assoalho_escuro', 0, J, W, H)
    back = ['banheiro', 'corredor']
    m.room('banheiro', 0, 0, 5, J)
    m.room('corredor', 5, 0, W - 5, J)
    m.room('quarto_casal', 0, J, 8, H - J)
    m.room('quarto', 8, J, W - 8, H - J)
    m.wall('x', 0, 0, 5, {i: 'azulejo' for i in range(5)})
    m.wall('x', 0, 5, W, {13: 'tabuas'})
    m.wall('y', 0, 0, J, {j: 'azulejo' for j in range(J)})
    m.wall('y', 0, J, H, {8: 'tabuas'})
    m.divider('x', J, 0, W, back, {6: 'porta_aberta', 9: 'porta'}, (6, 9))
    m.cut('y', 5, 0, J, 'meia', (3,))
    m.cut('y', 8, J, H, 'meia')
    m.cut('x', H, 0, W, 'rodape')
    m.cut('y', W, 0, H, 'rodape')
    m.corner(W, H)
    stairs(m, 7, True, 'casa_varga')
    # banheiro
    m.put('banheira_x', 0, 0)
    m.put('pia_banheiro_x', 3, 0)
    m.put('espelho_quebrado_x', 3, 0)
    m.put('vaso_x', 4, 0)
    m.put('decal_cacos', 3, 2)
    # quarto do casal: a gaveta do criado-mudo com umas balas
    m.put('criado_mudo_abajur_x', 0, 6)
    m.put('cama_casal_b_x', 1, 6)
    m.put('criado_mudo_abajur_x', 4, 6)
    m.put('guarda_roupa_aberto_x', 6, 8)
    m.put('decal_roupas', 4, 8)
    m.put('caixas_pilha', 0, 10)
    # quarto (era da avó, antes da cama hospitalar descer): cama, cômoda, caixas
    m.put('quadros_familia_x', 10, J, fora_de=back)
    m.put('cama_solteiro_b_x', 11, J)
    m.put('comoda_y', 13, 7)
    m.put('caixa_papelao', 9, 9)
    m.put('decal_sujeira', 11, 8)
    m.it('gaveta_varga', (4, 6), 'item', item='balas', balas=3, fala='carro_policia_balas')
    return m.data('Casa dos Varga, andar de cima (T-097): banheiro com o espelho quebrado, corredor com o vão da '
                  'escada, quarto do casal (guarda-roupa aberto; três balas na gaveta do criado-mudo) e o antigo '
                  'quarto da avó. Gerado por scripts/mundo/gerar_casas.py (T-097).', EXTRA)


MAPAS = (('casa_aldin', aldin), ('casa_holm', holm), ('casa_holm_cima', holm_cima), ('casa_varga', varga),
         ('casa_varga_cima', varga_cima))

if __name__ == '__main__':
    for name, fn in MAPAS:
        d = fn()
        open('%s/data/mundo/%s.json' % (ROOT, name), 'w').write(dump(d))
        print(name, 'objetos', len(d['objetos']), 'interacoes', len(d['interacoes']))
