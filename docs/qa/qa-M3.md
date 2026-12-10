# QA do M3 (T-054, BRF-055)

**Agente:** AG03 (QA) · **Data:** 2026-12-10 · **Base:** `dev` em `3e685a7` (inclui T-050, T-051, T-052, T-053, T-055, T-056).

## Veredito: **passa com ressalvas**

O M3 está no jogo e funciona no navegador, no PC e no toque. O menu tem só SALA DE TESTE e CAMPANHA, e o MENU volta normal (o G1 do M2 sumiu). Na CAMPANHA dá para andar por estrada, deslizamento, estacionamento, lanchonete e motel. A colisão segura nos carros, nas paredes, no balcão e no deslizamento. As paredes da frente ficam transparentes, a profundidade está certa e as luzes do cenário e a lanterna funcionam. Os personagens 48×48 com a arte nova e a sombra do jogo tocam as animações na luta, e nada quebra o jogo. Duas ressalvas pesam na leitura da arte: **H1**, a morte do protagonista fica escondida atrás do infectado, e **H2**, o cinza claro fora do mapa da CAMPANHA. Vale corrigir antes de fechar o marco ou adiar com o dono.

## Números

| Item | Valor |
|---|---|
| Suíte (`scripts/test.sh`, rodada uma vez) | **264 testes: 264 passaram, 0 falharam** (eram 248 no M2) |
| Build web (`scripts/build_web.sh`) | ok, Godot 4.7.2, sem threads, PWA gerado, sem avisos |
| `build/web/` | **39 MB** (`index.wasm` 39,5 MB; `index.pck` 543 KB, era 344 KB; `index.js` 280 KB) |
| Folhas iso | protagonista 8160×48 (170 quadros, 11 animações × 5 direções); infectado 6000×48 (125 quadros, 8 × 5); slice `pe` com pivô (24,46); PNG indexado |
| Console do navegador | nenhum erro em 4 sessões (PC, 844×390, iPhone em pé e deitado); só os avisos de desempenho do WebGL (swiftshader) |

## Escopo do M3

| Item | Resultado |
|---|---|
| T-055 menu e fim do 2D | ok: SALA DE TESTE / CAMPANHA no PC (setas, clique) e no toque. O MENU volta reto da sala e da campanha, no PC e no toque (captura 09). No código não sobrou nada do 2D (só `Node2D`/`get_world_2d` do motor). Ver H5 (o GDD ainda fala do 2D) |
| T-052 CAMPANHA | ok: começa na estrada, ao lado do carro e do deslizamento (captura 02). Andei até o estacionamento e entrei na lanchonete pela porta da frente (03, 04). Saí pela porta dos fundos até o cascalho e entrei num quarto do motel (05). Colisão no carro, na parede, no balcão e no deslizamento (07). As paredes da frente e as do lado do jogador ficam transparentes. Luz dos postes, luz interna, lanterna pelo mouse e F (06). Sem infectados, como pede a T-052. Ver H2 |
| T-050 48×48 e sombra | ok: os sprites ficam em pé no chão, com a elipse de sombra do jogo, e nenhum quadro traz sombra própria |
| T-053/T-056 animações | vistas no jogo: andar, correr (Shift, o fôlego cai), mirar com a pistola, empurrão ("EMPURROU", captura 12), agarrão (o infectado segura), atordoado ("COMUM PARADO"), morte do infectado (captura 11) e o golpe com o pé de cabra (errou duas vezes). Tiro, recarga, cura e dano são curtos (0,2 a 0,5 s) e não dá para confirmar quadro a quadro na captura; os testes cobrem (`tests/match/test_actor_anims.gd`). A morte do protagonista **não aparece** (H1). O alerta do infectado não foi conferido de perto |
| Exportação do Aseprite | coerente: `scripts/art/iso/LEIA-ME.md` bate com as folhas (contagem de quadros e de animações, tags `<anim>_<d>`, `repeat` nas de uma vez, slice `pe`, sem sombra) e com `art-source/iso/` (`.lua` e `.aseprite` dos dois). Sem Aseprite aqui: a exportação não foi rodada |

## O que foi jogado (Chromium com Playwright, build local)

