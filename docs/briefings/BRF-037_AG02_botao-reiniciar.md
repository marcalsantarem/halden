# BRF-037 — AG02 — T-041 Botão de reiniciar a sala no lugar do MODO (pedido do dono)
**Leia:** `docs/agentes/AG02_ui.md`; botão MODO e rótulo "COMBATE: NOVO/ATUAL" em `src/ui/` (`simple_combat.gd`, `game_ui.gd`, `touch_controls.gd`); `room.restart()`. **Regra:** respostas curtas; sem commit/push/branches.
**Fazer:** trocar o botão MODO por um botão **REINICIAR** (mesmo lugar, toque e clique) que chama `room.restart()` (recomeça a sala do zero). Funciona fora e dentro da luta. Remover o rótulo "COMBATE: NOVO/ATUAL" da tela. O combate simplificado continua acessível só pela tecla F3 (não remover o modo). Texto em `data/i18n/`. Ajustar os testes do botão MODO.
**Permitido:** `src/ui/`, `tests/ui/`, `data/i18n/`. **Proibido:** o resto.
**Pronto quando:** `./scripts/test.sh` passa; captura 844×390 em `/tmp/claude-0/s/096661945774/scratchpad/t041/`.
**Entrega:** até 3 linhas.
