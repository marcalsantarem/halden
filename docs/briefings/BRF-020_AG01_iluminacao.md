# BRF-020 — AG01 — T-020 Iluminação legível (feedback do dono: "muito escuro, injogável")
**Leia:** `docs/agentes/AG01_gameplay.md`; `docs/gdd.md` (luz, lanterna, clima); código de luz/escuridão em `src/match/` (test_room, player, lanterna). Captura do dono no celular 2000×924: `/tmp/claude-0/s/096661945774/scratchpad/dono_escuro.png` (abra). **Regra:** respostas curtas; sem commit/push/branches.
**Objetivo:** jogo legível mantendo o clima de terror.
**Fazer:**
(1) Subir a luz ambiente: chão, paredes e silhuetas de infectados visíveis fora da lanterna (escuro, mas legível).
(2) Luz fraca em volta do protagonista: ele sempre visível.
(3) Lanterna mais longa e mais forte; investigar por que o facho aparece cortado em linhas retas na captura e corrigir se for erro.
(4) Valores de luz em arquivo de dados (ex.: `data/luz.json` ou seção no JSON existente) para ajuste fácil.
(5) Testes se houver lógica nova (leitura dos valores).
**Permitido:** `src/match/`, `data/`, `tests/`. **Proibido:** `src/ui/`, `src/core/`, arte.
**Pronto quando:** `./scripts/test.sh` passa; capturas antes/depois em 844×390 em `/tmp/claude-0/s/096661945774/scratchpad/t020/` (exploração com lanterna ligada, desligada e com infectado fora do facho).
**Entrega:** até 5 linhas.