- **1280×720 (mouse e teclado):** menu; CAMPANHA (estrada, deslizamento, borda do mapa, estacionamento, lanchonete por dentro, porta dos fundos, motel por dentro, lanterna, correr, MENU); SALA DE TESTE (contato, mirar e atirar com a pistola até "ACERTOU · CAIU", troca X para o pé de cabra, golpe, empurrão, agarrão, cura com Q e 1 agarrado, morte, CONTINUAR, MENU).
- **844×390 (toque emulado, DPR 3):** menu por toque; CAMPANHA com joystick e LUZ; MENU; SALA DE TESTE com joystick esquerdo, joystick direito apontando a lanterna (abre o encontro), MIRAR, ATIRAR, RECAR., ARMA até o pé de cabra, morte, CONTINUAR, MENU.
- **iPhone 14 Pro emulado (UA do iPhone):** em pé aparece "gire o aparelho"; deitado: menu, SALA DE TESTE (contato, MIRAR, ATIRAR), MENU, CAMPANHA andando.

## Achados

| Id | Grav. | Achado | Onde |
|---|---|---|---|
| H1 | **ressalva** | A **morte do protagonista não aparece**: quando ele cai agarrado, o infectado fica parado em pé exatamente sobre ele, e na tela "VOCÊ CAIU" só se vê o infectado (captura 15). É o N2 do M2, que ficou pior agora que existe a animação `death`. Agarrado, os dois sprites também quase se sobrepõem por inteiro (capturas 13 e 14) | `src/match/iso/iso_actor_view.gd:66`; `src/match/turn_controller.gd:777` |
| H2 | **ressalva** | Fora do mapa da CAMPANHA aparece um **cinza claro chapado**, a cor de fundo padrão. Na borda ele ocupa metade da tela, por exemplo no começo, perto do deslizamento, e na borda sul (capturas 02 e 08). Destoa da noite e parece inacabado. Na sala de teste também aparece, mas menos | `project.godot` [rendering] sem `environment/defaults/default_clear_color`; limite da câmera em `src/match/test_room.gd:76` |
| H3 | baixa | O G2 do M2 continua no PC: o **1º clique** depois de entrar pelo menu é engolido, e o MENU precisa de 2 cliques. No toque, o 1º toque funciona | `src/ui/game_ui.gd:60` |
| H4 | baixa | Na luta, o pé de cabra com o infectado a Médio mostra só "ATACAR: AGORA NÃO" e "USAR: AGORA NÃO", sem o motivo (é o G6 do M2). Agora engana mais: com a arte 48×48, o infectado a 41–50 px **parece encostado** no jogador (capturas 14 e 18). No toque, o botão de ataque some sem explicação | `src/ui/game_ui.gd:437`; `data/i18n/ui_pt_BR.json:34` |
| H5 | ressalva (doc) | O **GDD contradiz o jogo**: (a) diz que "a visão 2D antiga fica só no menu", mas a decisão 34 a tirou; (b) segue o G5 do M2: "1, 2 ou roda do mouse" para trocar de arma, quando o jogo usa X; "F3 ou o botão MODO", mas o botão MODO não existe; e "teclas numéricas" na luta | `docs/gdd.md:20`, `:235`, `:58`, `:66`, `:107` |
| H6 | baixa | O G3 do M2 continua: na luta, a cura e o golpe do infectado aparecem **no mesmo ponto** (+15 verde sobre −15 vermelho, captura 13) | `src/ui/game_ui.gd:384-388` |
| H7 | baixa | O G4 do M2 continua: a pistola aparece como **tambor de revólver** no HUD (6 câmaras em círculo) e na mensagem "+{n} NO TAMBOR" | `src/ui/hud_view.gd:147`; `data/i18n/ui_pt_BR.json:51` |
| H8 | baixa | No toque, o botão ARMA com o pé de cabra: o texto "PÉ DE CABRA" **passa da borda** do botão (captura 18) | `src/ui/touch_controls.gd:282-284` |
| H9 | nota | O rótulo do anel "LONGE" cai em cima do botão MENU no canto de cima, à direita (capturas 17 e 20). A faixa "CONTATO / VOCÊ AGE PRIMEIRO" cobre o jogador enquanto aparece (captura 20) | `src/ui/world_marks.gd:11`, `:161` |
| H10 | nota | No toque, sem o joystick direito, a lanterna fica apontada para onde estava (não segue a direção da caminhada). Para abrir o encontro é preciso apontar com o joystick direito | `src/match/player.gd:386-390` |

