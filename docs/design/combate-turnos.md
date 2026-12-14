# Combate por turnos — proposta (T-001)

**Autor:** AG04 (Sistemas) · **Estado:** proposta para aprovação do dono · **Base:** decisão 10 (exploração em tempo real, combate por turnos no próprio cenário, sem trocar de tela).
**Fontes:** `docs/gdd.md` (1.3, 3–7), `docs/roteiro.md` (4, 6, 10), `docs/pesquisa/mercado-2026-12.md` (4, 5).

## 0. Resumo

- O jogo explora em tempo real. Quando um infectado alerta chega perto, ou quando o jogador atira, o tempo "trava" no mesmo cenário: mesma câmera, mesma luz, mesmos sons.
- Cada rodada: o jogador faz **1 ação**, depois todos os infectados agem juntos (em até 0,6 s). Sem grade: posições reais em pixels, lidas em 3 faixas de distância.
- Poucos números: o jogador tem **Vida e Mira** (sem fôlego, decisão 39); o infectado tem **Vida, Passo, Dano e um padrão**.
- A melhor jogada muitas vezes é sair da luta. Matar não dá recompensa.

## 1. Como o encontro começa

**Gatilho do modo turno:** um infectado **alerta** com linha de visão a até **110 px** do jogador, ou o jogador **atira** (ou mira um alvo, ver "ataque surpresa"). Entram na luta todos os infectados alertas a até **200 px**. Os que ficarem alertas depois (pelo barulho) entram quando cruzarem os 200 px.

| Início | Condição | Efeito |
|---|---|---|
| **Contato** | O jogador estava andando e com luz (lanterna ligada ou fonte de luz sobre ele) | O jogador age primeiro |
| **Emboscada** | O jogador estava **no escuro** (lanterna desligada e fora de qualquer luz) **ou correndo**, ou o infectado veio de fora da visão | Os infectados agem uma rodada antes. Quem chegar a Perto nessa rodada já **agarra** |
| **Ataque surpresa** | O jogador mira um infectado que **não está alerta** (vagando, agachado comendo) | O jogador age primeiro e o 1º tiro já conta como **Mirar** (+20) |
| **Fuga antes do contato** | Infectado alerta entre 110 e 200 px | Não entra em turno: é perseguição em tempo real. Se ele chegar a 110 px, começa como **Emboscada** (o jogador estava correndo) |

Dilema central: apagar a lanterna ajuda a passar despercebido (GDD 4.4), mas, se o jogador for notado mesmo assim, ele é emboscado.

**Fim do encontro:** nenhum infectado alerta a até 200 px por 1 rodada (derrubados, acalmados, despistados ou deixados para trás). O jogo volta ao tempo real sem transição.

## 2. Rodada e ações

**Ordem:** (emboscada: infectados) → jogador → Sarah (Ato II+) → infectados, do mais próximo ao mais distante → chegam reforços → próxima rodada.

**Faixas de distância** (anéis claros em volta do jogador):

| Faixa | Distância | Uso |
|---|---|---|
| Perto | até 40 px | Infectado ataca; jogador pode empurrar; tiro à queima-roupa |
| Médio | 40–110 px | Tiro normal |
| Longe | 110–200 px | Tiro difícil |

**Ações do jogador (1 por rodada):**

| Ação | O que faz | Custo | Barulho |
|---|---|---|---|
| **Atirar** | Tiro no alvo escolhido. Se acerta, empurra o alvo 16 px (exceto colapsado) | 1 bala | 200 px |
| **Mirar** | Respira e firma a mão: +20 de acerto no próximo tiro (perde-se se levar dano) | — | 0 |
| **Recarregar** | Revólver: põe até 3 balas no tambor | — | 0 |
| **Empurrar** | Só em alvo a Perto. Afasta até 56 px e atordoa 1 rodada (comum: 2, T-115; `push_stun`). Não atordoa quem estava atordoado na rodada anterior (decisão 55). Sem dano. Solta um agarrão | — | 40 px |
| **Recuar** | Anda até 48 px (o jogador arrasta um "fantasma" do destino; paredes e móveis contam) | — | 0 |
| **Item** | Curativo (+35), kit médico (+75), sinalizador (Ato II) | o item | 0 |
| **Lanterna** | Liga/desliga, ou aponta para um alvo (ilumina, mas irrita: estágio 1 +1 agitação; agachado acorda) | — | 0 |
| **Ficar quieto** | Só no escuro e sem ninguém a Perto. Cada infectado testa se perde o rastro: 50% a Médio, 80% a Longe. Quem perde vai ao último barulho | — | 0 |
| **Falar** | Só com estágio 1 e sem ter atirado nele: agitação −1 (ver 6) | — | 30 px |
| **Fugir** | Sai do modo turno correndo. Exige ninguém a Perto (atordoados não contam); vale também logo após um recuo que andou (≥ 12 px) ou um empurrão que atordoou; agarrado nunca foge (decisão 55). Quem estava na luta perde o rastro por 3 s (`flee_grace_s`); os demais alertas seguem perseguindo | — | 85 px |

