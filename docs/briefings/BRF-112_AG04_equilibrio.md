# BRF-112 — T-115 (AG04): equilíbrio

Decisão 62. Referências: decisões 57 e 61 (36 balas, 3 curativos + 1 kit no Ato I), `docs/design/combate-turnos.md`, `docs/design/equilibrio-m2.md`, `src/systems/combat_rules.gd`.

Fazer:
- Rever dano, vida, munição e dificuldade do Ato I com simulação (script ou teste) dos encontros do caminho (floresta, posto, ruas, igreja): chance de chegar vivo, balas e curativos sobrando.
- Ajustar só constantes/dados (regras, inimigos, itens nos mapas via geradores em `scripts/mundo/` se preciso). Atualizar os testes que dependem dos números.
- Registrar em `docs/design/equilibrio-m7.md` (números antes/depois e por quê).

Em paralelo: AG02, AG06, AG07, AG08. Não mexa em UI, `data/i18n/` nem sprites. Pronto: `--import` ok, `./scripts/test.sh` verde. Sem git.
