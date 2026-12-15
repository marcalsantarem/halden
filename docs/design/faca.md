# Faca de cozinha — Ato II (T-132)

**Autor:** AG04 (Sistemas) · **Estado:** proposta para o dono · **Base:** decisões 29, 31, 65 e 72; `combate-turnos.md` (seções 1 e 14), `equilibrio-m2.md`, `equilibrio-m7.md`.
**Dados:** `data/combate_ato2.json` (só o que muda; aplicado por cima do Ato I por `CombatData.load_act2()`). O Ato I não muda.

## 1. Regras

| Número | Valor | Porquê |
|---|---|---|
| Dano | **15** (2 golpes no comum) | Mantém decisão 29: bate mais que o pé de cabra (10). |
| Alcance | **Perto (40 px)** | Arma branca. |
| Ruído | **20 px** | Metade do pé de cabra e do empurrão (40); menor que a faixa Perto: só quem já está colado ouve. É a arma silenciosa. |
| Empurra | **0** | Não abre distância (o pé de cabra abre). |
| Contra-ataque | **25%, mesmo errando** | Mantém decisões 29 e 31: a faca expõe. |
| **Golpe de surpresa** (novo) | **dano ×2 = 30, sem contra-ataque** (`surprise_multiplier: 2`) | A "rapidez" da faca: quem chega a Perto de um infectado que não está alerta golpeia antes que ele reaja. Derruba o comum (30) e o corredor (20) num golpe, se acertar (85% de dia). |

**Golpe de surpresa, como funciona:**
- Vale no encontro de **ataque surpresa** (alvo não alerta, `combate-turnos.md` seção 1), com a faca em mãos e o alvo a Perto. Só o **1º golpe** do encontro, só nesse alvo.
- Acertou: ×2 e sem contra-ataque. Errou (15%): a luta segue normal, já a Perto (vale o contra-ataque de 25%).
- Os outros infectados por perto ficam alertas como hoje (o golpe faz 20 px de barulho, mas eles veem).
- Só a faca tem o multiplicador. Pé de cabra e pistola seguem como no Ato I (a pistola já tem o "1º tiro conta como Mirar").
- Regras em `CombatRules.surprise_damage` e `CombatRules.roll_counter(..., surprise)`.

**Relação com o pé de cabra:** a faca não o substitui. O pé de cabra segue sendo a ferramenta que força portas e a melhor arma branca numa luta aberta contra 1 comum (empurra e solta o agarrão: ~8 de vida). A faca é a arma de quem chega sem ser visto. Trocar de arma segue livre (decisão 27).

## 2. Simulação (`scripts/simular.sh 2000`, semente 20261210; seção "Faca de cozinha")

Modelo do `equilibrio-m2.md` (1 linha, alvo iluminado = de dia, sem fuga nem reforços). "Surpresa": começa com o comum a 24 px, sem estar alerta; no grupo, os outros ficam colados (50 e 76 px) ou a 180 px.

**Arma sozinha, sem curas:**

| Cenário | Morte | Vida perdida | Balas | Rodadas |
|---|---|---|---|---|
| faca × 1 comum, contato | 0,6% | 25,6 | 0 | 6,4 |
| **faca × 1 comum, golpe de surpresa** | 0,2% | **6,8** | 0 | **1,4** |
| pé de cabra × 1 comum | 0% | 8,0 | 0 | 8,5 |
| pistola × 1 comum | 0,1% | 1,3 | 3,9 | 4,0 |
| faca × 3 comuns, surpresa (outros colados) | **60,5%** | 92,8 | 0 | 4,6 |
| faca × 3 comuns, surpresa (outros a 180 px) | 61,0% | 92,8 | 0 | 7,6 |
| pé de cabra × 3 comuns | 100% | 100 | 0 | 8,2 |
| pistola (12 balas) × 3 comuns | 27,9% | 63,8 | 8,7 | 13,5 |

**Com o que sobra do Ato I (6 + 12 balas, 2 curativos):**

| Cenário | Morte | Vida perdida | Balas |
|---|---|---|---|
| 3 comuns, pistola + pé de cabra, atira primeiro | 8,5% | 37,5 | 8,9 |
| 3 comuns, surpresa com a faca e depois atira | 15,4% | 48,9 | **4,9** |
| 5 comuns sozinhos em sequência, faca com surpresa | 2,4% | 30,3 (total) | **0** |
| 5 comuns sozinhos, pé de cabra primeiro | 0,7% | 37,7 (total) | 0 |
| 5 comuns sozinhos, atira em tudo | 0% | 15,1 (total) | 17,5 (seca em 77%) |

Leitura:
- **Contra 1 comum de dia, a faca é a alternativa silenciosa que poupa bala:** com surpresa, derruba em ~1 golpe, ~6 de vida, nenhuma bala, 20 px de ruído. Sem surpresa, é pior que o pé de cabra (26 × 8 de vida): o jogador é premiado por chegar sem ser visto, não por trocar de arma.
- **Contra o grupo de 3, não é melhor que contornar:** sozinha, a faca mata o jogador em ~60%; abrir com ela e depois atirar poupa ~4 balas, mas custa mais vida e morte (15% × 8,5%) que atirar de longe, porque os outros já estão colados. Contornar segue em 0 de vida e 0 bala.
- Os 15 infectados do M9 (decisão 72) com 18 balas: atirar em tudo seca a bala; a faca deixa passar pelos comuns sozinhos guardando as balas para o grupo e para o M10.

Testes: `tests/systems/test_combat_rules.gd` (`test_act2_knife_surprise`, `test_data_overlay_keeps_base`) e `tests/systems/test_combat_sim.gd` (`test_act2_knife_*`, `test_surprise_without_melee_is_contact`).

## 3. Para a T-137 (AG01) e para o líder

- Carregar os números do Ato II com `CombatData.load_act2()` (Ato I + `combate_ato2.json`).
- Encontro `surprise` com a faca em mãos e o alvo a Perto: o 1º golpe usa `surprise_damage` e `roll_counter(..., true)`. O "tocar no infectado não alerta" que já abre o ataque surpresa deve valer até 40 px para a faca.
- GDD 6 (tabela de armas), linha da faca: "Dano 15; contra-ataque 25%, mesmo errando; golpe de surpresa ×2 (30), sem contra-ataque; ruído 20 px".
- O simulador não modela: ser visto ao se aproximar, barulho chamando reforço, fuga.

## 4. Perguntas ao dono

1. **Golpe de surpresa ×2 (30)** derruba o comum num golpe se acertar. Aprova? (Alternativa: sem surpresa, a faca fica como hoje e perde para o pé de cabra contra 1 comum.)
2. **Estágio 1 (em incubação, 20 de vida)** também cai com o golpe de surpresa. Ok, ou a surpresa não vale nele (peso moral: ele ainda pode ser acalmado)?
3. **Modo simplificado:** o golpe de surpresa vale nos dois modos? Recomendo sim (é um golpe, não é Mirar).
