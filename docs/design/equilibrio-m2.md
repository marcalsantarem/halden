# Equilíbrio do combate — M2/M3 (T-027, T-042)

**Autor:** AG04 (Sistemas) · **Estado:** relatório para o dono · **Base:** `combate-turnos.md` (seções 11 e 14), decisões 27–29, `data/combate_ato1.json`.

## 1. Como foi medido

- **Simulador sem tela:** `scripts/simular.sh [N] [semente]` (padrão 1000, 20261210) → `src/systems/sim/sim_main.gd` usa `src/systems/sim/combat_sim.gd`, que chama `CombatRules` e lê o JSON. Testes: `tests/systems/test_combat_sim.gd`.
- **Modelo:** distância em 1 linha (sem paredes). Modo simples (sem Mirar, Mira 0), alvo iluminado, **Contato a 180 px**; o 2º inimigo começa a 200 px. Tiro que acerta empurra 16 px; empurrão afasta 56 px e atordoa 1 rodada; agarrado leva +10 se não empurrar nem atacar quem agarra; fôlego volta 1 por rodada sem gasto. **Não simula:** reforços pelo barulho, grito do corredor chamando outros, escuro (−25), emboscada, fuga.
- **Armas (T-042):** o jogador tem uma arma de fogo e uma branca. Pé de cabra: golpe que acerta empurra 56 px e solta o agarrão. Faca: o golpeado que sobrevive contra-ataca na hora com 25% (dano dele; o comum agarra). Rifle, metralhadora e magnum só existem no simulador (`PROPOSED` em `sim_main.gd`), fora do JSON.
- **Políticas:** *atira primeiro* — agarrado → empurra (sem fôlego: ataca quem agarra); vida < 50 → cura; senão atira no mais perto (tambor vazio recarrega 3); sem bala → arma branca a Perto. *Pé de cabra primeiro* (Ato I) — golpeia quem está a Perto (agarrado: golpeia quem agarra); atira só com 2+ infectados ou sem como golpear; com 1 só, espera ele chegar. Entre encontros: recarrega e cura fora da luta se vida < 65.

## 2. Metas por arma (do mais fraco ao mais forte)

Contra o comum (30 de vida, agarra 15). "Rodadas" contam a aproximação (~4 rodadas de 180 px até Perto): arma branca espera, arma de fogo atira desde o início. Simulação **sem curas**, arma sozinha. Rifle, metralhadora e magnum são **propostas** (atos futuros, fora do jogo).

| Arma (ato) | Números | Derruba comum | 1 comum: rodadas · vida perdida | 2 comuns: rodadas · vida perdida · morte | Munição |
|---|---|---|---|---|---|
| Pé de cabra (I) | 10, empurra 56 px e solta o agarrão, 0 fôlego | 3 golpes | meta 6–9 · 0–15 → **8,6 · 8** | meta: desespero, morte 15–35% → **10,7 · 70 · 24%** | — |
| Faca (II) | 15, sem empurrar, 25% de contra-ataque | 2 golpes | meta 5–7 · 15–30 → **6,4 · 26** | meta: desespero, morte 40–60% → **7,9 · 92 · 57%** | — |
| Pistola (I) | 15 (23 a Perto), tambor 6, recarga 3 | 2 tiros | meta 3–6 · 0–15, 3–5 balas → **4,1 · 1 · 3,9 balas** | meta 6–10 · 10–30 · ≤ 5%, 6–9 balas → **8,0 · 15 · 2% · 6,6** | Ato I: 24 |
| Rifle (II, proposta) | 30, carregador 5, recarga 1/rodada, barulho 260 px | 1 tiro | meta 2–4 · 0–5 → **2,2 · 0** | meta 4–6 · 0–10 → **4,3 · 2 · 0%** | escassa (~10) |
| Metralhadora (III, proposta) | rajada de 3 × 15 (3 balas), pente 30, barulho 300 px | 1 rajada (2 de 3 acertos) | meta 2–3 · 0, 4–6 balas → **2,0 · 0 · 4,8** | meta 3–5 · 0 → **3,5 · 0 · 0%**, 8,6 balas | gasta muito |
| Magnum (IV, proposta) | 50, tambor 6, recarga 3, empurra 40 px | 1 tiro | meta 2–3 · 0 → **2,1 · 0** | meta 3–5 · 0–5 → **4,1 · 2 · 0%** | rara (~6) |

Leitura:
- **Pé de cabra × faca (decisão 29):** o pé de cabra bate menos (3 golpes), mas cada acerto tira o comum do Perto (24 + 56 = 80 px; ele volta 40 e não agarra na mesma rodada): contra 1 comum só se apanha quando erra (8 de vida). A faca derruba em 2 golpes, mas o golpeado fica colado e ainda pode contra-atacar: 26 de vida contra 1 comum, 3× o pé de cabra. Contra 2, as duas são desespero.
- **Pistola** fecha as metas: 1 comum em ~4 balas e ~4 rodadas; 2 comuns em ~8 rodadas (era ~15).
- **Armas futuras** contra o comum ficam fáceis de propósito: o teste delas é contra os inimigos dos atos II–IV (colapsado 100 de vida: rifle 4 tiros, metralhadora ~3 rajadas, magnum 2 tiros). Validar quando esses atos tiverem inimigos e suprimento definidos.

## 3. Outros encontros (6 + 30 balas, 3 curativos, 1 kit; pé de cabra junto)

