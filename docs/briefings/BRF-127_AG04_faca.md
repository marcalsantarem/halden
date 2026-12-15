# BRF-127 — T-132 (AG04): regras da faca de cozinha (M9)

Decisões 72 e 65. Referências: `docs/design/combate-turnos.md`, `docs/design/equilibrio-m7.md`, `data/combate_ato1.json`, `src/systems/sim/`.

Fazer:
- Definir a faca como arma branca: dano, alcance, rapidez (ex.: ataque extra ou iniciativa), ruído (silenciosa), relação com pé de cabra (não substitui: o pé de cabra ainda força portas). Uso contra comum de dia.
- Simular contra comum e grupo de 3, comparando com pé de cabra e pistola; meta: alternativa silenciosa que poupa bala, sem ser melhor que fugir/contornar contra grupo.
- Registrar em `docs/design/faca.md` (números e porquê) e os dados em arquivo novo `data/combate_ato2.json` (ou seção nova, sem mudar números do Ato I). Testes da simulação.

Não implementar no jogo (isso é a T-137). Em paralelo: AG06 (textos). Pronto: `./scripts/test.sh` verde. Sem git.
