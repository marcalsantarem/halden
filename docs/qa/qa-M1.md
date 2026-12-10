# QA do M1 (T-006, BRF-012)

**Agente:** AG03 (QA) · **Data:** 2026-12-09 · **Base:** `dev` local, sem mudanças pendentes no código.

## Veredito: **passa com ressalvas**

O protótipo cumpre o M1: sala de teste com exploração, lanterna, corrida e fôlego, ondas de som, infectados (comum e corredor) e combate por turnos jogável no navegador, com PC e toque. Nada bloqueia. Uma ressalva (A1) vale corrigir ainda no M1, porque afeta o celular aberto em pé.

## Números

| Item | Valor |
|---|---|
| Suíte (`scripts/test.sh`, rodada uma vez) | **99 testes: 99 passaram, 0 falharam** |
| Build web (`scripts/build_web.sh`) | ok, Godot 4.7.2, sem threads |
| `build/web/` | **39 MB** (`index.wasm` 39,5 MB, ~10,1 MB com gzip; `index.pck` 158 KB; `index.js` 280 KB) |
| Console do navegador | sem erro; só avisos de desempenho do WebGL (swiftshader) e o do AudioContext antes do 1º toque |

## Decisões do marco

| Decisão | Resultado |
|---|---|
| 10: combate híbrido no mesmo cenário | ok: mesma câmera e luz, anéis Perto/Médio/Longe, volta ao tempo real sem transição |
| 12: sem tempo por rodada | ok: a rodada espera o jogador. A opção "rodada com tempo" não existe (não há tela de ajustes). Adiar para o M8 (menus) |
| 13: acerto em 3 cores sem número | ok: FIRME, INCERTO e DIFÍCIL na mira e na borda do ATIRAR, sem número (limites em `src/systems/combat_rules.gd:26-28`) |
| 14: derrubado some | ok: o corpo some e o encontro termina como "derrubados" (captura 12) |
| 7: sala genérica | ok |
| 8: toque básico | ok: joysticks flutuantes, LUZ/USAR na exploração, botões do turno que somem quando indisponíveis (capturas 15 a 17) |
| 18: sprites 32×48 | ok (`src/match/sprite_sheet.gd:6-7`) |

## O que foi jogado (Chromium com Playwright, build local)

- **1280×720 (mouse e teclado):** exploração, lanterna, corrida com fôlego e CANSADO, onda de som da corrida, os 3 inícios de encontro (contato, emboscada no escuro com agarrão imediato, ataque surpresa com Mirar já aplicado), Mirar, Atirar (+16 px de empurrão e ×1,5 a Perto), clique seco, Recarregar, Lanterna, Empurrar (solta do agarrão), Recuar com o fantasma, curativo (+35) e kit (+75), Ficar quieto (despistados), Fugir, Tab, castigo de −10 agarrado, reforço ("REFORÇO CHEGANDO", grito do corredor), fim do encontro, morte ("VOCÊ CAIU") e reinício com Enter.
- **844×390 (toque emulado, DPR 3):** joystick esquerdo, LUZ, encontro, MIRAR, ATIRAR, RECAR., USAR/EMPURRAR, fim do encontro, girar para retrato e voltar.
- **390×844 e 360×640:** a tela "gire o aparelho" pausa o jogo. **640×360:** ok, sem faixas.

## Achados

