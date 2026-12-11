# QA do M5 (T-088, BRF-085)

**Agente:** AG03 (QA) · **Data:** 2026-12-11 · **Base:** `dev` em `baa312e` (T-082 a T-087 e T-089).

## Veredito: **não passa** (por um achado; o resto passa)

O M5 joga de ponta a ponta no navegador, no PC e no toque: prólogo rápido, floresta, entrada de Ashford, posto, loja, sala do gerente, as três saídas da luta com o ferido e o "CONTINUA...". O motivo do "não passa" é o **J1**: no navegador, o homem ferido aparece como um **quadrado preto**. A folha dele passou de 8192 px de largura na T-089, e o WebGL recusa a textura. O resto do marco funciona. Corrigido o J1, o veredito vira "passa com ressalvas" (J2 a J5).

## Números

| Item | Valor |
|---|---|
| Suíte (`scripts/test.sh`, rodada uma vez) | **352 testes: 352 passaram, 0 falharam** (eram 334 no M4) |
| Build web (`scripts/build_web.sh`) | ok, Godot 4.7.2, sem threads, PWA gerado, sem erros |
| `build/web/` | **40 MB** (`index.wasm` 39,5 MB; `index.pck` 1,97 MB, era 1,52 MB; `index.js` 280 KB) |
| Console do navegador | um só aviso, repetido em toda entrada na loja: `WebGL: INVALID_VALUE: texImage2D: width or height out of range` (J1). Nenhum outro erro |
| Documentos | contador "n/10" ok (7 do prólogo e da floresta + 3 do posto) |
| Fonte | nenhum glifo novo faltando nos textos do posto |

## Escopo do M5 (o que conferi)

| Item | Resultado |
|---|---|
| Floresta → Ashford | ok: estrada de serviço, "Deve dar em Ashford.", fade, "Ashford. Enfim." (02). Ver J6 |
| Carros, malas, barreira, cidade vazia | ok: as falas saem nos 4 pontos |
| Placas | ok, todas leem: BEM-VINDOS (03), bloqueio, posto + "Um posto...", loja, gerência, fundos. Também as da floresta: talhão, Halden, captação, estrada de serviço |
| Aviso de evacuação | ok, documento 1/10 (04) |
| Posto e portas-transição | ok: entrada → loja → gerência → loja, ida e volta, cada um com a fala de chegada (06, 07, 15) |
| Homem ferido | sentado; "Tem alguém no fundo." de longe; de perto, fala 1, fala 2, levanta e "Ei... calma. Calma!" (08); **ataca primeiro** (emboscada: 100 → 90 antes da 1ª vez); sem opção de acalmar. Mas está invisível (J1) |
| Animações (pelo estado do sprite) | `idle` sentado, `fala`, `levantar`, `idle_em_pe` parado na luta, `attack`, `walk`. Não deu para ver nenhuma no navegador (J1) |
| Vencer | ok com o pé de cabra (2 acertos): "Ficou no chão. Não levanta." (13). Morto continua morto depois da gerência e do CONTINUAR |
| Fugir | só funciona empurrando em campo aberto e depois SHIFT. Sem a fala "luta_fuga" (J2, J3) |
| Morrer → CONTINUAR | ok: "VOCÊ CAIU" (11) → CONTINUAR volta à entrada da loja com 100 de vida e o ferido **sentado** de novo (12) |
| Curativo na gaveta | ok: "Um curativo. Melhor que nada.", HUD 1 (14). Q cura (70 → 100), e a CURA no toque também. Usar de novo: "Mais nada na gaveta." |
| Rádio oficial | ok: 4 falas e estática (15); de novo: "Pontos de quê?" |
| Registro de entregas | ok, documento 3/10 (16) |
| Porta dos fundos | ok: placa + "As ruas começam ali..." → fade → **"CONTINUA..."** (17, 19) → menu, e o save é apagado |
| Nora no prólogo | ok: telefone ("Nem pra avisar a Nora"), cama e acordar ("Já perdi a festa da Nora.", 01) |
| Regressão do prólogo e da floresta | ok no percurso rápido: lanterna, lanchonete, motel, cama, 12H, trilha, deslizamento, pé de cabra e portões |
| Save/CONTINUAR | ok ao reabrir o navegador na entrada de Ashford, na loja e na gerência (abre na entrada do mapa; ver I7 do M4) |
| Toque (iPhone deitado) | ok: placas, documento, porta, gaveta, conversa, luta com ATACAR/CURA, vitória e CONTINUA... (18). A deriva depois da porta (I1 do M4) **não se repetiu** |
| Sala de teste | abre sem erro (build original). A luta não foi repetida |

## Como foi jogado

- Chromium com Playwright, build local, a 1280×720 com teclado e mouse e no iPhone 14 Pro deitado emulado (toque por CDP).
- Para andar até cada objeto, usei uma cópia do projeto fora do repositório com um autoload de QA, como no M4. Ele só **lê** o estado (mapa, posição, vida, inimigos, leitura). As teclas e os toques foram reais. No toque, comecei de um save na entrada de Ashford.
- O J1 também acontece no `build/web` original (captura 20).

## Achados