**Agarrão:** infectado comum que ataca a Perto agarra. Enquanto agarrado, o jogador só pode **Empurrar** ou **Atirar à queima-roupa** nele; qualquer outra escolha leva +10 de dano automático.

**Sem fôlego (decisão 39):** empurrar, recuar e fugir não custam nada; o que limita é a vez gasta e o barulho. Fora da luta, correr não cansa, só faz barulho.

## 3. Atributos e fórmulas

**Protagonista:** Vida (100), Mira (nível 0 a 3, ver 8).
**Infectado:** Vida, Passo (px por rodada), Dano, Padrão (comportamento).
**Arma:** Dano, Tambor/pente, Recarga por rodada.

**Chance de acerto** (limitada entre 5% e 95%):

```
acerto = base_da_faixa + 20 (se Mirou) + 5 × Mira
         − 25 (alvo no escuro) − 15 (vida < 35: mãos tremendo)
base: Perto 85 · Médio 65 · Longe 40
```

"No escuro" = fora do cone da lanterna e de qualquer luz do cenário. Tiro no escuro ainda é possível (atirar em olhos vermelhos), mas ruim.

**Dano do jogador:** fixo pela arma. Perto (queima-roupa): ×1,5. Sem sorteio de dano: só o acerto é sorteado. Isso deixa cada luta legível ("faltam 2 tiros").

**Dano do infectado:** ataques a Perto **não erram**. O que decide é se ele chega. O colapsado é a exceção (sorteia o que faz, ver 5).

## 4. Recursos escassos e barulho

- **Munição:** cada bala conta. Recarga em rodadas (revólver: 3 por rodada) faz "recarregar com um infectado a Médio" ser uma decisão. Clique seco ao atirar sem bala gasta a rodada.
- **Cura:** curar gasta a rodada inteira. Curar a Perto de um comum = ser agarrado. Cura é para depois ou entre rodadas seguras.
- **Sem fome e sem sede** (roteiro e pesquisa): os únicos recursos são munição e cura.
- **Barulho chama a luta:** cada ação gera a onda de som do GDD 4.3 no mundo. Infectados fora da luta dentro do raio ficam alertas e caminham até a origem no ritmo deles (o comum leva ~4 rodadas para cruzar 200 px). Na borda da tela aparece a onda branca do gemido de quem vem, com um tracinho por rodada estimada até chegar.
- Consequência: 3 tiros num posto silencioso podem transformar 1 inimigo em 3. Recuar é silencioso; empurrar faz pouco barulho (40 px).

## 5. Inimigos

Intenção visível: infectados **iluminados** mostram um ícone da próxima ação (avançar, atacar, hesitar). No escuro, só os olhos quando gemem. **Luz é informação.**

| Inimigo | Est. | Vida | Passo | Dano | Padrão |
|---|---|---|---|---|---|
| Em incubação | 1 | 20 | 50 | 10 | Hesita. Agitação 0–3 (começa em 2). Agitação 3: ataca toda rodada. 1–2: alterna "treme/fala" e "avança/ataca". 0: acalmado (senta, encerra a luta para ele) |
| Comum | 2 | 30 | 40 | 15 + agarra | Avança reto até o jogador. Vira para qualquer barulho mais alto que o jogador (objeto, outro tiro) |
| Agachado | 2 | 30 | 0 → 50 | 20 no 1º bote, 15 depois | Fica comendo e **não entra** na luta. Acorda com: tiro a até 110 px, lanterna apontada nele ou jogador a Perto. Ao acordar, dá o bote na mesma rodada se estiver a Médio |
| Corredor | 2 | 20 | 110 | 12 | Rodada 1: grita (onda de 200 px). Depois: corre → ataca → salta 60 px para trás → corre. Empurrão atordoa 2 rodadas |
| Colapsado (exemplo) | 3 | 100 | 0, 40 ou 90 (sorteio) | 25 | Atos III–V. Sem ícone de intenção. Tiros não o empurram; empurrão não atordoa, só afasta. Espasmo: 1 em 3 rodadas fica parado (janela). Pode atacar a Médio num salto |

