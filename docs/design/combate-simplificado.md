# Combate simplificado — proposta (T-032)

**Autor:** AG04 (Sistemas) · **Estado:** proposta para o dono ver no protótipo (T-033) · **Base:** `combate-turnos.md` (T-001/T-003), decisões 10–14 e 23.
**Problema (teste do dono):** entrada no turno confusa, ações demais, anéis e cores de distância difíceis, intenção do inimigo pouco clara, ordem das ações invisível, HP do inimigo invisível.
**Ideia:** manter as regras que já funcionam (acerto, dano, agarrão, padrões dos infectados) e cortar o que o jogador precisa **ler e escolher**.

## 1. Entrada e saída do turno

- **Entrada:** o mundo congela (`set_frozen`), a tela escurece 30% nas bordas e aparece **"COMBATE!"** grande no centro por 1 s (som seco + batida). Se for emboscada: **"EMBOSCADA!"** em vermelho, e a fila (item 2) já começa com o infectado.
- Durante o banner nada responde ao toque; depois aparecem a fila e os 4 botões. Não existe turno "sem aviso".
- **Saída:** banner curto de 0,8 s com o resultado: **"ESCAPOU"**, **"SILÊNCIO"** (todos caídos ou acalmados) ou **"PERDEU O RASTRO"**. As bordas clareiam e o tempo real volta.

## 2. Ordem visível: fila de retratos

- Faixa no topo, centro: retratos 16×16 da ordem da rodada, da esquerda para a direita. **O da vez** fica maior, com moldura clara; os seguintes, menores e escuros.
- Ordem: (emboscada: infectados) → jogador → infectados do mais perto ao mais longe (igual ao atual). Reforço entra no fim da fila com um "+" piscando.
- **Infectados passam a agir um de cada vez** (~0,35 s cada, em vez de todos juntos em 0,6 s): o retrato acende, a intenção dele pisca e a ação acontece. É isso que torna a ordem legível.
- Caído ou acalmado: retrato some da fila com um corte.

## 3. HP do infectado

- Barra sobre a cabeça de **todo infectado na luta**, dividida em **gomos de 10 HP** (1 gomo = 1 tiro de revólver a Médio): comum 3 gomos, incubação 2, corredor 2, colapsado 10 (barra fina). Assim se lê "faltam 2 tiros" sem número.
- No escuro a barra aparece também (o dono pediu HP visível); a luz continua mandando na intenção (item 6).

## 4. Só 4 ações: Atacar, Empurrar, Item, Fugir

| Ação | Faz | Quando aparece |
|---|---|---|
| **Atacar** | Tiro no alvo selecionado (regras atuais). **Tambor vazio:** o botão vira **"Recarregar"** e gasta a vez | Sempre (se há alvo) |
| **Empurrar** | Igual ao atual: afasta 56 px, atordoa, solta agarrão, 1 fôlego | Só com alguém a Perto |
| **Item** | Abre 2 ícones (curativo / kit). Toque usa e gasta a vez | Se há item e vida < máx. |
| **Fugir** | Sai do turno correndo (regras atuais: ninguém a Perto, fôlego ≥ 1) | Só quando possível |

Botões indisponíveis **não somem**: ficam apagados com 1 palavra do motivo ("longe", "sem fôlego", "ninguém perto"), para o jogador aprender a regra.

**O que acontece com as outras:**

| Ação atual | Destino |
|---|---|
| Mirar | **Sai.** O +20 some; a cor da mira já mostra a chance. Mira por nível (aprendizado) continua |
| Recarregar | **Funde** com Atacar (tambor vazio). Fora da luta, recarga automática como hoje |
| Recuar | **Sai.** Abrir distância é com Empurrar; sair é com Fugir. Remove o "fantasma" |
| Lanterna | **Automática:** se ligada, aponta sozinha para o alvo selecionado (ilumina e irrita, regra atual). Ligar/desligar só na exploração |
| Ficar quieto | **Sai do turno.** Esconder-se fica na exploração (apagar a lanterna antes do contato) |
| Falar | **Vira automático:** em incubação, cada rodada em que o jogador **não ataca nem ilumina** esse infectado, agitação −1. A palavra "CALMA" aparece sobre ele |
| Corpo a corpo (decisão 23) | Fica para o M2: Atacar usa a arma em mãos (troca fora da vez). Ver pergunta 2 |

