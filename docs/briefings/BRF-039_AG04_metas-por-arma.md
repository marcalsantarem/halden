# BRF-039 — AG04 — T-042 Metas de equilíbrio por arma
**Leia:** `docs/agentes/AG04_sistemas.md`; decisões 27, 28, 29; `docs/design/combate-turnos.md` seção 14; `docs/design/equilibrio-m2.md`; `data/combate_ato1.json`; `src/systems/sim/`. **Regra:** respostas curtas; sem commit/push/branches.
**Fazer:**
(1) Tabela de metas por arma (pé de cabra, faca, pistola, rifle, metralhadora, magnum — do mais fraco ao mais forte): dano, golpes/tiros para derrubar um comum, rodadas contra 1 e contra 2 comuns, vida perdida esperada, munição (armas de fogo). As de atos futuros (rifle, metralhadora, magnum) só como metas/números propostos, sem entrar no jogo.
(2) Decisão 29 nos dados: **pé de cabra** menor dano, mas empurra o infectado (abre distância); **faca** maior dano que o pé de cabra, mas expõe (ex.: ao golpear, chance de o infectado contra-atacar/agarrar). Ajuste `weapons.crowbar` e `weapons.knife` e as regras.
(3) Simulador: cenários por arma (pé de cabra, faca, pistola) contra 1 e 2 comuns; política do Ato I usa pé de cabra antes da pistola. Aplique os ajustes de números que fizerem as metas fecharem para a pistola e o pé de cabra (dano do comum, atordoamento do empurrão, etc.), explicando cada mudança.
(4) Atualize `docs/design/equilibrio-m2.md` e a seção 14 do doc de combate.
**Permitido:** `data/combate_ato1.json`, `src/systems/`, `src/match/turn_controller.gd` (só regras de ataque/contra-ataque), `tests/systems/`, `tests/match/test_turn_controller.gd`, `docs/design/`. **Proibido:** `src/ui/`, o resto.
**Pronto quando:** `./scripts/test.sh` passa; relatório atualizado com a tabela e os resultados.
**Entrega:** até 6 linhas, com a tabela resumida.
