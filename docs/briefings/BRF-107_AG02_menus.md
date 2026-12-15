# BRF-107 — T-111 (AG02): menus

Decisão 62. Estilo da UI atual (fonte pixel, paleta, PC e toque, área segura).

Fazer:
- Tela de título (logo/nome do jogo, fundo animado simples por script ou cena do mundo, `musica_menu`), com as opções do menu atual (SALA DE TESTE, CAMPANHA, REINICIAR SAVE) + OPÇÕES + CRÉDITOS.
- OPÇÕES: volume Geral, Efeitos, Ambiente, Música (via `Audio.set_volume/volume`, contrato em `docs/briefings/BRF-106_AG01_sistema-audio.md`; o AG01 cria em paralelo; até existir, use `has_node("/root/Audio")` e não quebre); tamanho do texto (normal/grande, aplicado na leitura e no HUD); idioma (lista dos idiomas com `data/i18n/ui_<lang>.json`; hoje só pt_BR, o inglês vem na T-113). Persistir em `Settings` (`src/core/settings.gd`, criado pelo AG01; se ainda não existir, crie a mesma API e avise no relatório).
- PAUSA no jogo (Esc / botão MENU no toque): continuar, opções, voltar ao menu (avisando que volta ao último save).
- CRÉDITOS: lista simples (ver `docs/` e decisões; texto em pt-BR).
- Sons de UI via `Audio.play_ui("ui_mover"|"ui_confirmar"|"ui_voltar")`.
- Textos em `data/i18n/ui_pt_BR.json`. Testes. Capturas PC e toque em `docs/arte/m7/`.

Em paralelo: AG01 (`src/core/audio.gd`, `src/core/settings.gd`, `src/match/`), AG08 (`assets/audio/`). Pronto: `--import` ok, `./scripts/test.sh` verde. Sem git.
