# BRF-104 — T-108 (AG07): escada dos sobrados

Leia `docs/qa/qa-M6.md` (K4): ao subir, o jogador chega a 2 células do topo da escada e desce sem querer.

- Nos sobrados (Holm, Varga, Fenwick), a chegada no andar de cima (e a de baixo, ao descer) fica longe o bastante do gatilho da escada para não disparar por engano (sugestão: 3+ células, ou exigir andar para o gatilho na direção da escada). Só dados/gerador.
- Atualizar testes de casas (chegada nunca a menos de N células do gatilho).

Em paralelo: AG01 na T-107 (`src/match/`, `data/i18n/ui_pt_BR.json`, testes novos dele). Não mexer em `src/`. Pronto: `--import` ok, `./scripts/test.sh` verde. Sem git.
