# BRF-086 — T-090 (AG08): folha do ferido acima do limite do WebGL

Contexto: `docs/qa/qa-M5.md`, achado J1. `assets/sprites/iso/homem_ferido_iso_48x48.png` tem 8880×48 px; o WebGL aceita até 8192 e mostra um quadrado preto. A protagonista tem 8160 px, quase no limite.

Fazer:
- Em `scripts/art/iso/gerar_iso.py` (~linha 141), montar as folhas em grade (várias linhas), nenhuma dimensão acima de 8192 px. Vale para todos os sprites gerados.
- Ajustar `src/match/sprite_sheet.gd` (~linha 15) para ler a grade. Animações, direções e quadros iguais.
- Regenerar as folhas e o que depender delas.
- Teste: nenhuma folha em `assets/sprites/` passa de 8192 px em largura ou altura.

Não mexer: combate, mapas, textos (AG01 está em `campaign_enemies.gd`, `turn_controller.gd`, `combate_ato1.json`, `ui_pt_BR.json`).

Pronto quando: `--import` sem erro, `./scripts/test.sh` verde, ferido e protagonista animando igual. Sem git.
