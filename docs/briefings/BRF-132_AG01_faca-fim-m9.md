# BRF-132 — T-137 (AG01): faca no jogo e fim do M9

Decisões 72–75. Regras: `docs/design/faca.md`, `data/combate_ato2.json`, `CombatData.load_act2()` (T-132).

Fazer:
- **Faca:** item `faca` (`Interactions.give_item`), arma branca equipável como o pé de cabra (troca no HUD/loadout, ícone `assets/ui/itens/faca_cozinha_*` onde houver), números do Ato II no combate. **Golpe de surpresa** (decisão 74): chegar a Perto sem ser visto, 1º golpe ×2 sem contra-ataque; vale contra comum e incubação; **não vale no combate simplificado**. Pé de cabra segue forçando portas.
- **Fim do M9:** interagir com `radio_ferragens` (interior da Ferragens, o AG07 cria na T-135) toca as falas do rádio e `fim_centro`, marca `m9_concluido` no save e deixa o objetivo apontando a delegacia (Avenida Central). Sem tela de fim; o jogo continua.
- **Saída do centro só no Ato II:** honrar `"requer": "ato2_iniciado"` da trilha `saida_centro` (ruas): no Ato I ela não leva ao centro (fala curta ou trilha invisível).
- **Infectados mais lentos de dia** (roteiro 2.4, decisão 72): reduzir velocidade/percepção dos comuns em mapas de fase `dia`; números no relatório.
- **Fala da porta da delegacia:** criar `delegacia_trancada` em `centro_pt_BR.json` e `centro_en.json` (curta, sem adiantar o rádio).
- Testes de tudo.

Em paralelo: AG07 na T-135 (`scripts/mundo/`, `data/mundo/`, `scripts/art/`, `assets/tiles/`). Não mexer nesses. Pronto: `--import` ok, `./scripts/test.sh` verde. Sem git.
