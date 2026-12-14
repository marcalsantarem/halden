# BRF-096 — T-100 (AG01): furtividade na campanha

Base: decisões 39 (sem fôlego), 55, 56; `docs/design/combate-turnos.md`, `docs/gdd.md`; já existem `perception.gd`, `noise_emitter.gd`, `noise_ring.gd` (sala de teste). Mapa `data/mundo/ruas.json` com ~10 comuns (vagando/parados) e o marco `grupo`.

Fazer:
- Agachar (tecla e botão de toque) com andar lento e silencioso; correr faz ruído; tiro faz ruído alto (onda).
- Visão dos infectados comuns na campanha: cone pela direção que olham, alcance menor no escuro/agachado, perde de vista atrás de paredes e prédios. Ao ver ou ouvir: alerta e vai investigar; só então pode virar combate por turnos.
- Indicação discreta de que foi visto/ouvido (pode ser o ícone/anel já existente).
- Fala do Jonah ao ver o primeiro grupo: quando o jogador chega perto do marco `grupo` do mapa, `infectados_grupo_ver`; depois do grupo derrotado/contornado, `infectados_grupo_depois` (uma vez cada, salvo no save). Não edite `ruas.json`: leia o marco.
- Testes cobrindo agachar, visão/parede, ruído do tiro e as falas do grupo.

Em paralelo: AG07 (T-098: `data/mundo/`, `scripts/mundo/`, `tests/match/test_casas.gd`, `test_ruas.gd`) e AG02 (T-101: `src/ui/`, `interactions.gd`, `save_state.gd`). Não mexer nesses. Pronto: `--import` ok, `./scripts/test.sh` verde. Sem git.