| Id | Grav. | Achado | Onde |
|---|---|---|---|
| A1 | ressalva (corrigir no M1) | Se o jogo **abre em retrato** e depois o aparelho gira, a largura interna fica em 390 px e não em 500: ficam faixas pretas dos lados (77% da largura usada), mesmo depois de 6 s e de um toque. Abrir direto em paisagem funciona. Provável causa: o `Display` só ouve `size_changed`, que no navegador nem sempre chega (a `GameUi` já contorna isso verificando o tamanho a cada quadro). Reproduz em toda execução no Chromium emulado (captura 19) | `src/core/display.gd:11`; contorno da UI em `src/ui/game_ui.gd:272-273` |
| A2 | ressalva (M2, equilíbrio) | **Fugir** zera o fôlego e deixa o jogador CANSADO, sem poder correr. Depois de 1,5 s de carência, um comum a Médio reabre o encontro como **emboscada com agarrão** se o jogador não andar logo (captura 14). Fugir quase não serve contra quem já está a Médio | `src/match/turn_controller.gd:171-173`; `src/match/test_room.gd:6`, `:183-184` |
| A3 | ressalva (M2) | Os infectados **se empilham**: todos param a 24 px do jogador, no mesmo ponto, e os sprites ficam uns sobre os outros e sobre o jogador. Um comum ficou 6 rodadas "avança" sem chegar, preso atrás do outro ou da parede (capturas 10 e 11) | `src/systems/combat_rules.gd:182`; `src/match/turn_controller.gd:521-525` (só checa paredes) |
| A4 | baixa (M8) | No PC, o **primeiro clique** para dar foco à página já dispara um tiro: gasta 1 bala e faz uma onda de 200 px | `src/ui/game_ui.gd:363-364` |
| A5 | baixa (M3) | Na morte, o protagonista continua de pé (não há pose de queda) | `src/match/player.gd:138-147` |
| N1 | nota | No PC, a lanterna segue o mouse e não o alvo. Com o alvo fora do cone, a mira cai para DIFÍCIL (−25 no escuro). Segue a regra, mas o dono deve apontar o mouse para o alvo (roteiro, passo 5) | regra da proposta, seção 3 |

## Pendências conhecidas (classificação)

| Pendência | Classe | Nota |
|---|---|---|
| Infectados deslizam pelas paredes (sem navegação) | adiar (M2 ajustes / M7 ruas) | Também prende o comum no turno (A3) |
| Sinalizador e "segurar CURA" no celular não existem | adiar | Sinalizador é do Ato II. "Segurar CURA" vai com a cura no M2. O ITEM do toque usa o curativo |
| Não há objeto interagível na sala | adiar (M4) | O USAR fica apagado na exploração, e isso está certo |
| Colapsado e estágio 1 fora da sala | adiar (M6 posto / Atos III+) | "Falar" e "acalmar" não foram jogados; só os testes cobrem |
| Só a direção "baixo" nos sprites | adiar (M3) | — |
| "M" da fonte 3×5 parece "N" | ressalva (M2) | Confirmado: "NÉDIO", "BOTÃO DIR. NIRA" (capturas 03 e 08) |
| Tela "gire o aparelho" pequena | ressalva (M8) | Confirmado em 390×844 (captura 18) |
| Área segura com entalhe não testada | adiar (M8, aparelho real) | Não verificável no emulador |

## Não verificado

- Aparelho real, toque real (multitoque, sensação dos joysticks), Safari/iOS e área segura com entalhe.
- O joystick direito atirando, no toque.
- O link público https://halden-game.netlify.app: só o build local foi jogado.
- Som: o projeto ainda não tem áudio.
- FPS: o WebGL por swiftshader não serve para medir.
- "Falar" (estágio 1), corredor atordoado 2 rodadas pelo empurrão e a opção de rodada com tempo.
- Save da versão anterior: não existe save no M1.
- Simulador de campanha: `scripts/sim/` está vazio.

## Capturas (`docs/qa/m1/`)

01 exploração · 02 corrida e onda de som · 03 contato · 04 emboscada no escuro e agarrão · 05 empurrar solta · 06 quieto, despistados · 07 ataque surpresa · 08 mirar, firme · 09 fantasma do recuar · 10 corredor e reforço · 11 clique seco agarrado · 12 fim, derrubado · 13 morte · 14 fugir e nova emboscada · 15 a 17 toque 844×390 · 18 gire o aparelho · 19 retrato depois paisagem, com faixas (A1) · 20 toque 640×360.

## Roteiro para o dono (https://halden-game.netlify.app)

**No PC:**
1. Abra o link. Ande com WASD e aponte a lanterna com o mouse. Aperte F para desligar e ligar a lanterna.
2. Desça pela porta de baixo da sala. Segure Shift para correr: os tracinhos do fôlego gastam e aparece a onda de som.
3. Com a lanterna ligada, aponte para um infectado no corredor. Quando ele chegar perto, o tempo trava: é um **contato**.
4. No turno, clique com o botão direito (Mirar) e depois com o esquerdo (Atirar). Veja a mira mudar de cor. R recarrega.
5. Deixe um infectado chegar a Perto. Aperte E para empurrar e solte-se do agarrão. WASD + Enter recua. Mantenha o mouse apontado para o alvo.
6. Recomece com F de lanterna desligada, corra um pouco perto de um infectado e pare: ele chega e você é **emboscado**. Aperte E e depois C (quieto).
7. Deixe-se cair (por exemplo, apertando F várias vezes agarrado) e aperte Enter para recomeçar.

