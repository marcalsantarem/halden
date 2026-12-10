# QA do M2 (T-030, BRF-047)

**Agente:** AG03 (QA) · **Data:** 2026-12-10 · **Base:** `dev` em `c78d4af` (código). Os commits de arte do AG08 feitos em paralelo (até `7d058e8`) só mexem em `assets/`, `art-source/`, `scripts/art/` e `docs/`; nada em `src/` nem em `data/`.

## Veredito: **passa com ressalvas**

O escopo do M2 está no jogo e funciona no navegador, no PC e no toque, nos dois modos do menu: cura por itens, pé de cabra e pistola, troca de arma livre, checkpoint com CONTINUAR, infectados contornando paredes, RECAR. só com arma de fogo e a sala isométrica completa. Nada quebra o jogo. Uma ressalva (G1) vale corrigir **antes de fechar o M2**: ao sair do isométrico pelo MENU, o menu aparece torto, e o dono vai ver isso no primeiro teste.

## Números

| Item | Valor |
|---|---|
| Suíte (`scripts/test.sh`, rodada uma vez) | **248 testes: 248 passaram, 0 falharam** (eram 158 no fim do M1) |
| Build web (`scripts/build_web.sh`) | ok, Godot 4.7.2, sem threads, PWA gerado |
| `build/web/` | **39 MB** (`index.wasm` 39,5 MB; `index.pck` 344 KB; `index.js` 280 KB) |
| Simulador (`scripts/simular.sh`, N=1000, semente 20261210) | ok. Ato I com 36 balas (decisão 31): chega ao fim 93,1% (pé de cabra primeiro) e 98,7% (atira em tudo); a munição acaba em 0,0% e 0,6% das execuções. Relatório completo em `docs/qa/m2/simulacao.txt` |
| Console do navegador | nenhum erro nas 3 sessões; só os avisos de desempenho do WebGL (swiftshader) |

## Escopo do M2

| Item | Resultado |
|---|---|
| T-022 cura (decisão 21) | ok: na luta, Q abre "1 CURATIVO +35 ×2 / 2 KIT +75 ×1" e a tecla 2 usa o kit direto, gastando a vez; fora da luta, Q cura +35 (captura 11). Vida cheia: a cura fica no teto (85 → 100). Ver G3 |
| T-023 e T-042 corpo a corpo (decisão 29) | ok: com o pé de cabra o corredor cai com 2 golpes de −10; com arma branca a dica diz "CLIQUE ATACA" e longe não aparece botão de ataque (captura 05). Os números do simulador batem com o GDD 6 |
| T-024 checkpoint, CONTINUAR e RECOMEÇAR | ok: "VOCÊ CAIU" com CONTINUAR/RECOMEÇAR (teclado e toque); CONTINUAR volta ao início com a vida, os itens e a munição do checkpoint (capturas 07, 08, 14 e 15). RECOMEÇAR não foi tocado |
| T-025 contornar paredes | ok: o comum do outro lado da parede foi pela abertura até o jogador, no turno e na exploração (iPhone, rodadas 5 a 8) |
| T-043 pistola, Ato I sem faca (decisão 28) | ok nos dados e no simulador (`start_act1` sem arma; suprimento pé de cabra + pistola). A sala de teste segue com as 3 armas (`resources`), o que está certo para teste. Ver G4 |
| Decisão 27 troca livre | ok: X no PC e ARMA no toque trocam no meio da rodada sem gastar a vez ("EM MÃOS: FACA", rodada 1 continua) |
| T-028 RECAR. | ok: com faca e pé de cabra não há RECAR. (toque) nem "R RECARREGA" (dica do PC); com a pistola, RECAR. aparece com o tambor incompleto |
| T-044 SEM ARMA | **não visto no jogo**: a sala de teste começa com a pistola em mãos. Só os testes cobrem |
| T-047 menu e MENU | ok no 2D; no iso o menu volta torto (G1). O primeiro clique depois de entrar pelo menu não conta (G2) |
| T-045/T-046/T-048 sala iso | ok: projeção 2:1, paredes à frente transparentes (captura 12), 8 direções, controle pela tela (D anda para a direita na tela; S+A segue a parede), lanterna segue o mouse e sai da mão, anéis em elipse, enquadramento do encontro, mira em 3 cores |
| T-029 GDD 1.1 | duas contradições com o jogo (G5) |

