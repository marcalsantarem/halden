# BRF-102 — T-106 (AG02): botão "REINICIAR SAVE" no menu

Pedido do dono: no menu inicial (`src/ui/menu.gd` / `menu.tscn`), um botão "REINICIAR SAVE" para começar a campanha do zero (o PWA dele está salvo na chegada à cidade).

- Aparece só quando existe save da campanha (como o CONTINUAR).
- Pede confirmação (ex.: "APAGAR O PROGRESSO? SIM / NÃO"), funciona com teclado, mouse e toque.
- Ao confirmar, apaga o save da campanha (mesma função que o fim do prólogo/Ato I usa para apagar) e o baú/estado global junto; o menu se atualiza (some CONTINUAR e o próprio botão). Não apaga ajustes do jogador.
- Textos em `data/i18n/ui_pt_BR.json` (sem "…", a fonte não tem).
- Testes.

A validação do M6 (AG03) roda em paralelo numa cópia; não mexa em `docs/qa/`. Pronto: `--import` ok, `./scripts/test.sh` verde, captura do menu (PC e toque) em `docs/arte/m6/`. Sem git.
