# Equilíbrio do Ato I — M7 (T-115)

**Autor:** AG04 (Sistemas) · **Estado:** aplicado, para o dono ver · **Base:** decisões 55, 57, 61 e 62, `combate-turnos.md`, `equilibrio-m2.md`, `data/combate_ato1.json`.

## 1. Como foi medido

- `scripts/simular.sh [N] [semente]` (aqui N = 2000, semente 20261210). Mesmo modelo do `equilibrio-m2.md` (1 linha, alvo iluminado, sem fuga nem reforços pelo barulho; morte = fim da execução, sem checkpoint).
- **Novo no simulador (T-115):**
  - **Ato I como está no jogo (M6)** (`ACT1_M6_PLAN` em `sim_main.gd`): floresta sem luta (pé de cabra) → posto: o ferido (só pé de cabra) e o curativo do caixa → ruas: pistola com 7 balas (decisão 57) → **grupo de 3 comuns** (marco "grupo") → casas e pátios na ordem do mapa, oeste → leste, com os itens achados antes de cada luta (`gain`) → os outros 7 comuns (comum_7 e comum_8 juntos) → igreja (4 balas e o kit, sem luta). Soma: 36 balas, 3 curativos, 1 kit (decisão 61); 10 comuns.
  - **Contorna** (`ACT1_M6_SNEAK`): passa pelo grupo e por metade das ruas; luta com 5 comuns (comum_6, comum_4, comum_7 + comum_8, comum_10). É o "misto" da seção 11 de `combate-turnos.md`.
  - Regra da decisão 55 no empurrão: quem foi atordoado na rodada anterior não é atordoado de novo (como o `TurnController`).
  - Inimigo com `"base"` (ferido = incubação, agitação 3, sem acalmar) lido como no jogo.
- Políticas: **atira primeiro** e **pé de cabra primeiro** (ver `equilibrio-m2.md`). Entre lutas, recarrega e cura se vida < 65.

## 2. O que a simulação mostrou (antes)

| Cenário | Chega ao fim / vence | Sobra (quem chega) | Curas usadas |
|---|---|---|---|
| Grupo: 3 comuns, 7 balas + pé de cabra, atira primeiro | 72,8% (morte 27,2%) | — | — |
| Grupo, pé de cabra primeiro | 57,4% (morte 42,6%) | — | — |
| Ato I M6, luta com todos, atira em tudo | 59,5% (morte no grupo: 534 de 2000) | 5,7 balas · 1,17 curativo · 1 kit | 1,53 |
| Ato I M6, luta com todos, pé de cabra primeiro | 47,2% | 28,5 balas · 0,84 curativo | 1,22 |
| Ato I M6, contorna, atira em tudo | 98,9% | 17,7 balas · 2,73 curativos | 0,31 |
| Ato I M6, contorna, pé de cabra primeiro | 95,5% | 32,5 balas · 2,41 curativos | 0,59 |

Leitura:
- **O pico de morte é o grupo**: é a 1ª luta com arma de fogo e só há as 7 balas da viatura (6 tiros para 3 comuns de 2 tiros cada). Depois dele, cada comum sozinho custa pouco (pé de cabra: 8 de vida; pistola: ~4 balas).
- Com 36 balas (decisão 61) e pistola 15, a bala só aperta para quem luta com todos atirando (sobra ~6). Quem contorna sobra com 18–33 balas.
- Metas da seção 11: misto morte < 10% ✔; curas ≤ 2 ✔; sobra 6–12 balas ✘ (17–33; ver pergunta 2); "atira em tudo seca ≥ 60%": a bala seca no grupo em ~90% das execuções, depois dele em ~2%.

## 3. Mudança aplicada

| Número | Antes → depois | Porquê |
|---|---|---|
| `enemies.common.push_stun` | 1 → **2** | Reserva já prevista no `equilibrio-m2.md` "se o Ato I ficar duro demais". O empurrão vira a saída da pessoa comum no grupo: atordoa 2 rodadas, dá 1 rodada livre para atirar, curar ou fugir (fuga com o alvo atordoado a Perto, decisão 55). Não muda balas, dano, vida nem a luta 1 contra 1 com o pé de cabra. A regra da decisão 55 continua: só reatordoa depois de 1 rodada solto. |

Testados e descartados:
- **Dano do comum 15 → 12 ou 13:** também alivia o grupo (morte 18–20%), mas tira medo de toda luta (1 comum com pé de cabra: 8 → 6,5 de vida) e mexe no número da bíblia (GDD 5).
- **Pistola 15 → 12** (para a bala apertar): grupo passa de 70% de morte; Ato I com todos cai para ~20%.
- **Gatilho 200 px, espaçamento 60 px:** pioram ou não mudam.

## 4. Depois (N = 2000)

| Cenário | Antes | Depois |
|---|---|---|
| Grupo, atira primeiro: morte | 27,2% | **15,4%** |
| Grupo, pé de cabra primeiro: morte | 42,6% | 42,8% (política ruim contra 3: espera chegar a Perto) |
| 2 comuns, atira primeiro (36 balas): morte · vida perdida | 0,1% · 10,1 | 0,0% · 9,1 |
| 1 comum, pé de cabra: vida perdida | 8,3 | 7,6 |
| Ato I M6, luta com todos, atira em tudo: chega | 59,5% | **73,5%** (sobra 5,6 balas · 1,41 curativo · 1 kit) |
| Ato I M6, luta com todos, pé de cabra primeiro: chega | 47,2% | 47,8% |
| Ato I M6, contorna, atira em tudo: chega | 98,9% | **99,9%** (sobra 17,5 balas · 2,81 curativos) |
| Ato I M6, contorna, pé de cabra primeiro: chega | 95,5% | 95,6% (sobra 32,6 balas · 2,41 curativos) |

No jogo a chance real de chegar é maior: o simulador não foge, não usa parede nem luz, e a morte volta ao checkpoint.

## 5. Para o líder (bíblia)

- GDD, combate ("Empurrão: ... atordoa 1 rodada") e tabela de inimigos: o **comum** passa a ficar atordoado **2 rodadas** com o empurrão; o ferido do posto continua 1.
- `combate-turnos.md` atualizado (empurrar e aprendizado 3, "Empurrão com o ombro", que passa a ser +1 rodada, já que o comum fica 2). O aprendizado ainda não existe no jogo.
- `supply_act1.weapons.pistol` ainda diz `"station"` (a pistola é da viatura das ruas, decisão 52). Não mudei: `tests/match/test_turn_controller.gd` (AG01) confere esse valor.

## 6. Perguntas ao dono

1. **Grupo das ruas:** quem decide lutar morre ~15% das vezes (era ~27%), com só as 7 balas. Está no ponto, ou quer o grupo mais duro (aviso para contornar) ou mais fácil?
2. **Sobra de balas:** quem contorna chega à igreja com ~18 balas atirando e ~33 poupando com o pé de cabra (meta antiga: 6–12). Fica como reserva para o Ato II, ou prefere menos bala no Ato I (mudaria a decisão 61)?
3. **Pé de cabra contra 1 comum** custa só ~8 de vida. Manter (recompensa quem chega perto), ou cobrar mais?
