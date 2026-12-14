# BRF-095 — T-098 (AG07): interiores das casas 4–7 e da igreja, fim do Ato I

Base: decisões 44, 56, 58, 59; `docs/narrativa.md`; `data/i18n/ruas_pt_BR.json`; peças da T-095; padrão da T-097 (`scripts/mundo/gerar_casas.py`, `tests/match/test_casas.gd`).

Fazer:
- `casa_fenwick`, `casa_quill`, `casa_dunn`, `casa_strand` (com `_cima` quando sobrado), arquitetura distinta, mobília da família. Documentos restantes da T-093 (`reclamacao_agua`, `resposta_agua` etc. onde fizer sentido); itens raros (decisão 59).
- `igreja`: nave, altar, velas, cobertores, água lacrada, sacristia. Falas `igreja_porta`/`igreja_dentro` ao entrar.
- Baú da igreja: peça `bau_igreja` na sacristia e a interação `{"id": "bau_igreja", "celula", "tipo": "bau"}` (o AG02 implementa o tipo `bau` na T-101, em paralelo). Se o validador de mapa recusar o tipo desconhecido, ponha só a peça e avise.
- Fim do Ato I: uma cama/colchonete na igreja que dispara a primeira noite (falas `primeira_noite_1..3`) e o fim, usando o mecanismo que já existe (`cama`, `trilha` com destino `fim`; veja `prologue_flow.gd`/`campaign.gd`). Não mexer em código; se faltar algo, avise.
- Rodar `gerar_ruas.py` para as portas virarem `porta`. Testes no padrão da T-097, mais o percurso até o fim do Ato I.

Em paralelo: AG01 (T-100, `src/match`) e AG02 (T-101, `src/ui`, `interactions.gd`, `save_state.gd`). Não mexer em `src/`. Pronto: `--import` ok, `./scripts/test.sh` verde, captura em `docs/arte/m6/`. Sem git.