| Id | Grav. | Achado | Onde |
|---|---|---|---|
| J1 | **alta** | **O homem ferido é um quadrado preto no navegador**, sentado, em pé, na luta e morto. A folha tem **8880×48 px**, e muitos WebGL só aceitam até 8192 (aqui é o swiftshader). Era 7920 px antes da T-089: a `idle_em_pe` passou do limite. A protagonista tem 8160 px, quase no limite. Em GPU com limite de 16384 (iPhone, PC bom) talvez apareça, mas não conferi | `assets/sprites/iso/homem_ferido_iso_48x48.png`; gerada por `scripts/art/iso/gerar_iso.py:141`; carregada em `src/match/sprite_sheet.gd:15`. Capturas 07, 09, 20 |
| J2 | média | **A fala de fuga nunca sai.** `luta_fuga` exige estar a mais de 200 px do ferido, mas a loja tem 352×256 px, e da porta até ele são ~150 px. Saindo pela porta, o estado "fuga" também não é gravado: na volta, ele está sentado e repete a conversa | `src/match/campaign_enemies.gd:196-206`; `data/combate_ato1.json:9` (`join_px` 200); `data/mundo/posto_loja.json` (22×16) |
| J3 | média | **Fugir é quase impossível, e empurrar trava a luta.** No modo clássico (o padrão da campanha), SHIFT só vale sem ninguém a Perto (40 px). Recuar anda 48 px, e o ferido avança 50 e volta ao contato. Empurrar perto do banco dele não o move (está contra a parede/geladeira) e o deixa atordoado: repetindo E, foram **146 rodadas sem dano**, e a luta nunca acaba. A fuga só deu certo assim: recuar para o meio da loja, empurrar (ele vai 56 px para trás) e SHIFT | `data/combate_ato1.json:5` (`retreat_px` 48), `:78` (`step_px` 50); `src/match/turn_controller.gd:221-223`, `:457`, `:527`; ferido em `data/mundo/posto_loja.json:221`. Captura 10 |
| J4 | média | **"ENEMY.FERIDO AVANÇA" / "ENEMY.FERIDO ATACA -10"** no registro da luta: falta a chave de texto | `src/ui/combat_ui_logic.gd:160`; falta `"enemy.ferido"` em `data/i18n/ui_pt_BR.json:74-78`. Captura 10 |
| J5 | média (toque, provável) | No toque, a 1ª vez do jogador começa na **RODADA 2** com 80 de vida (no PC: rodada 1, 90). O toque que fecha "Ei... calma. Calma!" parece valer como ação na luta que acabou de abrir. Aconteceu 2 vezes em 2 | `src/match/campaign_enemies.gd:166` (a luta abre ao fechar a fala). Captura 18 |
| J6 | baixa | Na chegada a Ashford, meio da tela é cinza vazio (o jogador nasce colado na borda do mapa) | `data/mundo/entrada_ashford.json` (entrada `estrada` em [2.5, 39.5]). Captura 02 |
| J7 | nota | Depois da fuga, o ferido não fica parado em pé: ele vaga pela loja (`walk`). A `idle_em_pe` só aparece na luta | `src/match/infected.gd:175`, `:404` |
| J8 | nota | Como no I7 do M4, o CONTINUAR volta à entrada do mapa. O documento lido, o curativo pegado e o ferido derrotado só ficam se você tiver passado por uma porta depois. Ex.: registro lido na gerência → reabrir → contador 2/10 | `src/match/campaign.gd:195-211` |

## Não verificado

- O ferido **na tela**: por causa do J1, nenhuma animação dele foi vista. Conferi só pelo nome da animação em curso.
- Aparelho real (GPU real, limite de textura, Safari/WebKit), toque real, PWA instalado, som (não há áudio) e FPS real (Chromium sem GPU).
- O modo simples (F3) contra o ferido, o RECOMEÇAR e o link publicado.
- O prólogo foi só o percurso rápido: lanchonete e motel sem todos os documentos.

## Capturas (`docs/qa/m5/`)

01 acordar com a Nora · 02 chegada a Ashford (J6) · 03 placa BEM-VINDOS · 04 aviso de evacuação 1/10 · 05 placa do posto · 06 posto por fora · 07 loja, ferido preto (J1) · 08 conversa · 09 luta, 1ª vez · 10 "ENEMY.FERIDO AVANÇA" (J4) · 11 "VOCÊ CAIU" · 12 CONTINUAR, ferido sentado · 13 vitória · 14 curativo no HUD · 15 rádio oficial · 16 registro de entregas · 17 CONTINUA... · 18 toque, luta na rodada 2 (J5) · 19 toque, CONTINUA... · 20 build original, mesmo quadrado preto.

## Roteiro para o dono

**No PC:**
1. CAMPANHA (ou CONTINUAR de um save na floresta) até a estrada de serviço → "Ashford. Enfim."
2. Use carros, malas, barreira, aviso (1/10) e as placas BEM-VINDOS, bloqueio, posto e loja. Entre na loja pela porta.
3. **Veja se o ferido aparece ou é um quadrado preto (J1)**: no seu PC e no iPhone.
4. Pegue o curativo na gaveta do caixa (HUD 1). Chegue perto do ferido: duas falas, ele levanta e ataca primeiro.
5. **Perder:** aperte F várias vezes até cair → CONTINUAR: ele volta sentado.
6. **Fugir:** recue com WASD para o meio da loja, aperte E (empurra) e SHIFT. Veja como é difícil (J3) e que não aparece fala (J2).
7. **Vencer:** clique para atacar com o pé de cabra. Leia o registro "ENEMY.FERIDO..." (J4). Q cura.
8. Gerência: rádio e registro (3/10). Feche a aba e reabra: abre na gerência. Volte e use a porta dos fundos → "CONTINUA...".

**No celular (deitado):**
9. Mesmo caminho. Na luta, veja se a sua 1ª vez é a "RODADA 1" ou já a 2 (J5). Use CURA e ATACAR.
