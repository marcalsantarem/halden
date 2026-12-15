# BRF-131 — T-135 (AG07): interiores do centro (M9)

Decisões 72–75. Base: arte da T-133 (`docs/arte-kit-iso.md` seção 12, prévias `docs/arte/m9/`), textos `data/i18n/centro_pt_BR.json` e `docs/narrativa.md`, padrão de `scripts/mundo/gerar_interiores.py`/`gerar_casas.py`.

Fazer:
- Interiores `data/mundo/{lareira,lanchonete_relogio,padaria,mercearia,ferragens}.json` (gerador determinístico), com as falas `*_dentro` e os 5 documentos da T-131 que ficam dentro (`bilhete_cozinha`, `caderno_lanchonete`, `diario_padaria`, `caderno_ferragens`, `aviso_delegacia`). Rodar `gerar_centro.py` para as portas virarem portas.
- **Lareira:** cozinha com a faca na parede: interação `{"tipo": "item", "item": "faca", ...}` com fala `faca_achada`, peça `faca_parede` (vira `faca_parede_vazia` ao pegar, se o sistema já suportar troca; senão, avise). É o único item novo do centro.
- **Ferragens:** escritório com o rádio: interação de id `radio_ferragens`, fala `radio_achado+radio_delegacia` (ou como couber) — o AG01 liga o fim do M9 a esse id (T-137).
- **Porta da delegacia** no `gerar_centro.py`: usar a fala `delegacia_trancada` (o AG01 cria a chave na T-137).
- Trocar no `PECAS` do `gerar_centro.py` todas as peças provisórias pela arte nova (relógio, ônibus, ponto, placas, calçamentos, fachadas, letreiros, toldos, semáforo, bancas, chafariz).
- **Letreiro da lanchonete apagado** (decisão 75): ajustar só essa peça em `scripts/art/iso/gerar_cenario_iso.py` (sem âmbar aceso) e regenerar.
- Infectados dentro: no máximo 1 ou 2 no total, para não passar de ~15 + poucos.
- Testes dos interiores; atualizar total de documentos. Capturas em `docs/arte/m9/`.

Em paralelo: AG01 na T-137 (`src/match/`, `data/combate*`, `data/i18n/centro_*.json`). Pronto: `--import` ok, `./scripts/test.sh` verde. Sem git.
