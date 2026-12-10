# BRF-018 — AG01 (com regras do AG04) — T-015 Ressalvas A2, A3 e A5
**Leia:** `docs/agentes/AG01_gameplay.md` e `docs/agentes/AG04_sistemas.md`; `docs/qa/qa-M1.md` (A2, A3, A5); `docs/design/combate-turnos.md`. **Regra:** respostas curtas; sem commit/push/branches; outros agentes trabalham em paralelo, não toque fora do permitido.
**Fazer:**
(A2) Fugir não pode virar emboscada logo em seguida: depois de uma fuga bem-sucedida, dê uma carência real (ex.: infectados perdem o rastro por alguns segundos ou só reabrem como encontro normal, sem agarrão). Valores em `data/combate_ato1.json` se for número de regra.
(A3) Infectados não se empilham: no turno e na aproximação, cada um ocupa um lugar distinto em volta do jogador (espaçamento mínimo entre eles), e quem está bloqueado procura outra vaga.
(A5) Na morte o protagonista cai: pose de queda simples por código (rotação/tween + escurecer), sem arte nova.
Testes para A2 e A3.
**Permitido:** `src/match/`, `src/systems/`, `data/combate_ato1.json`, `tests/`. **Proibido:** `src/ui/`, `src/core/`, arte.
**Pronto quando:** `./scripts/test.sh` passa; capturas em `/tmp/claude-0/s/096661945774/scratchpad/t015/` (fuga sem reemboscada, 3 infectados espaçados, morte caído).
**Entrega:** até 5 linhas.
