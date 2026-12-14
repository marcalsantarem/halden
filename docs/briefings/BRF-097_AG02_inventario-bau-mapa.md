# BRF-097 — T-101 (AG02): inventário, baú e tela de mapa

Base: decisão 56; `docs/gdd.md`; inventário já salvo pelo `SaveState` (pistola, tambor, reserva, curativos, pé de cabra, lanterna; T-099). UI de leitura em `src/ui/reading_view.gd` e HUD em `src/ui/hud_view.gd` como referência de estilo (fonte, paleta, PC e toque).

Fazer:
- Tela de inventário (tecla e botão de toque): itens com quantidade, equipar arma, usar curativo, ler documentos já pegos (contador n/16). Pausa o jogo.
- Baú: novo tipo de interação `{"id", "celula", "tipo": "bau"}` em `interactions.gd` (documente o contrato no topo de `src/match/iso/world_map.gd`). Abre a tela de guardar/retirar; o conteúdo é global (todos os baús compartilham) e vai no save. O AG07 está pondo `bau_igreja` na igreja (T-098) com esse contrato.
- Tela de mapa (tecla e botão de toque): planta simples do mapa atual a partir do JSON (chão, prédios, ruas), posição do jogador, nomes de ruas/lugares quando houver placas. Só mapas já visitados.
- Textos em `data/i18n/ui_pt_BR.json` (a fonte não tem "…": use "...").
- Testes.

Em paralelo: AG07 (T-098: `data/mundo/`, `scripts/mundo/`) e AG01 (T-100: `player.gd`, `perception.gd`, `infected.gd`, `campaign_enemies.gd`, ruído). Não mexer nesses; se precisar de algo no `player.gd`, avise. Pronto: `--import` ok, `./scripts/test.sh` verde, captura das telas (PC e toque) em `docs/arte/m6/`. Sem git.
