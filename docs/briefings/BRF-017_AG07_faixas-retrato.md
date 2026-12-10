# BRF-017 — AG07 — T-014 Faixas pretas ao girar de retrato para paisagem (QA A1)
**Leia:** `docs/agentes/AG07_arquiteto.md`; `docs/qa/qa-M1.md` (A1, captura 19); `src/core/display.gd`; contorno em `src/ui/game_ui.gd:272-273`. **Regra:** respostas curtas; sem commit/push/branches; outros agentes trabalham em paralelo, não toque fora do permitido.
**Objetivo:** abrir o jogo em retrato e depois girar para paisagem deve usar a largura toda, igual a abrir direto em paisagem.
**Fazer:** o `Display` não pode depender só de `size_changed` (no navegador nem sempre chega); confira o tamanho real da janela a cada quadro (ou equivalente barato) e recalcule. Teste automatizado da função de cálculo, se ainda não houver.
**Permitido:** `src/core/`, `tests/`. **Proibido:** o resto.
**Pronto quando:** `./scripts/test.sh` passa; build web (`./scripts/build_web.sh`) e no Chromium emulado (Playwright) abrir 390×844 e girar para 844×390 sem faixas; captura em `/tmp/claude-0/s/096661945774/scratchpad/t014/`.
**Entrega:** até 5 linhas.
