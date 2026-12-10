# BRF-054 — AG01 — T-056 Ligar as animações iso no jogo
**Leia:** `docs/agentes/AG01_gameplay.md`; decisões 32–35; `docs/arte.md` (seção 4: animações, quadros, tempos, "1×" = toca uma vez); `assets/sprites/iso/*_48x48.json` (tags `<anim>_<dir>`); `src/match/sprite_sheet.gd`, `src/match/iso/iso_actor_view.gd`, `player.gd`, `infected.gd`, `turn_controller.gd` (`actor_started`, `action_resolved(info)`). **Regra:** respostas curtas; sem commit/push/branches.
**Fazer:** tocar as animações certas na SALA DE TESTE e na CAMPANHA:
- Protagonista: `run` ao correr; `aim` ao mirar; `shoot` ao atirar; `reload` ao recarregar; `melee` no golpe (pé de cabra/faca); `push` no empurrão; `use` ao curar/interagir; `hit` ao levar dano; `death` ao cair (no lugar do tombo atual).
- Infectado: `alert` ao perceber o jogador; `attack` no bote; `grab` enquanto agarra; `hit` ao levar dano; `stun` quando empurrado/atordoado; `death` ao cair.
- Animações "1×" param no último quadro e voltam ao estado base (idle/walk/aim); `death` fica no último quadro. A direção segue a regra atual (8 direções, espelho). No turno, a resolução da ação espera a animação curta quando fizer sentido, sem travar o turno.
- Testes.
**Permitido:** `src/match/`, `tests/match/`. **Proibido:** `assets/`, `scripts/art/`, `src/ui/` (se precisar, descreva no relatório).
**Pronto quando:** `./scripts/test.sh` passa; capturas 844×390 (tiro, golpe, agarrão, morte) em `/tmp/claude-0/s/096661945774/scratchpad/t056/`.
**Entrega:** até 5 linhas.
