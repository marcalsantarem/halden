# BRF-109 — T-112 (AG02): tela "FIM DO ATO I"

Decisão 62. Hoje o fim da igreja (trilha "fim" → `flow.start_end()` em `src/match/campaign.gd` / `prologue_flow.gd`) é provisório.

Fazer:
- Ao fim da igreja: tela "FIM DO ATO I" (fonte pixel, fade, música/som adequado via `Audio`), depois volta ao título.
- Manter o save: marcar no save que o Ato I terminou (ex.: `ato1_concluido`) sem apagar inventário/estado, para o Ato II. CAMPANHA no título, com o ato concluído, mostra de novo a tela de fim (ou aviso "Ato II em breve") em vez de reiniciar; REINICIAR SAVE continua apagando tudo.
- Textos em `data/i18n/ui_pt_BR.json` (só pt-BR; o inglês vem na T-113). Testes. Capturas PC e toque em `docs/arte/m7/t112_*`.

Em paralelo: AG06 (`data/i18n/*_en.json`), AG07 (desempenho/toque/PWA), AG04 (constantes de equilíbrio), AG08 (agachar). Não mexa em constantes de dano/vida/munição nem em `touch_controls.gd`. Pronto: `--import` ok, `./scripts/test.sh` verde. Sem git.
