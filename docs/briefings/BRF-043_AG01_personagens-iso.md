# BRF-043 — AG01 — T-048 Personagens, controle, lanterna e combate no isométrico
**Leia:** `docs/agentes/AG01_gameplay.md`; decisão 30; entregas da T-045 (`src/match/iso/`, pontos de extensão) e da T-046 (`assets/sprites/iso/`, tags em 8 direções, espelho de sw/w/nw). **Regra:** respostas curtas; sem commit/push/branches. Outros agentes trabalham em paralelo; não toque fora do permitido. Se precisar de algo fora, descreva no relatório.
**Fazer (só no modo iso; o 2D não muda):**
(1) Jogador e infectados usam os sprites iso em 8 direções (com espelho), escolhendo a direção pelo movimento/olhar projetado na tela, com histerese.
(2) Controle: WASD/joystick em relação à **tela** (cima = cima na tela) convertido para o mundo; mira por mouse/toque projetada.
(3) Lanterna sai da mão em cada direção iso (offsets por direção em `data/luz.json`, seção nova `origem_lanterna_iso`).
(4) Combate no iso: anéis de distância, mira, fantasma e marcas (`turn_overlay.gd` e o que for de `src/match/`) projetados (anéis viram elipses); vagas em volta do jogador e enquadramento da câmera funcionando.
(5) Testes.
**Permitido:** `src/match/` (sem quebrar o 2D), `data/luz.json`, `tests/match/`. **Proibido:** `src/ui/` (se a UI desenhar algo em coordenada de mundo que precise projetar, descreva no relatório), `assets/`, `project.godot`.
**Pronto quando:** `./scripts/test.sh` passa; capturas 844×390 do iso (andando nas 8 direções, lanterna, um turno de combate) em `/tmp/claude-0/s/096661945774/scratchpad/t048/`.
**Entrega:** até 5 linhas.
