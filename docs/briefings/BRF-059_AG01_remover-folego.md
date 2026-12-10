# BRF-059 — AG01 — T-068 Remover a mecânica de fôlego
**Leia:** `docs/agentes/AG01_gameplay.md`; decisão 39; `docs/gdd.md` (4.1, 116, 222, 270). **Regra:** respostas curtas; sem commit/push/branches/`git add`/`git rm`.
**Decisão do dono:** o fôlego sai do jogo. Correr não cansa (continua fazendo barulho); empurrar, recuar e fugir não custam nada (fugir exige só ninguém a Perto); o HUD perde os tracinhos; nada de "cansado".
**Fazer:** remover fôlego/stamina/cansado de `src/match/player.gd`, `turn_controller.gd`, `save_state.gd`, `debug_hud.gd`, `src/systems/combat_rules.gd`, `src/systems/sim/combat_sim.gd`, `src/ui/hud_view.gd`, `simple_combat.gd`, `data/combate_ato1.json`, `data/i18n/ui_pt_BR.json` e os testes afetados (ajustar, sem desligar teste). Save antigo com campo de fôlego deve carregar sem erro. Atualizar `docs/gdd.md` (4.1, empurrão, pé de cabra, tabela do deslizamento, HUD) e `docs/design/combate-simplificado.md`. Não mexer em briefings e QA antigos.
**Pronto quando:** `grep -rniI "stamina\|fôlego\|folego\|cansad" src data tests` sem sobras; `./scripts/test.sh` passa; sala de teste e CAMPANHA abrem sem erro.
**Entrega:** até 5 linhas.
