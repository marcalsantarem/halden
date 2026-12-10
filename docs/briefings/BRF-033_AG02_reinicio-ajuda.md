# BRF-033 — AG02 — T-039 Erro ao reiniciar e T-040 (parte UI) linha de ajuda
**Leia:** `docs/agentes/AG02_ui.md`; `docs/qa/qa-M1.md` (seção Validação final: F1, F2) e capturas em `docs/qa/m1/final/`. **Regra:** respostas curtas; sem commit/push/branches. Outros agentes trabalham em paralelo; não toque fora do permitido. Se precisar de algo fora, descreva no relatório.
**T-039:** Enter para reiniciar após a morte gera `!is_inside_tree` no console (`src/ui/game_ui.gd:519-521`). Corrigir (ex.: `set_input_as_handled` antes, `call_deferred`, checar `is_inside_tree()`).
**T-040 (UI):** a linha de ajuda no rodapé cobre o sprite do infectado; mova para não cobrir (mais baixa/menor, ou esconda depois de algumas rodadas, ou só na 1ª luta).
**Permitido:** `src/ui/`, `tests/ui/`, `data/i18n/`. **Proibido:** o resto.
**Pronto quando:** `./scripts/test.sh` passa; teste para o F1.
**Entrega:** até 3 linhas.
