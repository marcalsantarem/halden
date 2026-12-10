# BRF-021 — AG07 — T-021 Sem faixas pretas no celular deitado
**Leia:** `docs/agentes/AG07_arquiteto.md`; `src/core/display.gd`; `project.godot` (stretch); `docs/gdd.md` 8 (216 px de altura). **Regra:** respostas curtas; sem commit/push/branches.
**Objetivo (pedido do dono):** em 844×390 (e telas largas em geral, ex.: 2000×924) o jogo ocupa a tela inteira, sem faixas pretas dos lados.
**Fazer:** manter 216 px de altura interna; a largura interna acompanha a proporção da tela (aumente/remova o `MAX_WIDTH` de 500 o quanto for preciso; se o limite for por motivo de jogo, diga qual largura máxima ainda cobre 21:9). Se precisar de escala não inteira, aceite-a mantendo filtro nearest. Confira que HUD e controles de toque seguem ancorados nas bordas.
**Permitido:** `src/core/`, `project.godot`, `tests/`. **Proibido:** o resto.
**Pronto quando:** `./scripts/test.sh` passa; build web; no Chromium (Playwright) 844×390, 2000×924 e 1280×720 sem faixas; capturas em `/tmp/claude-0/s/096661945774/scratchpad/t021/`.
**Entrega:** até 5 linhas.
