# BRF-051 — AG07 — T-055 Fim da visão 2D; menu SALA DE TESTE / CAMPANHA
**Leia:** `docs/agentes/AG07_arquiteto.md`; decisões 30, 32, 34; `src/core/`, `src/ui/menu.gd`, `src/match/` (sala de teste e `iso/`), `src/match/sprite_sheet.gd`. **Regra:** respostas curtas; sem commit/push/branches.
**Fazer:**
(1) **Remover a visão 2D** do jogo: cena `src/core/main.tscn`, desenho 2D dos personagens/paredes/chão que só o 2D usa, folhas 2D (`assets/sprites/protagonista_32x48.*`, `infectado_comum_32x48.*`) e testes que só valem para o 2D. A **lógica** (regras, combate, navegação, checkpoint, `TurnController`, `GameUi`) fica; a sala iso continua funcionando igual. Se a sala iso herda a cena 2D, consolide numa cena só de sala de teste iso (nomes e caminhos à sua escolha, sem resto de "2D").
(2) **Menu:** botão esquerdo **SALA DE TESTE** → a sala iso de hoje (combate e sistemas). Botão direito **CAMPANHA** → `res://src/core/campanha.tscn` (o mundo do M3; ainda não existe → mostra "EM BREVE", como já faz). Textos em `data/i18n/ui_pt_BR.json`. MENU continua voltando ao menu.
(3) Atualizar `docs/tecnico.md` (estrutura de cenas) e os testes; `./scripts/test.sh` e `./scripts/build_web.sh` passam.
**Permitido:** `src/`, `assets/sprites/` (só remover as folhas 2D), `tests/`, `data/i18n/`, `data/luz.json` (só remover chaves só do 2D), `project.godot`, `docs/tecnico.md`. **Proibido:** `docs/` (exceto `tecnico.md`), `assets/tiles/`, `art-source/`, `scripts/art/`.
**Pronto quando:** testes e build passam; nenhum caminho do jogo abre visão 2D; capturas 844×390 do menu e da sala de teste em `/tmp/claude-0/s/096661945774/scratchpad/t055/`.
**Entrega:** até 5 linhas.
