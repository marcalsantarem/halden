# BRF-016 — AG01 — T-019 Protagonista e infectado nas 3 direções
**Leia:** `docs/agentes/AG01_gameplay.md`; `src/match/sprite_sheet.gd`, `player.gd` (`update_animation`), `infected.gd` (`update_animation`); `assets/sprites/*_32x48.json` (tags novas). **Regra:** respostas curtas; sem commit/push/branches.
**Objetivo:** as exportações do dono agora têm 6 tags: `idle_down`, `walk_down`, `idle_up`, `walk_up`, `idle_side`, `walk_side` (perfil **direito**). Os dois personagens devem virar para a direção em que andam/olham.
**Fazer:**
(1) `sprite_sheet.gd` carrega todas as tags do JSON (não só a frente), mantendo os tempos por quadro.
(2) Direção = vetor de movimento; parado, mantém a última direção. Protagonista: quando estiver mirando (exploração ou turno), a mira manda na direção. Infectado: quando estiver perseguindo/em turno, olha para o protagonista.
(3) Escolha: |x| > |y| → `side` (esquerda = `flip_h`); senão `up`/`down`. Use uma pequena histerese para não piscar entre direções na diagonal.
(4) Corrija os comentários "só existe a direção baixo".
(5) Testes: função pura de direção (vetor → tag + flip, histerese) e carga das 6 tags.
**Permitido:** `src/match/` e `tests/`. **Proibido:** `assets/`, `art-source/`, `scripts/art/`, `src/ui/`, `src/systems/`.
**Pronto quando:** `./scripts/test.sh` passa; capturas em `/tmp/claude-0/s/096661945774/scratchpad/t019/` mostrando os dois personagens de costas, de lado (esq. e dir.) e de frente.
**Entrega:** até 5 linhas.