**No celular (em pé e depois deitado):**
8. Abra o link **já com o celular deitado**: joystick à esquerda para andar (na borda, corre), LUZ e toque no infectado para mirar.
9. No turno, use MIRAR, ATIRAR, USAR/EMPURRAR, e arraste o joystick esquerdo para recuar. Solte para confirmar.
10. Gire para retrato: deve aparecer "gire o aparelho". Feche, abra o link em pé e só então deite o celular: se sobrarem faixas pretas dos lados, é a ressalva A1.

---

# Validação final do M1 (T-038, BRF-030)

**Agente:** AG03 (QA) · **Data:** 2026-12-10 · **Base:** `dev` em `b5331bb`, sem mudanças pendentes no código.

## Veredito: **passa com ressalvas**

O escopo do M1 está cumprido e as ressalvas A1–A5 da validação anterior foram corrigidas. O combate clássico é o padrão ("COMBATE: ATUAL") e o simplificado ("NOVO") abre pelo MODO ou pelo F3, só fora da luta. Nada bloqueia o fechamento. Ficam duas ressalvas pequenas para o M2 (F1 e F2).

## Números

| Item | Valor |
|---|---|
| Suíte (`scripts/test.sh`, rodada uma vez) | **158 testes: 158 passaram, 0 falharam** (eram 99 na T-006) |
| Build web (`scripts/build_web.sh`) | ok, Godot 4.7.2, sem threads, PWA gerado (manifest, service worker, ícones, `_headers`) |
| `build/web/` | **39 MB** (`index.wasm` 39,5 MB; `index.pck` 219 KB; `index.js` 280 KB) |
| Console do navegador | sem erro durante o jogo; só avisos de desempenho do WebGL (swiftshader). Um erro do motor ao reiniciar depois da morte (F1) |

## Itens conferidos

| Item | Resultado |
|---|---|
| A1 (faixas ao girar retrato → paisagem) | ok: abre em pé ("gire o aparelho"), deita, e o canvas ocupa a área segura inteira (734×372 em 852×393 com entalhe) (capturas 16 e 17) |
| A2 (fugir vira emboscada) | ok: depois de "VOCÊ FUGIU", o comum perde o rastro e fica vagando; nenhuma reemboscada em 5 s (captura 10) |
| A3 (empilhamento) | não reproduzido: os encontros jogados tiveram 1 infectado; o comum a Perto para ao lado do jogador, sem sobrepor (captura 08). Coberto pelos testes |
| A4 (1º clique atira) | ok: o clique de foco não gasta bala (Tambor 6/6, captura 01) |
| A5 (morte de pé) | ok: o protagonista cai deitado em "VOCÊ CAIU" (captura 11) |
| Fonte "M" | ok: "MÉDIO", "MIRAR", "MODO" legíveis |
| T-019 (3 direções) | frente e perfil (para os dois lados) vistos no protagonista e no infectado; costas não capturada |
| T-020 (iluminação) | ok: luz ambiente, halo no protagonista, lâmpadas e cone forte da lanterna |
| T-021 (tela cheia, decisão 20) | ok: 1280×720, 844×390 e 852×393 sem faixas laterais |
| T-031 (PWA) | ok: manifest (`fullscreen`, `landscape`), worker ativo; abre offline **a partir da 2ª abertura com internet** (ver N2) |
| T-037 (área segura do iPhone) | ok no Chromium emulado (insets 59/59/21): HUD e botões dentro da área segura (capturas 17 e 18) |
| T-034 e T-036 (recarga automática, lanterna na mão) | ok: tiro com tambor vazio recarrega e mostra "RECARREGANDO" (+30 → +24); o cone sai da mão |
| T-035 (combate a 180 px, câmera 0.8) | ok: contato começa a ~180 px (anel Médio); zoom 0.8 aplicado. Ver F2 |
| Decisão 26 (clássico padrão) | ok: começa em "COMBATE: ATUAL"; MODO (clique e toque) e F3 alternam fora da luta; F3 durante a luta não troca (capturas 12, 13 e 15) |

## O que foi jogado (Chromium com Playwright, build local)

