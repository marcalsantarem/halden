#!/usr/bin/env python3
"""Gera o interior da Igreja da Colina (T-098; decisões 44, 56, 58; roteiro 7.5; docs/narrativa.md):
data/mundo/igreja.json — abrigo do fim do Ato I.

Uso (na raiz do repositório):  python3 scripts/mundo/gerar_igreja.py .
Depois: python3 scripts/mundo/gerar_ruas.py . (liga a porta da igreja nas ruas ao interior).
Determinístico; só usa peças do kit (igreja da T-095, docs/arte-kit-iso.md seção 11). Montagem da
prévia do AG08 (scripts/art/iso/gerar_cenario_iso.py, scene_int_igreja), com o baú fora do vão.
- Nave com os bancos (corredor central com a passadeira), presbitério no estrado com o altar, as velas,
  a cruz e o púlpito; pia batismal na entrada; no canto direito, quem dormiu ali: colchonetes,
  cobertores, água lacrada e caixas de doação; sacristia nos fundos à direita (armário, mesa e o baú).
- Ao entrar: falas igreja_ver + igreja_porta + igreja_dentro (T-117).
- Baú: interação {"id": "bau_igreja", "tipo": "bau"} (o tipo é da T-101, AG02) sobre a peça bau_igreja.
- Fim do Ato I: o colchonete do jogador é uma "trilha" com "destino": "fim" (mecanismo da T-062/T-072:
  falas primeira_noite_1..3, escurece, CONTINUA..., apaga o save e volta ao menu). Não é "cama": a
  cama só funciona de noite e acorda de dia (prólogo); o mapa é de fim de tarde ("fase": "dia").
Ids de interações, entradas e portas são contrato com o jogo, as ruas e os testes: não renomear.
"""
import sys

sys.dont_write_bytecode = True

sys.path.insert(0, __file__.rsplit('/', 1)[0] if '/' in __file__ else '.')
from gerar_interiores import Mapa, dump, ROOT  # noqa: E402

EXTRA = {'tarefa': 'T-098', 'fase': 'dia', 'textos': 'ruas'}
FIM_ATO_1 = 'primeira_noite_1+primeira_noite_2+primeira_noite_3'


def igreja():
    W, H, SX, SJ = 17, 20, 12, 6  # sacristia: x SX..W, y 0..SJ
    m = Mapa('igreja', W, H, 'igreja')
    m.ground(['chao_igreja', 'chao_igreja', 'chao_igreja_b'], 0, 0, W, H, 1460)
    m.ground('chao_assoalho_escuro', SX, 0, W, SJ)
    m.ground('chao_igreja_tapete_y', 6, 4, 7, H)
    m.room('sacristia', SX, 0, W - SX, SJ)
    m.room('presbiterio', 0, 0, SX, 4)
    m.room('nave', 0, 4, SX, H - 4)
    m.room('lateral', SX, SJ, W - SX, H - SJ)
    m.wall('x', 0, 0, W, {1: 'janela', 3: 'coluna', 9: 'coluna', 11: 'janela', 14: 'janela'})
    m.wall('y', 0, 0, H, {2: 'coluna', 4: 'janela', 6: 'coluna', 8: 'janela_quebrada', 10: 'coluna', 12: 'janela',
                          14: 'coluna', 16: 'tabuas', 18: 'via_sacra'})
    m.cut('y', SX, 0, SJ, 'meia', (3,))
    m.cut('x', SJ, SX, W, 'meia')
    m.cut('x', H, 0, W, 'rodape', (6,))
    m.cut('y', W, 0, H, 'rodape')
    m.corner(W, H)
    # presbitério: estrado, altar com as velas, cruz, castiçais e púlpito
    for i in range(2, 11):
        for j in (0, 1, 2):
            if not (4 <= i < 9 and j == 0):
                m.put('estrado', i, j)
    m.put('altar_x', 5, 0)
    m.put('velas_altar_x', 5, 0)
    m.put('cruz_parede_x', 6, 0)
    m.put('castical', 2, 1)
    m.put('castical', 10, 1)
    m.put('pulpito_y', 9, 3)
    m.put('velas_chao', 1, 4)
    m.put('velas_chao', 11, 4)
    m.put('decal_cera', 1, 3)
    # nave: bancos dos dois lados do corredor; alguns com cobertor (gente dormiu neles)
    for j in (5, 7, 9, 11, 13, 15):
        m.put('banco_igreja_cobertor_x' if j in (7, 13) else 'banco_igreja_x', 2, j)
        m.put('banco_igreja_cobertor_x' if j == 9 else 'banco_igreja_x', 7, j)
    m.put('pia_batismal', 2, 18)
    m.put('castical', 4, 18)
    m.put('decal_sujeira', 6, 17)
    # lateral direita: colchonetes, cobertores, água lacrada, doações
    m.put('colchonete_y', 13, 8)
    m.put('colchonete_b_y', 15, 12)
    m.put('colchonete_y', 13, 12)
    m.put('decal_cobertores', 14, 15)
    m.put('garrafas_lacradas', 16, 7)
    m.put('garrafas_lacradas', 16, 9)
    m.put('garrafas_lacradas', 16, 10)
    m.put('caixas_doacao', 16, 13)
    m.put('caixas_doacao', 16, 18)
    m.put('velas_chao', 12, 10)
    # sacristia: armário de vestes, mesa, lampião e o baú
    m.put('armario_sacristia_x', 13, 0)
    m.put('mesa_sacristia_x', 15, 0)
    m.put('bau_igreja_x', 14, 4)
    m.put('lampiao', 16, 3)
    m.lights.append({'tipo': 'lampada', 'celula': [6, 2]})
    m.lights.append({'tipo': 'lampada', 'celula': [6, 12]})
    m.lights.append({'tipo': 'lampada', 'celula': [14, 10]})
    m.it('bau_igreja', (14, 4), 'bau')
    # T-104 (decisão 61): munição e o kit na sacristia; salvar à mão diante do altar (tipo da T-105)
    m.it('armario_sacristia', (13, 0), 'item', item='kit', fala='kit_sacristia')
    m.it('mesa_sacristia', (15, 0), 'item', item='balas', balas=4, fala='carro_policia_balas')
    m.it('salvar_igreja', (6, 1), 'salvar')
    m.it('dormir_igreja', (13, 8), 'trilha', fala=FIM_ATO_1, destino='fim')
    m.entries.append({'id': 'porta', 'celula': [6.5, H - 2.5], 'dir': 'n', 'fala': 'igreja_ver+igreja_porta+igreja_dentro'})
    m.door_out('saida', (6, H - 1), 'ruas', 'igreja')
    return m.data('Igreja da Colina por dentro (T-098; decisões 44, 56 e 58; roteiro 7.5): nave com os bancos e a '
                  'passadeira, presbitério com o altar, as velas acesas, a cruz e o púlpito; pia batismal na '
                  'entrada; no canto, colchonetes, cobertores, água lacrada e doações (gente dormiu aqui e foi '
                  'embora); sacristia com o armário, a mesa e o baú (T-101). O colchonete do canto é o fim do '
                  'Ato I (primeira noite). Gerado por scripts/mundo/gerar_igreja.py (T-098).', EXTRA)


MAPAS = (('igreja', igreja),)

if __name__ == '__main__':
    for name, fn in MAPAS:
        d = fn()
        open('%s/data/mundo/%s.json' % (ROOT, name), 'w').write(dump(d))
        print(name, 'objetos', len(d['objetos']), 'interacoes', len(d['interacoes']))