Vida em pontos equivale ao GDD 5 em tiros de revólver (10 por tiro): 2, 3, 3, 2 e 10.

## 6. Peso moral

- **Infectados são pessoas vivas.** O combate não pontua, não dá experiência por morte, não mostra contagem de abates.
- **Estágio 1 pode ser acalmado ou contornado:** "Falar" com a arma baixa reduz a agitação. Lanterna na cara, barulho perto ou mirar nele aumentam. Acalmado, ele senta e fica; o jogador pode voltar depois (gancho para documentos e cenas).
  - No **posto** (roteiro 7.4) o homem perde o controle por roteiro: "Falar" adia 1 rodada, mas não acalma. Lá o jogador ainda não tem arma; a cena ensina **Empurrar** e **Fugir**.
- **Agachado pode ser deixado em paz:** se o jogador não o provocar, ele não entra na luta mesmo com tiros longe.
- **Corpos ficam:** os derrubados permanecem no cenário, com um detalhe pessoal examinável (crachá, aliança, uniforme). Ver pergunta 3.
- Empurrar, recuar, ficar quieto e fugir nunca ferem ninguém e sempre estão disponíveis.

## 7. Sarah no grupo (Ato II+, esboço)

- Age depois do jogador e antes dos infectados. Vida 60. **Não atira** no início (roteiro: "ela conhece a cidade, ele tem as armas").
- Ações: **Iluminar** (lanterna dela num alvo: anula o −25 do escuro e mostra a intenção), **Distrair** (joga um objeto: onda de 120 px num ponto; 1 comum ou corredor vai até lá; 1 vez por encontro), **Puxar** (solta o jogador de um agarrão sem gastar a vez dele), **Guiar** (em área que ela conhece, Fugir não gera emboscada no reencontro).
- Infectados atacam quem está mais perto. Proteger Sarah vira parte da decisão (empurrar quem vai nela, recuar junto).
- Se a vida dela zerar: ver pergunta 4. O destino dela no roteiro não é afetado por este sistema.

## 8. Progressão: ele aprende, não vira herói

- **Aprendizado por encontros sobrevividos**, qualquer que seja o desfecho (fuga, contorno, calma ou derrubada). Matar não acelera nada.
- A cada 3 encontros sobrevividos, ele ganha **1 aprendizado** da trilha fixa, com uma frase curta no HUD ("Ele já não fecha os olhos ao atirar."):

| Nº | Aprendizado | Efeito | Previsão |
|---|---|---|---|
| 1 | Mão mais firme | Mira 1 (+5) | Fim do Ato I |
| 2 | Recarga sem olhar | Revólver: 4 balas por rodada; outras armas: −1 rodada quando a recarga leva 2 | Ato II |
| 3 | Empurrão com o ombro | Empurrão atordoa +1 rodada (T-115: o comum já fica 2) | Ato III |
| 4 | Mão mais firme II | Mira 2 (+10) | Ato IV |

- Teto baixo: Mira máxima 3 (+15) no fim do jogo; nenhum tiro múltiplo, nenhum ataque especial. Medo continua: "mãos tremendo" (−15) vale até o fim.

## 9. Tensão de terror no turno

O que impede o combate de ficar burocrático:

1. **O mundo não para:** chuva, gemidos e ondas de som continuam entre as rodadas. Reforços chegam pelo barulho e aparecem na borda da tela.
2. **Luz é informação:** sem luz, não se sabe o que o infectado fará; com luz, ele é visto, mas também vê.
3. **Rodadas rápidas:** infectados agem juntos em até 0,6 s; sem menus longos, sem troca de câmera. Alvo: **3 a 6 rodadas por encontro**.
4. **Perda de controle:** o agarrão tira opções; vida abaixo de 35 traz batimento, bordas escuras e mãos tremendo.
5. **Munição contada à vista:** tambor no HUD, clique seco, recarga que custa rodadas.
6. **Imprevisto controlado:** comuns são previsíveis (para o jogador planejar); corredor e colapsado quebram o plano.
7. **Sem vitória limpa:** sem pontos, corpos com nomes, silêncio depois.
8. **Feedback forte** (pesquisa, sugestão 11): tiro com peso, tremor, recuo de câmera e som cheio; empurrão com impacto.