- **1280×720 (mouse e teclado):** exploração, lanterna F, corrida com onda de som, recarga automática na exploração, contato a ~180 px, emboscada, Mirar (FIRME), Atirar (−10/−15, derrubado some, "SILÊNCIO"), USAR e CURA apagados com "AGORA NÃO", Recuar com fantasma + Enter, Quieto, Lanterna, agarrão ("AGARRADO", castigo), Empurrar (solta, "COMUM PARADO"), Fugir (CANSADO), morte e reinício com Enter. Simplificado pelo botão MODO: ATACAR, "ACERTOU, FALTAM 2", "ERROU", E EMPURRA; volta ao clássico pelo F3.
- **844×390 (toque emulado, DPR 3):** joystick esquerdo, contato, MIRAR, ATIRAR, RECAR. aparecendo com tambor parcial, FUGIR, derrubado, MODO por toque (ATUAL ↔ NOVO).
- **iPhone deitado emulado (393×852 → 852×393, DPR 3, UA do iPhone, área segura):** "gire o aparelho" em pé, giro para deitado, exploração e início de encontro com os botões do turno dentro da área segura.

## Achados

| Id | Grav. | Achado | Onde |
|---|---|---|---|
| F1 | baixa (M2) | Ao apertar Enter para reiniciar depois da morte, o console mostra `ERROR: Condition "!is_inside_tree()" is true` em `set_input_as_handled`: a cena já foi recarregada e a `GameUi` saiu da árvore antes de marcar o evento. Não afeta o jogo (reinicia normal) | `src/ui/game_ui.gd:519-521`; `src/match/test_room.gd:102` |
| F2 | ressalva (M2, ajuste) | Com o gatilho a 180 px e a câmera 0.8, a tela mostra só ~135 px acima e abaixo do jogador (216 px de altura interna ÷ 0,8 ÷ 2). Um contato vindo de cima ou de baixo começa com o infectado **na borda ou fora da tela**, e a linha de ajuda do turno cobre o sprite e a mira (captura 04). Sugestão: a câmera enquadrar o encontro, ou gatilho/zoom ajustados juntos | `data/combate_ato1.json:10`; `data/camera.json`; `src/match/camera_config.gd:12` |
| N1 | nota | O HUD de depuração (Shift+F3) fica por cima da barra de vida e do fôlego. Só depuração | `src/match/debug_hud.gd` |
| N2 | nota (doc) | O jogo só abre offline depois da **2ª** abertura com internet (a 1ª instala o worker; a 2ª, já controlada por ele, guarda `index.wasm/pck`). O "Como instalar" diz "abrir uma vez" | `docs/tecnico.md:51-52` |
| N3 | nota | Emboscada no escuro começa a Perto (~50 px), não a 180 px: o comum só percebe pela proximidade (64 px) e o gatilho é imediato. Segue a regra | `src/match/perception.gd:5-6` |

## Fica para o M2 (e depois)

- F1 e F2 acima; refino do combate (decisão 11 segue aberta) e comparação dos dois modos pelo dono.
- Pendências já classificadas na T-006 que continuam: infectados sem navegação (M2, decisão 24), "segurar CURA" e sinalizador no toque, objeto interagível (M4), colapsado e estágio 1 (M6+), tela "gire o aparelho" pequena (M8), rodada com tempo (M8).

## Não verificado

- Aparelho real: toque real, Safari/WebKit de verdade, app instalado no iPhone (status bar, rotação, `innerHeight`) e Android instalado.
- Joystick direito atirando no toque; recuar e fugir pelo toque dentro da luta (no toque só foram tocados depois do fim do encontro; no PC funcionaram).
- Som: o projeto não tem áudio (só ondas de som visuais).
- FPS: o WebGL por swiftshader não serve para medir.
- Link publicado (dev/produção): só o build local.
- Costas do protagonista; vários infectados ao mesmo tempo (reforço) nesta rodada.
- Save da versão anterior: não existe save no M1. Simulador: `scripts/sim/` vazio.

## Capturas (`docs/qa/m1/final/`)

01 exploração, foco sem tiro · 02 corrida e onda de som · 03 recarga automática · 04 contato a 180 px, alvo na borda (F2) · 05 emboscada · 06 mirar, firme · 07 fantasma do recuar · 08 agarrado · 09 empurrar solta · 10 fugir · 11 morte com queda · 12 simplificado · 13 volta ao clássico (F3) · 14 toque 844×390, turno · 15 toque, MODO · 16 iPhone em pé, gire · 17 iPhone deitado, área segura · 18 iPhone deitado, turno.
