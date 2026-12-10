# BRF-044 — AG02 — T-044 HUD sem arma
**Leia:** `docs/agentes/AG02_ui.md`; decisão 28 (Ato I começa sem arma). **Regra:** respostas curtas; sem commit/push/branches.
**Problema:** sem arma equipada, `src/ui/hud_view.gd:171` cai no ícone da faca.
**Fazer:** sem arma, mostrar ícone vazio ou o texto "SEM ARMA" (i18n), sem contador de munição; vale no 2D e no iso; testes.
**Permitido:** `src/ui/`, `tests/ui/`, `data/i18n/`.
**Pronto quando:** `./scripts/test.sh` passa; captura 844×390 do HUD sem arma e com pistola em `/tmp/claude-0/s/096661945774/scratchpad/t044/`.
**Entrega:** até 5 linhas.
