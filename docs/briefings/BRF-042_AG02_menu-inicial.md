# BRF-042 — AG02 — T-047 Menu inicial 2D/Isométrico e REINICIAR volta ao menu
**Leia:** `docs/agentes/AG02_ui.md`; decisão 30; `src/core/main.tscn`; `src/ui/game_ui.gd` (botão REINICIAR, T-041), `touch_controls.gd`, `pixel_font.gd`. **Regra:** respostas curtas; sem commit/push/branches. Outros agentes trabalham em paralelo; não toque fora do permitido. Se precisar de algo fora, descreva no relatório.
**Fazer:**
(1) `src/ui/menu.tscn/.gd`: menu bem básico, fundo escuro, título "ASHFORD", dois botões grandes **2D** e **ISOMÉTRICO** (toque, clique, teclado/gamepad). 2D → `res://src/core/main.tscn`; Isométrico → `res://src/core/main_iso.tscn` (criado pelo AG07 em paralelo; se ainda não existir, o botão mostra "EM BREVE" sem travar — teste com `ResourceLoader.exists`).
(2) `project.godot`: `run/main_scene` passa para o menu (só essa linha).
(3) O botão REINICIAR (canto) volta ao menu (`change_scene_to_file` adiado) em vez de reiniciar; rótulo "MENU". A tela de morte continua com CONTINUAR/RECOMEÇAR.
(4) Respeitar a área segura (iPhone) e a tela cheia; textos em `data/i18n/`.
(5) Testes.
**Permitido:** `src/ui/`, `tests/ui/`, `data/i18n/`, `project.godot` (só `run/main_scene`). **Proibido:** o resto.
**Pronto quando:** `./scripts/test.sh` passa; capturas 844×390 do menu em `/tmp/claude-0/s/096661945774/scratchpad/t047/`.
**Entrega:** até 4 linhas.
