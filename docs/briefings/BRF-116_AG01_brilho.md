# BRF-116 — T-120 (AG01): brilho em itens e pontos de interesse

Decisão 66 (pedido do dono: brilho como nos survival horror clássicos).

Fazer:
- Brilho curto e periódico (um reflexo/estrela de poucos pixels que acende e apaga a cada ~2 s, com fase diferente por objeto), sobre: itens (`item`), documentos (`documento`), ponto de salvar (`salvar`), baú (`bau`) e `forcar`. Portas, trilhas, camas e falas não brilham.
- Some quando o item é pego, o documento lido ou o `forcar` feito; volta certo ao carregar o save.
- Visível também no escuro (é o aviso ao jogador), mas discreto; não aparece em luta. Desenhado no mundo isométrico, acima da luz, na posição do objeto.
- Funciona em todos os mapas (`data/mundo/*.json`) sem editar os mapas. Testes. Capturas de 2 situações (claro e escuro) em `docs/arte/m7/t120_*`.

Em paralelo: AG03 valida o M7 com o build atual; não rode `./scripts/build_web.sh` e não mexa em `docs/qa/`. Pronto: `--import` ok, `./scripts/test.sh` verde. Sem git.