**Agarrado:** banner "AGARRADO!" sobre o jogador; só Atacar (queima-roupa) e Empurrar ficam acesos; Item continua com a penalidade +10 atual.

## 5. Alvo e distância

- **Alvo:** toque/clique no infectado. Selecionado ganha **contorno branco piscante + seta acima**; sem toque, o alvo padrão é o mais perto. Tab (PC) alterna.
- **Anéis saem** (e o "fantasma" do recuo). A distância continua nas regras (3 faixas), mas o jogador só vê o efeito:
  - **Cor da mira** no alvo (decisão 13: firme/incerto/difícil). Longe = quase sempre "difícil".
  - **Perto** = infectado com o ícone de mão "ao alcance" e o botão Empurrar aceso.
  - **Fora de alcance** (> 200 px): mira cinza e Atacar apagado com "longe".

## 6. Intenção do inimigo

Ícone + **1 palavra** sobre a cabeça (acima da barra de HP), cor pelo perigo:

| Intenção | Palavra | Cor |
|---|---|---|
| advance | AVANÇA | laranja |
| attack / grab | ATACA / AGARRA | vermelho |
| hesitate | HESITA | cinza |
| scream | GRITA | laranja |
| leap_back | RECUA | cinza |
| sit / calmo | CALMA | verde |
| no escuro / colapsado | **?** | branco |

Regra atual mantida: só infectado **iluminado** mostra intenção; no escuro, "?" ("luz é informação").

## 7. Feedback

- **Números subindo** sobre quem levou dano: "−10" (branco), "−15" queima-roupa (amarelo), "−15" no jogador (vermelho). Erro: "ERROU" cinza.
- **1 linha de resultado** embaixo, 1,5 s: "Acertou. Faltam 2." · "Errou." · "Empurrado. Atordoado." · "Ele te agarrou!" · "Curativo: +35."
- Mantém tremor, recuo de câmera e som (T-001, item 9.8). Gomo da barra que cai pisca 2 vezes.

## 8. O que muda no código

| Parte | Regras (`combat_rules` / `turn_controller`) | UI (`src/ui/`) | Dados |
|---|---|---|---|
| Modo | `TurnController.mode` (`&"classic"` / `&"simple"`); `available_actions()` filtra para `shoot, push, item, flee` (+`reload` no lugar de `shoot` com tambor vazio) no simples | Lê `turn.mode` e escolhe layout | — |
| Ordem | Fase inimiga sequencial no simples; novo `turn_order() -> Array` e `signal actor_started(actor)` | Fila de retratos | — |
| Mirar/Recuar/Quieto | Não aparecem no simples (código fica para o clássico) | Remove botões e fantasma no simples | — |
| Lanterna auto | `do_action` aplica "lanterna no alvo" ao atacar se ligada | — | — |
| Falar auto | Fim da rodada: agitação −1 em incubação não atacada/iluminada | Palavra CALMA | — |
| Resultado | `action_resolved(info)` passa a ter sempre `target`, `hit`, `damage`, `text_key` (já tem quase tudo) | Números e linha de resultado | chaves em `data/i18n/` |
| HP/intenção | Nada novo: `e.hp`, `stats.hp`, `intent_for()` já existem | Barra em gomos e palavra em `world_marks.gd` | chaves em `data/i18n/` |
| Anéis | `turn_overlay.gd` não desenha anéis/fantasma no simples | `world_marks.gd` idem | — |
| Entrada/saída | `encounter_started/ended` já existem | Banners COMBATE!/EMBOSCADA!/resultado | chaves em `data/i18n/` |

`combat_rules.gd` **não muda** (no simples, `hit_chance(..., aimed=false, ...)`). `data/combate_ato1.json` só ganhou `encounter.trigger_px`/`join_px` na T-035 (item 10).

