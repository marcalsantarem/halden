# BRF-052 — AG07 — T-052 Cena CAMPANHA: estrada, lanchonete e motel
**Leia:** `docs/agentes/AG07_arquiteto.md`; decisões 32, 33, 34; `docs/roteiro.md` (prólogo); `docs/arte-kit-iso.md` e `assets/tiles/iso/kit_iso.json` (T-051); `docs/tecnico.md` (Cenas); a sala de teste (`src/core/sala_teste.tscn`, `src/match/test_room.*`, `src/match/iso/`). **Regra:** respostas curtas; sem commit/push/branches.
**Fazer:**
(1) `src/core/campanha.tscn`: o mundo do prólogo montado **por dados** (`data/mundo/prologo.json`: células de chão, paredes por borda, portas, objetos do kit), com estrada, estacionamento, lanchonete e motel (interiores acessíveis), usando os tiles de `assets/tiles/iso/` (troca automática quando o dono exportar por cima).
(2) Jogador iso com lanterna, chuva, luz (lâmpadas/postes), colisão com paredes e objetos, ordem por profundidade, parede da frente semitransparente, câmera. GameUi com MENU funcionando. Sem combate nem infectados por enquanto (é para testar mundo e arte).
(3) Reaproveitar o código da sala de teste sem duplicar (extraia o comum se preciso), sem mudar o comportamento da SALA DE TESTE.
(4) O botão CAMPANHA do menu passa a abrir a cena (já aponta para ela). Testes.
**Permitido:** `src/core/`, `src/match/`, `data/mundo/`, `data/luz.json` (chaves novas), `tests/`, `docs/tecnico.md`. **Proibido:** `assets/`, `scripts/art/`, `src/ui/` (se precisar, descreva no relatório).
**Pronto quando:** `./scripts/test.sh` e `./scripts/build_web.sh` passam; capturas 844×390 (estrada, dentro da lanchonete, motel, parede semitransparente) em `/tmp/claude-0/s/096661945774/scratchpad/t052/`.
**Entrega:** até 5 linhas.
