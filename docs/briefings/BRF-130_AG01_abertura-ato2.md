# BRF-130 — T-136 (AG01): abertura do Ato II (M9)

Decisões 71–73. Hoje (T-112): fim da igreja → "FIM DO ATO I", save com `ato1_concluido`; CAMPANHA com a marca mostra "ATO II EM BREVE" (`src/ui/act_end.gd`, `src/ui/menu.gd`, `src/match/prologue_flow.gd`, `src/match/campaign.gd`).

Fazer:
- CAMPANHA com `ato1_concluido` abre o Ato II: manhã do dia 28 na igreja (luz de dia), com o inventário, balas, curativos, baú e mundo do save do Ato I. Marca `ato2_iniciado` no save; daí em diante CAMPANHA continua normalmente do save.
- Falas da manhã na igreja (chaves da T-131 em `centro_pt_BR.json`; ver `docs/narrativa.md`).
- O mapa das ruas passa a ser de dia no Ato II (decisão 72: Ato II só de dia neste marco); a igreja continua abrigo (salvar, baú).
- Um save sem `ato1_concluido` segue o Ato I como hoje. REINICIAR SAVE apaga tudo.
- Testes (save do Ato I → manhã do Ato II com inventário intacto).

Em paralelo: AG07 cria `data/mundo/centro.json` e mexe em `scripts/mundo/gerar_ruas.py`/`data/mundo/ruas.json` (saída para o centro); AG08 faz arte. Se precisar mudar algo nesses arquivos, avise no relatório em vez de editar. Pronto: `--import` ok, `./scripts/test.sh` verde. Sem git.
