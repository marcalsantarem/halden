# Equilíbrio do combate — M2 (T-027)

**Autor:** AG04 (Sistemas) · **Estado:** relatório para o dono · **Base:** `combate-turnos.md` (seções 11 e 14), `combate-simplificado.md` (item 10), `data/combate_ato1.json`.

## 1. Como foi medido

- **Simulador sem tela:** `scripts/simular.sh [N] [semente]` (padrão 1000, 20261210) → `src/systems/sim/sim_main.gd` usa `src/systems/sim/combat_sim.gd`, que chama `CombatRules` e lê o JSON. Teste curto e determinístico: `tests/systems/test_combat_sim.gd`.
- **Modelo:** distância em 1 linha (sem paredes). Modo simples (sem Mirar, Mira 0), alvo iluminado, início por **Contato a 180 px**; o 2º inimigo começa a 200 px. Tiro que acerta empurra 16 px; empurrão afasta 56 px e atordoa; agarrado leva +10 se não empurrar nem atacar quem agarra; fôlego volta 1 por rodada sem gasto. **Não simula:** reforços pelo barulho, grito do corredor chamando outros, escuro (−25), emboscada, fuga.
- **Política do jogador:** agarrado → empurra (sem fôlego: ataca quem agarra); vida < 50 → cura (curativo antes do kit); senão atira no mais perto (tambor vazio recarrega 3); sem bala → faca a Perto; sem nada a fazer → espera. Entre encontros: recarrega e cura fora da luta se vida < 65.

## 2. Encontros (1000 por cenário, recursos novos a cada um)

Recursos cheios = 6 + 30 balas, 3 curativos, 1 kit.

| Cenário | Vitória % | Morte % | Vida perdida | Balas | Curas | Rodadas (máx) |
|---|---|---|---|---|---|---|
| 1 comum | 100.0 | 0.0 | 2.8 | 5.36 (máx 11) | 0.00 | 5.70 (16) |
| 2 comuns | 99.3 | 0.7 | 25.3 | 8.66 (máx 16) | 1.04 | 14.75 (39) |
| comum + corredor | 100.0 | 0.0 | 18.4 | 7.18 (máx 15) | 0.09 | 8.91 (27) |
| só faca × 1 comum (sem curas) | 97.1 | 2.9 | 56.4 | 0 | 0 | 17.79 (26) |
| só faca × incubação (posto: agitação 3, sem calma) | 100.0 | 0.0 | 25.3 | 0 | 0 | 6.53 (10) |
| incubação (agitação 2), sem atacar | 100.0 | 0.0 | 0.0 | 0 | 0 | 3.00 (3) |
| 2 comuns, agarrado atira à queima-roupa | 87.3 | 12.7 | 45.9 | 7.79 (máx 11) | 0.14 | 10.35 (23) |
| revólver 6 balas × 1 comum | 100.0 | 0.0 | 3.9 | 5.15 (máx 6) | 0 | 6.02 (23) |
| revólver 6 balas × 2 comuns | 63.1 | 36.9 | 60.6 | 6.00 | 0 | 14.18 (27) |

Leitura:
- **1 comum** bate a meta (3–5 balas, 0–15 de dano, 3–6 rodadas): ~5,4 balas, quase sem dano. O gatilho a 180 px funciona.
- **2 comuns** custam pouco em vida, mas **~15 rodadas**: muito acima da meta (3–6). O ciclo empurrar → esperar o atordoado → atirar estica a luta.
- **Faca** é desespero de verdade: 1 comum custa ~56 de vida e ~18 rodadas. Com 6 balas contra 2 comuns, 37% de morte: ficar sem bala no meio da luta é perigoso (bom para o terror).
- **Incubação** sem atacar se acalma sozinha em 3 rodadas (calma automática). No posto (sem calma, só faca) custa ~25 de vida.
- **Queima-roupa quando agarrado** gasta menos balas e rodadas, mas mata 18× mais que empurrar: empurrar é a resposta certa, e o jogo ensina isso.

## 3. Ato I inteiro (1000 execuções)

Sequência: posto (incubação, só faca) → revólver → posto (2 comuns) → rua (1 comum) → rua (2 comuns) → rua (comum + corredor) → rua (1 comum). 9 inimigos. Política "atira em tudo" (nunca foge). Suprimento todo disponível após o posto: 36 balas, 3 curativos, 1 kit.

| Política | Chega ao fim | Munição acaba | Balas usadas | Curas usadas | Sobra (quem chega) |
|---|---|---|---|---|---|
| Empurra se agarrado | 69.8% | 24.8% | 31.6 | 3.39 | 2,6 balas · 0,46 curativo · 0,41 kit |
| Queima-roupa se agarrado | 70.9% | 7.8% | 27.9 | 2.83 | 3,6 balas · 0,52 curativo · 0,51 kit |

**O suprimento fecha?** Por pouco, e quase só na munição:
- **Balas:** derrubar os 9 gasta ~28–32 das 36. A meta "atira em tudo fica sem bala antes do fim em ≥ 60%" **não** é atingida (8–25%). Quem fugir ou contornar 1/3 dos encontros sobraria com ~12–14 balas, acima da meta de 6–12.
- **Cura:** **não fecha** para quem luta tudo: as 4 curas acabam e ~30% morre (a maioria na 4ª e 5ª luta). A vida é o recurso que aperta, não a bala.
- Ponto cego: reforços pelo barulho e emboscadas não entram; no jogo real a conta fica pior.

## 4. Sensibilidade (1000 execuções do Ato I, semente 7)

| Mudança (uma por vez) | Chega ao fim | Munição acaba | 2 comuns: rodadas |
|---|---|---|---|
| Base | 71% | 21% | 14,7 |
| Comum dano 15 → 12 | 90% | 37% | 14,2 |
| +1 curativo (4) | 78% | 26% | 14,7 |
| Munição 36 → 42 | 75% | 1% | 14,7 |
| Munição 36 → 30 | 57% | 78% | 14,7 |
| Empurrão 56 → 72 px | 86% | 37% | 13,8 |
| Passo do comum 40 → 30 | 82% | 79% | 14,6 |

## 5. Sugestões (não aplicadas)

1. **Munição: manter 36** (30 já seca 78%, 42 tira a pressão). Para atingir a meta de "atira em tudo seca", baixar para **~32** quando houver reforços simulados.
2. **Vida/cura:** em vez de mais curativo, **dano do comum 15 → 12** (sobe a chegada ao fim de 71% para 90%, mantém a munição apertada). Alternativa: +1 curativo no Ato I (78%).
3. **Rodadas longas com 2+ inimigos:** rever o atordoamento (o empurrado fica parado e o jogador espera). Opções: empurrão 72 px (ajuda pouco nas rodadas) ou o comum empurrado perder só o passo, sem rodada "morta". Pede teste no protótipo.
4. **Faca:** fica como está (desespero). Se o dono quiser a faca útil contra incubação no posto, ok: 25 de vida.
5. **Próximo passo do simulador:** reforços pelo barulho, emboscada, escuro e política "misto" (foge de 1/3), para checar as metas da seção 11 por inteiro.

## 6. Perguntas ao dono

1. A meta de **3–6 rodadas** vale para luta com 2 inimigos, ou só para 1?
2. Morte de ~30% no Ato I para quem luta tudo (sem fugir) está no tom desejado?