## 10. Controles e mudanças no GDD

| Ação | PC | Celular |
|---|---|---|
| Escolher alvo | Passar o mouse / clique no infectado; Tab alterna | Tocar no infectado |
| Atirar | Clique esquerdo | Botão ATIRAR (grande) |
| Mirar | Clique direito | Botão MIRAR |
| Empurrar / Falar (contextual) | E ou Espaço | Botão USAR (muda o ícone) |
| Recuar | WASD move o fantasma; Enter ou clique confirma | Joystick esquerdo arrasta o fantasma; soltar confirma |
| Recarregar | R | Botão RECAR. |
| Curar / item | Q (cura) · 1–3 (itens) | Botão CURA · segurar abre itens |
| Lanterna | F (clique no alvo para apontar) | Botão LUZ |
| Ficar quieto | C | Botão QUIETO (só aparece quando possível) |
| Fugir | Shift | Botão FUGIR (só aparece quando possível) |

Botões indisponíveis somem em vez de ficar cinza (menos poluição no celular). Chance de acerto aparece na mira (ver pergunta 2).

**Seções do GDD a alterar** (pelo líder, após aprovação):
- 1.3 (pilar 3: citar empurrão, fuga e calma como ferramentas); 2 (loop: "enfrentar" = combate por turnos).
- 3 Controles (tabela do modo turno); 4.1 (fôlego: removido pela decisão 39); 4.3 (barulho por ação e reforços); 4.4 (gatilho do combate, emboscada, Ficar quieto).
- 4.5 Combate (reescrever: turnos, faixas, fórmulas, agarrão; "dispersão" vira chance de acerto; empurrão em rodadas).
- 4.6 Vida e cura (cura gasta a rodada; remover invencibilidade breve).
- 5 Inimigos (colunas Passo, Dano, Padrão; vida em pontos); 6 Armas (dano e recarga por rodada).
- 7 Level design (posto e ruas como encontros por turno; mecânicas ensinadas); 8.5 Interface (anéis, intenção, tambor, botões contextuais).
- 9 Áudio (sons de rodada, aviso de reforço); 13 Riscos (novo: combate burocrático/lento); 14 Pendências (perguntas abaixo).

## 11. Números iniciais do Ato I e validação

**Protagonista:** Vida 100 · Mira 0 · Recuar 48 px.

| Arma/item | Dano | Capacidade | Recarga | Alcance | Barulho |
|---|---|---|---|---|---|
| Revólver | 10 (15 a Perto) | 6 | 3 balas/rodada | 200 px | 200 px |
| Empurrão | 0 | — | — | 40 px | 40 px |
| Curativo / Kit médico | +35 / +75 | — | 1 rodada | — | 0 |

Esboço fora do Ato I (para coerência, sem validar): pistola 8 de dano, pente 12, recarga completa em 1 rodada; escopeta 25 a Perto / 12 a Médio / 0 a Longe, empurra 32 px, recarga 2 por rodada; rifle 30, atravessa alvos; sinalizador: infectados a até 110 px recuam por 2 rodadas.

**Recursos do Ato I (GDD 7):** 6 balas carregadas + ~30 de reserva = 36; 3 curativos; 1 kit médico.
**Inimigos do Ato I:** posto (1 incubação por roteiro, 2 comuns) e ruas (4–6 comuns, 1 corredor) = até 9 inimigos.
**Conta de bolso:** derrubar todos a Médio pede ~26 acertos; com ~65–70% de acerto são ~37–40 balas. Ou seja, **não dá para derrubar todos** com 36, como pede o GDD 4.5. Quem foge ou contorna 1/3 dos encontros sobra com ~8–12 balas.

**Validação por simulação (próxima task):**
- Regras em um só lugar (`src/systems/combat_rules.gd`) e números em `data/combate_ato1.json`; o simulador (`scripts/sim/combate_sim.gd`, Godot sem tela) usa o mesmo código do jogo.
- Políticas de jogador simuladas: "atira em tudo", "misto" (foge/contorna 1/3, mira antes de atirar a Longe) e "cauteloso" (só atira a Perto/Médio).
- 10.000 execuções por encontro e do Ato I inteiro. Metas:

| Métrica | Meta |
|---|---|
| Rodadas por encontro | 3 a 6 |
| 1 comum, política "atira": balas / dano recebido | 3–5 balas / 0–15 |
| Ato I, "atira em tudo": acaba a munição antes do último encontro | ≥ 60% das execuções |
| Ato I, "misto": balas que sobram / curas usadas | 6–12 / ≤ 2 |
| Ato I, "misto": morte | < 10% |
| Ficar quieto com 1 comum a Médio, no escuro | funciona ~1 em 2 |

Ajustes previstos se falhar: primeiro munição de reserva e passo do comum; depois a base de acerto. Dano e vida ficam fixos (amarrados ao GDD 5).

## 12. Perguntas ao dono

1. **Tempo para decidir a rodada?** (a) Sem tempo; (b) 8 s fixos, senão ele "hesita" e perde a rodada; (c) sem tempo por padrão, com opção "rodada com tempo" nos ajustes. **Recomendo (c):** o celular pede calma, e a tensão já vem do mundo que não para.
2. **Como mostrar a chance de acerto?** (a) Número em %; (b) 3 níveis na cor da mira (firme, incerto, difícil); (c) não mostrar. **Recomendo (b):** pessoa comum não calcula, e é legível no celular.
3. **O que acontece com o infectado derrubado?** (a) Morre e o corpo fica, com um detalhe pessoal examinável; (b) fica caído, gemendo, sem voltar a lutar; (c) o corpo some. **Recomendo (a):** reforça o peso moral e reaproveita o sistema de documentos.
4. **Se a vida de Sarah zerar?** (a) Fim de jogo; (b) ela cai ferida e o jogador tem 2 rodadas para socorrê-la (ação Item nela), senão fim de jogo; (c) ela não pode ser atingida. **Recomendo (b):** cria tensão sem decidir o destino dela fora do roteiro.
5. **Como ele aprende?** (a) Por encontros sobrevividos, qualquer desfecho; (b) só por marcos de roteiro; (c) pelo uso (atirar melhora a mira). **Recomendo (a):** não premia matar e ainda dá sensação de avanço.

## Consistência com a bíblia

- Pessoa comum: sem corpo a corpo, sem habilidades especiais, aprendizado lento com teto baixo.
- Infectados vivos: sem recompensa por mortes, estágio 1 acalmável, agachado deixável, corpos com identidade.
- Sem fome nem sede; sem barra de infecção (contágio continua só como evento de roteiro).
- Posto do Ato I segue o roteiro 7.4: ataque do homem ferido, empurrão, fuga, revólver no caixa.

## 13. Implementação (T-003): desvios e acréscimos

Código: `src/systems/combat_rules.gd` (regras), `src/systems/combat_data.gd` + `data/combate_ato1.json` (números). Decisões 12–14 do dono valem sobre este documento.
- **Cores da mira (decisão 13):** firme ≥ 75%, incerto 50–74%, difícil < 50%.
- **Fora de alcance** (> 200 px): chance 0 e dano 0 (o piso de 5% só vale dentro das faixas).
- **Parada ao chegar:** o atacante para a 24 px do jogador (`CONTACT_PX`); empurrão de 56 px leva o comum a 80 px (1 rodada de folga).
- **Emboscada:** qualquer inimigo que chegue a Perto na rodada de emboscada já ataca (o comum agarra).
- **Comum:** a Perto segue agarrando mesmo com barulho mais alto; fora de Perto vai ao barulho.
- **Em incubação (agitação 1–2):** rodada ímpar hesita, par avança/ataca. Agitação 0 é definitiva (sentado). Atirar nele também soma +1.
- **Agachado:** ao acordar dá o bote a Perto ou Médio (20 de dano); a Longe só anda.
- **Corredor:** depois de atacar, salta 60 px para trás; o ciclo segue pela distância.
- **Colapsado:** o espasmo "1 em 3" é o sorteio de passo 0 (hesita). Salta e ataca a Médio só quando o sorteio dá 90.
- **Agarrão:** penalidade de +10 fica em `GRAB_PENALTY`; aplicar é do código da luta.