**Plano da T-033 (protótipo com alternância na sala de teste):**
- **Alternância:** tecla **F3** e botão "MODO" no canto (toque) trocam clássico ↔ simples **fora da luta**; o modo aparece no canto ("COMBATE: NOVO/ATUAL"). Começa no simples.
- **AG01 (Gameplay)** — só `src/match/` e `tests/match/`: `mode` e filtro de ações; fase inimiga sequencial + `actor_started` + `turn_order()`; lanterna e "falar" automáticos; `info` completo; F3 em `test_room.gd` (`set_combat_mode()`); `turn_overlay.gd` sem anéis no simples; testes dos dois modos.
- **AG02 (UI)** — só `src/ui/`, `tests/ui/` e `data/i18n/`: banners de entrada/saída; fila de retratos; barra em gomos; intenção com palavra; números e linha de resultado; 4 botões com motivo quando apagados; botão MODO; sem anéis/fantasma no simples; testes.
- **Contrato** (fixado aqui para trabalharem em paralelo, sem arquivo em comum): `turn.mode`, `room.set_combat_mode(mode)`, `turn.turn_order()`, `signal actor_started(actor)`, campos de `info` do item 8. O AG02 usa um dublê até o AG01 entregar; integração e QA (AG03) no fim.

## 9. Esboço: tela de turno, 844×390 deitado (~468×216 internos)

```
+--------------------------------------------------------------------------+
| [♥■■■■■■■□□]  ...4 fôlego          [@]>[c]>[c]>[i]          COMBATE: NOVO |
|                                    VEZ  depois                  ●●●●●○ 30|
|                                                                          |
|                   ATACA                       ? (escuro)                 |
|                   [■■■]                       [■■□]                      |
|                    (c)  ← contorno + seta      (c)                       |
|                      \                                                   |
|                      -10        @  jogador          AVANÇA               |
|                                                      [■■]                |
|                                                       (i)                |
|                                                                          |
|                  Acertou. Faltam 2.                                      |
|                                                                          |
|  [Item]                              [Empurrar] [Fugir]  [  ATACAR  ]    |
|                                                 longe                    |
+--------------------------------------------------------------------------+
  @ jogador · (c) comum · (i) incubação · [■■□] HP em gomos · ●●●●●○ tambor
  Fila no topo: retrato grande = vez atual. Mira do alvo na cor do acerto.
```

Polegar direito: Atacar (grande) e Empurrar; esquerdo: Item. Fugir apagado mostra o motivo embaixo.

## 10. Distância de abertura e câmera (T-035, pedido do dono)

- **Gatilho:** o turno abre a **180 px** (antes 110), perto do alcance do revólver (200). `trigger_px` e `join_px` (200) saem do código e vão para `data/combate_ato1.json` → `encounter`; `Perception.configure()` lê na sala.
- **Faixas e chance (sem mudança):** Perto ≤ 40, Médio ≤ 110, Longe ≤ 200; base 85/65/40 (decisão 25: Longe sem Mirar fica ~40%). Agora o encontro começa a **Longe**, e a distância passa a contar.
- **Conta do comum (passo 40, para a 24 px):** 180 → 140 → 100 → 60 → 24 → agarra: **4 rodadas para chegar** (antes, a 110 px, 2). O jogador atira **5 vezes** antes do agarrão (antes 3): 2 a Longe (40%), 2 a Médio (65%), 1 a Perto (85%, dano 15); dano esperado ~34 para 30 de HP, com luz no alvo. No escuro (−25) a Longe cai a 15%, o que reforça "luz é informação".
- **Câmera:** zoom **0.8** em `data/camera.json` (`CameraConfig`), mostra ~25% a mais (468×216 → ~585×270 de mundo). Chuva ajustada ao zoom; lanterna e luzes são do mundo e não mudam.

## 11. Perguntas ao dono

1. Botões indisponíveis: **apagados com motivo** (recomendo, ensina a regra) ou somem como hoje?
2. Faca (decisão 23) no simples: **Atacar usa a arma em mãos** (recomendo) ou Atacar a Perto usa a faca sozinho?
3. HP do infectado também **no escuro** (recomendo, foi o pedido) ou só iluminado?
4. Sem Mirar, o acerto a Longe cai (~40%). Manter assim (recomendo: incentiva fugir) ou subir a base a Longe para 50?
