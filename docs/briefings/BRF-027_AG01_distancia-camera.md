# BRF-027 — AG01 (com regras do AG04) — T-035 Combate começa mais longe e câmera mais afastada
**Leia:** `docs/agentes/AG01_gameplay.md` e `AG04_sistemas.md`; `docs/design/combate-simplificado.md`; `src/match/perception.gd` (TRIGGER_PX 110, JOIN_PX), `test_room.gd`, `test_room.tscn` (Camera2D), `src/systems/combat_rules.gd` (chance por distância), `data/combate_ato1.json` (alcance do revólver 200, passos dos infectados). **Regra:** respostas curtas; sem commit/push/branches. Outro agente trabalha em paralelo; não toque fora do permitido.
**Contexto (dono):** arma de fogo deve começar a atirar de mais longe; hoje o comum chega em ~2 turnos e quase não há diferença para corpo a corpo. E afastar um pouco a câmera.
**Fazer:**
(1) Turno abre a ~180 px (perto do alcance de 200), dando ~3–4 turnos de tiro antes do comum chegar. Mova TRIGGER_PX/JOIN_PX para `data/combate_ato1.json` (seção `encounter`). Confira que a faixa Longe/Médio/Perto e a chance de acerto fazem sentido nessa distância (de longe menos chance; revise base se preciso e documente a mudança no doc do combate simplificado).
(2) Câmera com zoom ~0.8 (mostra ~25% a mais), valor em `data/luz.json`? Não: crie `data/camera.json` (ou seção num JSON existente de partida) lido por `src/match/`. Confira chuva, lanterna e luz com o zoom novo.
(3) Testes: gatilho na distância nova, número de turnos até o comum chegar (≥3), leitura do zoom.
**Permitido:** `src/match/`, `src/systems/`, `data/combate_ato1.json`, `data/camera.json`, `docs/design/combate-simplificado.md`, `tests/match/`, `tests/systems/`. **Proibido:** `src/ui/`, `tests/ui/`, o resto.
**Pronto quando:** `./scripts/test.sh` passa; capturas 844×390 do início de um combate à distância nova em `/tmp/claude-0/s/096661945774/scratchpad/t035/`.
**Entrega:** até 5 linhas.