## 14. Cura e corpo a corpo (M2: T-022, T-023; M3: T-042, T-043; decisões 21, 23, 25, 27, 28, 29)

**Cura (decisão 21):** só por itens. Curativo +35, kit médico +75, sem passar de 100 (`CombatRules.heal`).
- **Na luta:** ação Item gasta a vez; agarrado, leva os +10 da penalidade (a cura vem antes, então curar agarrado rende 25 líquidos com curativo). Padrão: curativo antes do kit.
- **Fora da luta:** tecla Q (`heal`) cura na hora, sem custo de tempo (`Player.use_item`). Porquê: a tensão está em ter o item, não em achar uma hora segura para usá-lo.
- **Inventário:** `resources` é a sala de teste (2 curativos, 1 kit). O Ato I começa vazio e **sem arma** (`start_act1`: 0 curativos, 0 kit, nenhuma arma; decisão 28); os 3 curativos, o kit e as armas do Ato I (pé de cabra na Floresta, pistola no Posto) ficam espalhados pelo mapa (`supply_act1`). Faca não está no Ato I (entra no Ato II). A sala de teste tem faca, pé de cabra e pistola.

**Corpo a corpo (decisão 23; o GDD 4.5/4.7 "sem corpo a corpo / pé de cabra não é arma" muda no M2). Números da T-042 (decisão 29; relatório em `equilibrio-m2.md`):**

| Arma | Dano | Alcance | Barulho | Munição | Empurra | Especial |
|---|---|---|---|---|---|---|
| Pé de cabra (Ato I, Floresta; segue ferramenta) | 10 | Perto (40 px) | 40 px | — | 56 px | acerto solta o agarrão |
| Faca (Ato II) | 15 | Perto (40 px) | 20 px | — | 0 | 25% de contra-ataque |
| Pistola (Ato I, Posto; arma de fogo) | 15 (23 a Perto) | 200 px | 200 px | 1 | 16 px | — |

- **Pé de cabra (decisão 29):** a arma mais fraca (3 golpes no comum), mas o acerto empurra 56 px, como o empurrão, sem atordoar: do contato (24 px) vai a 80 px, fora do Perto, e o comum gasta a vez dele voltando. Se quem levou o golpe estava agarrando, solta (`CombatRules.releases_grab`; `info.released`). Contra 1 comum só se apanha quando erra; contra 2, o outro chega.
- **Faca (decisão 29):** bate mais (2 golpes no comum), não empurra e **expõe**: a cada golpe (acertando ou não) em quem sobrevive e não está atordoado, 25% (`counter_pct`) de contra-ataque na hora — o jogador leva o dano do infectado e, se ele agarra, fica agarrado (`CombatRules.roll_counter`; `info.counter` = dano). Depois o infectado ainda age na vez dele. Quase silenciosa.
- **Pistola:** 2 tiros por comum a qualquer distância (T-042: era 10; com 10, luta contra 2 comuns levava ~15 rodadas). Munição do Ato I baixa de 36 para 24 (mesmo dano total; pergunta ao dono).
- **Acerto:** mesma tabela do tiro a Perto (85%, escuro −25, tremendo −15, Mirar +20 no clássico).
- **Arma em mãos (decisões 25 e 27):** Atacar (`shoot`) usa `Player.equipped`. Trocar (`Player.equip`) é livre: não gasta a vez, vale na luta e fora dela. **Sem arma em mãos** (`equipped` vazio; `equip(&"")` guarda a arma): Atacar indisponível (motivo `no_weapon`), sem Mirar; Recarregar só com a pistola no inventário (senão `no_weapon`); sobram Empurrar, Item e Fugir (no clássico também Recuar, Lanterna, Quieto, Falar). Com arma branca em mãos, Atacar só a Perto (motivo `nobody_near`/`far`), não recarrega nem dá clique seco; o tiro segue igual.
- **Agarrado:** golpear quem agarra não leva penalidade (como atirar à queima-roupa). Golpe conta como ataque: estágio 1 golpeado não aceita mais Falar.
- **Nomes (T-043, decisão 28):** o revólver virou pistola (`weapons.pistol`, "PISTOLA").
- **Metas por arma (T-042):** tabela do pé de cabra à magnum (rifle, metralhadora e magnum só como proposta, fora do jogo) em `equilibrio-m2.md` seção 2.
