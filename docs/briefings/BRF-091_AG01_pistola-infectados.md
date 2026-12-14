# BRF-091 — T-099 (AG01): pistola e infectados comuns na campanha

Base: decisões 50, 52, 55, 56; `docs/design/combate-turnos.md`; `data/combate_ato1.json`. A sala de teste já tem pistola e infectado comum; leve isso para a campanha.

Fazer:
- Novo item de interação (contrato em `src/match/iso/world_map.gd` e `interactions.gd`): pegar a pistola num carro de polícia, com munição inicial curta. Inventário mínimo salvo no save (pistola, balas, curativos); a tela de inventário é da T-101 (AG02), não faça.
- Combate por turnos da campanha com pistola (atirar, recarregar) e infectado comum (agarrão etc.), como no design.
- `inimigos` do mapa aceitando `comum` (posição, olhar, estado), com morte gravada no save por mapa.
- Mapa de teste pequeno ou teste automatizado cobrindo: pegar pistola, atirar em comum, morte salva, sem pistola só empurrar/pé de cabra.

Não mexer: arte (AG08), textos (AG06, T-093; use chaves novas com texto provisório em `ui_pt_BR.json` se precisar), mapas das ruas (T-096). Pronto: `--import` ok, `./scripts/test.sh` verde. Sem git.