## O que foi jogado (Chromium com Playwright, build local)

- **1280×720 (mouse e teclado), isométrico:** menu, exploração, lanterna (mouse e F), andar pela tela, contato ("RODADA 1 · SUA VEZ"), Mirar (DIFÍCIL → INCERTO → FIRME), Atirar com a pistola até "ACERTOU · CAIU", tiro no vazio ("TIRO"), troca X (faca → pé de cabra → pistola), luta com pé de cabra contra o corredor, emboscada ("EMBOSCADA! ELES AGEM ANTES"), agarrão (−15), cura com curativo agarrado, morte, CONTINUAR, MENU.
- **1280×720, 2D:** ataque surpresa pelo botão direito, tiros, agarrão até "VIDA BAIXA", kit pela tecla 2, recarga automática, cura fora da luta, MENU.
- **844×390 (toque emulado, DPR 3), isométrico:** menu por toque, joystick esquerdo, toque no infectado (ataque surpresa), ARMA na luta, ATIRAR, LUZ, morte por toque, CONTINUAR, MENU.
- **iPhone 14 Pro emulado (UA do iPhone, área segura 59/59/21):** em pé mostra "gire o aparelho"; deitado, o canvas fica na área segura (734×372); iso com joystick esquerdo, joystick direito (tiro e emboscada), botões do turno dentro da área segura (captura 16).

## Achados

| Id | Grav. | Achado | Onde |
|---|---|---|---|
| G1 | **ressalva (corrigir no M2)** | Ao apertar MENU no **isométrico**, o menu aparece **inclinado e cortado** (título, botões e dica projetados em losango, captura 09). Os botões continuam respondendo nos lugares certos, mas invisíveis. Acontece no PC e no toque, sempre. Causa: a câmera iso grava a projeção na `canvas_transform` do viewport, e ninguém a desfaz ao trocar de cena; o menu não tem câmera e herda a projeção. Do 2D funciona porque o `Camera2D` desfaz a sua | `src/match/iso/iso_camera.gd:49`; `src/ui/menu.gd:30` (o `_ready` não zera a `canvas_transform`); saída em `src/ui/game_ui.gd:163-167` |
| G2 | baixa | No navegador, o **1º clique** depois de entrar na sala pelo menu é engolido pela proteção de foco, mesmo com a página já focada pelo clique no menu: o MENU precisa de 2 cliques, e o 1º tiro não sai. A proteção recomeça a cada cena nova | `src/ui/game_ui.gd:60` (`focus_guard` começa `true` em toda cena) |
| G3 | baixa | Na luta, o número da cura e o do golpe do infectado aparecem **no mesmo ponto** sobre o jogador (+15 verde e −15 vermelho sobrepostos, ilegíveis). A mensagem do topo também só mostra o golpe | `src/ui/game_ui.gd:384-388` |
| G4 | baixa | A pistola ainda aparece como **revólver** no HUD (tambor de 6 câmaras em círculo) e na mensagem "+{n} NO TAMBOR" | `src/ui/hud_view.gd:147`; `data/i18n/ui_pt_BR.json:51` |
| G5 | ressalva (doc) | O **GDD 1.1 contradiz o jogo** em dois pontos: (a) troca de arma com "1, 2 ou roda do mouse", mas o jogo usa **X** ou a roda, e 1–3 são itens; (b) "F3 ou o botão MODO" troca o modo de combate, mas o botão MODO saiu (T-041/T-047) e hoje só o F3 troca, sem nenhum jeito no toque. Também cita "teclas numéricas" para as ações da luta, que hoje só valem na depuração | `docs/gdd.md:58`, `:66`, `:107`; `src/ui/game_ui.gd:29` |
| G6 | baixa | No clássico, ação indisponível mostra só "ATACAR: AGORA NÃO" (ex.: pé de cabra com o alvo a Médio), sem o motivo ("longe"). O GDD 3 diz "apagadas com o motivo" | `src/ui/game_ui.gd:437` |
| N1 | nota | O menu abre com **2D** selecionado e à esquerda, mas o iso é a visão oficial (decisão 32) | `src/ui/menu.gd:9`, `:20` |
| N2 | nota | No iso, com o infectado a Perto e ao sul do jogador, os sprites se sobrepõem quase inteiros (captura 06 e morte, captura 07): na morte, a queda do protagonista não aparece porque o infectado o cobre. Vale rever com a arte do M3 | `src/match/iso/iso_actor_view.gd:69-70` |

