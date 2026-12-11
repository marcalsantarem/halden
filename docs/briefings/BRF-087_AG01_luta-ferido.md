# BRF-087 — T-091 (AG01): ajustes da luta do ferido

Contexto: `docs/qa/qa-M5.md`, achados J2, J3, J4 (leia as linhas e referências de cada um).

Fazer:
- J2: a fala `luta_fuga` precisa sair quando o jogador foge (a loja é pequena: 200 px de `join_px` nunca é alcançado). Sair pela porta durante a luta também grava o estado "fuga"; na volta ele não repete a conversa.
- J3: fugir tem que ser possível em situação normal (recuar + SHIFT sem depender de empurrar no meio da loja). Empurrar contra parede/objeto não pode atordoar sem fim: a luta não pode travar (146 rodadas sem dano no relatório).
- J4: chave `enemy.ferido` em `data/i18n/ui_pt_BR.json` (o registro mostra "ENEMY.FERIDO").
- Testes cobrindo os três.

Não mexer: sprites e `sprite_sheet.gd` (AG08 na T-090). Não mexer no J5.

Pronto quando: `--import` sem erro, `./scripts/test.sh` verde. Sem git.
