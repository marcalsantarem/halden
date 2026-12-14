# BRF-100 — T-105 (AG01): salvar à mão na igreja

Decisão 61: na igreja dá para salvar à mão. Hoje o save é automático (troca de mapa, checkpoint).

Fazer:
- Novo tipo de interação `{"id", "celula", "tipo": "salvar", "fala"?}` em `src/match/interactions.gd` (+ `interactable.gd` KINDS, contrato no topo de `src/match/iso/world_map.gd`): grava o save completo e o checkpoint de derrota naquele ponto; mostra uma confirmação curta (chave em `data/i18n/ui_pt_BR.json`, ex. "PROGRESSO SALVO"). Usável quantas vezes quiser; não durante luta.
- Testes: salvar, morrer, CONTINUAR volta à igreja com o estado salvo.

O AG07 (T-104, em paralelo) põe a interação `salvar` na igreja (`data/mundo/igreja.json` via `scripts/mundo/gerar_igreja.py`); não mexa em `data/mundo/` nem `scripts/mundo/`. Pronto: `--import` ok, `./scripts/test.sh` verde. Sem git.