| Cenário | Vitória % | Morte % | Vida perdida | Balas | Golpes | Rodadas (máx) |
|---|---|---|---|---|---|---|
| 1 comum, pé de cabra primeiro | 100.0 | 0.0 | 8.3 | 0.00 | 3.56 | 8.55 (14) |
| 2 comuns, pé de cabra primeiro | 96.9 | 3.1 | 17.0 | 3.48 | 4.17 | 8.90 (14) |
| 2 comuns, atira primeiro | 99.9 | 0.1 | 10.1 | 6.61 | 0.00 | 8.41 (33) |
| comum + corredor, pé de cabra primeiro | 99.9 | 0.1 | 13.7 | 2.86 | 4.06 | 7.89 (16) |
| pé de cabra × incubação (posto: agitação 3, sem calma) | 100.0 | 0.0 | 3.4 | 0 | 2.33 | 5.33 (8) |
| incubação (agitação 2), sem atacar | 100.0 | 0.0 | 0.0 | 0 | 0 | 3.00 (3) |
| 2 comuns, agarrado atira à queima-roupa | 96.7 | 3.3 | 14.9 | 6.49 | 0 | 7.61 (16) |
| pistola 6 balas (sem arma branca) × 2 comuns | 57.4 | 42.6 | 42.6 | 5.76 | 0 | 13.52 (27) |

## 4. Ato I inteiro (1000 execuções)

Sequência: posto (incubação, só pé de cabra) → pistola → posto (2 comuns) → rua (1 comum) → rua (2 comuns) → rua (comum + corredor) → rua (1 comum). 9 inimigos. Suprimento após o posto: **24 balas**, 3 curativos, 1 kit.

| Política | Chega ao fim | Munição acaba | Balas | Golpes | Curas | Sobra (quem chega) |
|---|---|---|---|---|---|---|
| Pé de cabra primeiro | 93.1% | 0% | 9.6 | 21.3 | 1.25 | 14,2 balas · 1,75 curativo · 0,94 kit |
| Atira em tudo | 97.9% | 84.6% | 23.7 | 5.4 | 0.98 | 0,3 bala · 2,18 curativos · 0,90 kit |

Metas da seção 11 (pé de cabra primeiro faz o papel do "misto"):
- **Atira em tudo seca a munição ≥ 60%:** 85% ✔ (era 8–25%). Quem seca termina no pé de cabra.
- **Misto: morte < 10%** ✔ (6,9%); **curas ≤ 2** ✔ (1,25); **sobra 6–12 balas:** 14,2, um pouco acima — reforços pelo barulho (não simulados) devem gastar a diferença.
- Antes (T-027): ~70% chegava ao fim e a vida era o recurso que apertava; agora a bala aperta para quem atira em tudo, e o pé de cabra cobra vida de quem poupa bala.

## 5. Mudanças aplicadas (T-042) e porquê

| Número | Antes → depois | Porquê |
|---|---|---|
| `weapons.knife.damage` | 8 → 15 | Decisão 29: faca bate mais que o pé de cabra (2 golpes no comum). |
| `weapons.knife.counter_pct` (novo) | 25 | Decisão 29: faca expõe. Golpe (acertando ou não) em quem sobrevive e não está atordoado: 25% de contra-ataque na hora (dano dele; o comum agarra). `CombatRules.roll_counter`. |
| `weapons.crowbar.damage` | 15 → 10 | Decisão 29: menor dano (3 golpes no comum). |
| `weapons.crowbar.knockback_px` | 16 → 56 | Decisão 29: "empurra o infectado". 56 = empurrão; tira do Perto, então o acerto vale a vez do comum. Com 40 px, 2 comuns matavam 61%. |
| Pé de cabra solta o agarrão | regra nova | Golpe que acerta e empurra solta quem agarra (`CombatRules.releases_grab`). |
| `weapons.crowbar.stamina_cost` | 1 → 0 | A arma mais fraca não paga dois preços: com 1 de fôlego, pé de cabra × 2 comuns = 100% de morte (o fôlego acaba no 4º golpe). O fôlego fica para empurrar e fugir. |
| `weapons.pistol.damage` | 10 → 15 | 2 tiros por comum: 2 comuns caem de ~15 para ~8 rodadas (sugestão 3 do T-027), 1 comum fica em ~4 balas (meta 3–5). |
| `supply_act1.ammo` | 36 → 24 | Mesmo dano total do Ato I (36 × 10 = 24 × 15 = 360). Com 36, "atira em tudo" nunca secava (0–1%). |

**Não mudou:** dano do comum (15) e atordoamento do empurrão (1). Testados: comum 12 levaria o Ato I a ~98% de chegada (pouco medo); atordoamento 2 não encurtava as lutas. Ficam como reserva se o protótipo mostrar o Ato I duro demais.

## 6. Perguntas ao dono

1. **Munição do Ato I 36 → 24** muda o número do GDD 7 ("6 + ~30 = 36"). Aprova? (Alternativa: manter 36 e a pistola em 10, com lutas de 2 comuns em ~15 rodadas.)
2. A meta de **3–6 rodadas** vale só para 1 inimigo? Propus 6–10 para 2 comuns com pistola.
3. Contra-ataque da faca **acontece mesmo errando o golpe** (expor-se é chegar perto). Ok, ou só quando acerta?
4. Pé de cabra sem custo de fôlego: ok? (Com custo, só serve contra 1 infectado.)