## Pendências do M1 (ressalvas que passaram para o M2)

| Item | Resultado |
|---|---|
| F1 (erro no console ao reiniciar, T-039) | ok: nenhum erro no console. RECOMEÇAR não foi tocado no navegador; os testes cobrem |
| F2 (alvo fora da tela, T-040) | ok: a câmera enquadra o encontro no 2D e no iso, e a dica do turno some depois de 2 lutas |
| Infectados sem navegação (decisão 24) | ok (T-025) |
| "Segurar CURA" e sinalizador no toque | CURA aparece no toque quando há dano; o sinalizador é do Ato II |
| Tela "gire o aparelho" pequena (M8), rodada com tempo (M8), objeto interagível (M4) | continuam adiados |

## Não verificado

- Aparelho real: toque real, Safari/WebKit de verdade, PWA instalado, área segura com entalhe real.
- Som: o projeto não tem áudio. FPS: o WebGL por swiftshader não serve para medir.
- SEM ARMA no HUD (a sala começa armada); faca na luta (contra-ataque); empurrar, recuar e fugir no iso (foram vistos no M1, no 2D); RECOMEÇAR; modo simplificado (F3).
- Link publicado: só o build local.
- Save da versão anterior: não existe save em disco (o checkpoint fica só na memória).

## Capturas (`docs/qa/m2/`)

01 menu · 02 iso, exploração · 03 iso, contato · 04 iso, pistola derruba · 05 iso, pé de cabra · 06 iso, emboscada · 07 iso, morte · 08 iso, CONTINUAR volta ao checkpoint · 09 iso → MENU, menu torto (G1) · 10 2D, ataque surpresa · 11 2D, cura fora da luta · 12 toque iso, parede transparente · 13 toque iso, turno com pistola · 14 toque iso, morte · 15 toque iso, CONTINUAR · 16 iPhone deitado, turno no iso.

## Roteiro para o dono

**No PC (navegador):**
1. Abra o jogo e clique em **ISOMÉTRICO**. Clique uma vez na sala (o 1º clique só dá foco; G2).
2. Ande com WASD: as teclas seguem a tela (D vai para a direita). Aponte a lanterna com o mouse; F desliga e liga.
3. Desça pela abertura da parede de baixo até o corredor. Quando um infectado chegar, o tempo trava. Clique com o botão direito nele (Mirar) e depois com o esquerdo (Atirar) até ele cair.
4. Aperte X até "PÉ DE CABRA". Espere outro infectado chegar a Perto e clique para golpear: ele leva −10, e o golpe que acerta o empurra para longe. X troca de arma sem gastar a vez.
5. Deixe-se agarrar, aperte Q e escolha 1 (curativo) ou 2 (kit). Fora da luta, com a vida abaixo de 100, Q cura +35.
6. Deixe-se cair: em "VOCÊ CAIU", escolha **CONTINUAR**. Você volta ao começo, com a vida e os itens do checkpoint.
7. Clique em **MENU** (duas vezes, por causa do G2). Se o menu aparecer inclinado, é o G1. Clique onde ficaria o botão 2D, ande um pouco e volte ao menu: pelo 2D o menu aparece normal.

**No celular (deitado):**
8. Abra com o celular em pé: deve aparecer "gire o aparelho". Deite e toque em ISOMÉTRICO.
9. Arraste o polegar esquerdo para andar (na borda, corre). Toque num infectado para mirar e começar a luta; use ATIRAR, ARMA e LUZ. Com faca ou pé de cabra, RECAR. não aparece.
10. Arraste o polegar direito na direção de um infectado e empurre além da metade: sai um tiro.
11. Caia e toque em CONTINUAR. Depois toque em MENU e confira o G1.