## Ressalvas do M2

| Item | Situação |
|---|---|
| G1 menu torto ao sair do iso | **resolvido** |
| G2 1º clique engolido | continua (H3) |
| G3 números da cura e do golpe sobrepostos | continua (H6) |
| G4 pistola como revólver | continua (H7) |
| G5 GDD 1.1 | continua, e piorou com a decisão 34 (H5) |
| G6 "AGORA NÃO" sem motivo | continua (H4) |
| N1 menu abre no 2D | resolvido (T-055) |
| N2 sprites sobrepostos a Perto | continua, agora com a morte escondida (H1) |

## Não verificado

- Aparelho real: toque real, Safari/WebKit de verdade, PWA instalado, área segura com entalhe real (a emulação não simula o entalhe).
- Som (o projeto não tem áudio). FPS (o WebGL por swiftshader não serve para medir).
- Quadro a quadro das animações curtas (tiro, recarga, cura, dano) e o alerta do infectado; a corrida no toque (borda do joystick).
- Aseprite: a exportação (`exportar_iso.lua`) não foi rodada.
- RECOMEÇAR; modo simplificado (F3); faca; recuar e fugir; o corredor (Runner) e os outros infectados da sala.
- Link publicado: só o build local. Save: não existe save em disco.

## Capturas (`docs/qa/m3/`)

01 menu · 02 campanha, começo e deslizamento · 03 lanchonete por fora · 04 lanchonete por dentro · 05 motel por dentro · 06 lanterna desligada · 07 colisão no deslizamento · 08 borda cinza (H2) · 09 MENU volta reto · 10 sala, contato · 11 pistola derruba, morte do infectado · 12 empurrão · 13 cura agarrado, números sobrepostos (H6) · 14 pé de cabra "AGORA NÃO" (H4) · 15 morte do jogador coberta (H1) · 16 CONTINUAR · 17 toque, contato e botões · 18 toque, ARMA com texto vazando (H8) · 19 toque, morte · 20 iPhone, faixa do contato · 21 iPhone, turno com pistola · 22 iPhone, campanha.

## Roteiro para o dono

**No PC (navegador):**
1. Abra o jogo: o menu tem SALA DE TESTE e CAMPANHA. Clique em **CAMPANHA**. Clique uma vez na tela (o 1º clique só dá foco; H3).
2. Você está na estrada, com o carro e o deslizamento à direita. Ande com WASD (as teclas seguem a tela) e corra com Shift. Tente atravessar o deslizamento e o carro: eles bloqueiam.
3. Suba até o estacionamento e entre na **lanchonete** pela porta da frente: a parede da frente fica transparente. Contorne o balcão e saia pela porta dos fundos, à direita do balcão.
4. Entre num quarto do **motel** (portas na fachada). Aponte a lanterna com o mouse; F desliga e liga.
5. Ande até a borda do mapa: o cinza claro em volta é o H2. Clique em **MENU**: o menu volta reto.
6. Entre na **SALA DE TESTE**. Desça pela abertura da parede de baixo até o infectado. Na luta, clique com o botão direito (Mirar) e com o esquerdo (Atirar) até ele cair; veja a queda dele.
7. Volte ao menu e entre de novo. Na luta, aperte X até o PÉ DE CABRA. Passe a vez com F e espere o infectado chegar a Perto. Clique para golpear e aperte E para empurrar. Deixe-se agarrar, aperte Q e depois 1 para curar.
8. Deixe-se cair: a queda do protagonista fica atrás do infectado (H1). Escolha **CONTINUAR**.

**No celular (deitado):**
9. Em pé aparece "gire o aparelho". Deite o celular, toque em CAMPANHA e ande com o polegar esquerdo. LUZ apaga e acende. Toque em MENU.
10. Na SALA DE TESTE, ande até o infectado e aponte a lanterna para ele com o polegar direito: a luta começa. Use MIRAR, ATIRAR e ARMA. Com o pé de cabra, veja o texto do botão (H8). Caia e toque em CONTINUAR.
