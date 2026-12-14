# BRF-099 — T-104 (AG07): recursos do Ato I

Decisão 61: o Ato I inteiro fica com ~36 balas e 3 curativos + 1 kit. Hoje: 7 (pistola) + 3 (Varga) + 2 (Dunn) = 12 balas; 1 curativo no posto.

Fazer:
- Somar ~24 balas (item `balas`, contrato no topo de `src/match/iso/world_map.gd`) e 2 curativos + 1 kit nas ruas, casas e igreja. Recompensar exploração (casas, pátios, viatura, sacristia); nada no caminho direto antes do primeiro grupo além da pistola. Mantenha "um item por casa" só se couber; pode passar disso.
- Falas de pegar: reuse as que existem (`carro_policia_balas`, a do curativo do posto se servir). Se faltar texto, crie chaves curtas em `data/i18n/ruas_pt_BR.json` e liste no relatório para o AG06 revisar.
- Pôr na igreja (perto do altar ou das velas) a interação `{"id": "salvar_igreja", "celula", "tipo": "salvar"}` (o AG01 implementa o tipo na T-105, em paralelo; se o validador recusar, avise).
- Atualizar `docs/gdd.md` seção 7 (contagem de recursos) e os testes de mapa (`test_casas*`, `test_ruas`, `test_igreja`).

Pronto: `--import` ok, `./scripts/test.sh` verde. Sem git.
