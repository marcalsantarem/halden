# QA do M4 (T-074, BRF-076)

**Agente:** AG03 (QA) · **Data:** 2026-12-11 · **Base:** `dev` em `6d37b8a` (inclui T-057 a T-063, T-069 a T-073 e T-075 a T-079).

## Veredito: **passa com ressalvas**

O M4 joga de ponta a ponta no navegador, no PC e no toque. O percurso é este: abertura 3H, carro, porta-luvas, lanchonete, motel, cama, 12H, dia com neblina, trilha, floresta, casa de manutenção, pé de cabra, portões e estrada de serviço, até o "FIM DO PRÓLOGO". Não houve erro no console. Duas ressalvas pesam:

- **I1 (alta, só no toque):** depois de cada porta ou trilha, o jogador continua andando sozinho no mapa novo, até bater em algo ou até o próximo toque no joystick.
- **I2:** o monte do deslizamento quase não aparece: a trilha atrás parece chão plano na neblina.

Recomendo corrigir o I1 antes de fechar o marco.

## Números

| Item | Valor |
|---|---|
| Suíte (`scripts/test.sh`, rodada uma vez) | **334 testes: 334 passaram, 0 falharam** (eram 264 no M3) |
| Build web (`scripts/build_web.sh`) | ok, Godot 4.7.2, sem threads, PWA gerado, sem avisos nem erros |
| `build/web/` | **40 MB** (`index.wasm` 39,5 MB; `index.pck` 1,52 MB, era 543 KB; `index.js` 280 KB) |
| FPS (Chromium sem GPU, swiftshader: **não serve como medida real**) | PC 1280×720: campanha 20–29, floresta 15–27. iPhone emulado (DPR 3): campanha 12–18, interiores 13–14, floresta 11–13 |
| Console do navegador | nenhum erro nem aviso do jogo em todas as sessões (PC, iPhone deitado, sala de teste) |
| Fonte | glifos faltando nos textos: só `º` (I3). O `—` vira `-` de propósito (`reading_state.gd:66`, `prologue_flow.gd:303`) |

## Escopo do M4 (o que conferi)

| Item | Resultado |
|---|---|
| Abertura 3H | ok: "3H — ESTRADA DE ASHFORD", as linhas entram uma a uma, e clique, E ou toque pulam (01). Depois vem a fala "Ótimo. Estrada fechada." com o jogador já livre (02) |
| Sem lanterna e sem arma | ok: "SEM ARMA" no HUD. F ou LUZ sem lanterna dá a fala de que falta a lanterna. Entrar num interior escuro sem lanterna também dá a fala |
| Lanterna no porta-luvas | ok: no carro do estacionamento (03). Pegou, a lanterna acende sozinha; usar de novo dá a fala do porta-luvas vazio |
| Interação | ok: "E USAR" sobre o objeto no PC. No toque, USAR acende e mostra "NADA PERTO" sem alvo (27) |
| Diálogo com retrato | ok (02, 04, 12). "E AVANÇA" no PC; no toque, só um ">" |
| Documentos e contador | ok: "DOCUMENTOS n/7" desde o prólogo, e o contador segue na floresta (4/7 → 6/7). Ver I3 e I4 |
| Portas-transição | ok no PC: lanchonete, motel e casa de manutenção, ida e volta. Ao sair, o jogador fica em frente à porta (fade curto). No toque, ver I1 |
| Quartos trancados | ok: as 6 portas de fora (05) e as portas internas do motel dão "porta trancada" |
| Divisórias que cortam | ok: na cozinha, nos banheiros e no depósito da lanchonete (08) e nos quartos do motel (10), a parede da frente fica a meia altura |
| Janelas noite e dia | ok: escuras à noite; de dia, vidro claro com a luz de fora (14) |
| Dormir → 12H → dia | ok: fala da cama, fade, "12H" (11), clareia, "Meio-dia. Parou de chover." (12), lanterna apagada. Do lado de fora, dia com neblina e sem chuva (13) |
| Trilha | à noite: "Agora não. Escuro e chuva demais." (04). De dia: fade e floresta, com a fala de entrada (15) |
| Sons sem origem | ok: anéis saindo de entre as árvores e uma fala por som (16). Os 4 gatilhos dispararam |
| Cervo e cerca da Halden | ok (20, 21); placa e aviso da cerca também |
| Pé de cabra | ok: some da bancada (22) e vira arma ("PÉ DE CABRA" no HUD). Ver I5 |
| Portões forçados | sem a ferramenta: "Cadeado. Preciso de algo pra forçar." Com o pé de cabra: "Cedeu." e o portão abre (23). Os 2 portões passaram |
| Deslizamento | ok como cena: fala, tremor, fade e "A trilha... sumiu." (17). A trilha atrás fica bloqueada. **O monte quase não se vê** (I2; 18, 19) |
| Estrada de serviço → fim | ok: falas da estrada e "Deve dar em Ashford.", "FIM DO PRÓLOGO" (25), volta ao menu e o save é apagado |
| Save e CONTINUAR | ok ao reabrir o navegador e escolher CAMPANHA. Testei 4 casos: a estrada depois da lanchonete, o **interior do motel**, o dia depois de dormir e a floresta depois do deslizamento (já soterrada, com o pé de cabra e os portões). Ver I7 e I8 |
| HUD sem fôlego | ok: sem tracinhos no HUD, nem na exploração nem na luta |
| Sala de teste | ok (build sem instrumentação): luta, agarrão, "VIDA BAIXA", morte com o protagonista visível no chão (o H1 do M3 parece resolvido, 31) e CONTINUAR/RECOMEÇAR (30, 31) |

## Como foi jogado

- Chromium com Playwright, build local. Uma sessão a 1280×720 com teclado e mouse e uma com iPhone 14 Pro deitado emulado (toque por CDP, joystick esquerdo e USAR).
- Os perfis são persistentes, então dá para fechar e reabrir o navegador e testar o CONTINUAR.
- Para andar até cada objeto num mapa grande, usei uma **cópia do projeto fora do repositório** com um autoload de QA. Ele só **lê** o estado do jogo (mapa, posição, leitura, fps) e calcula a direção até o alvo. As teclas e os toques foram reais.
- O menu e a sala de teste rodaram no `build/web` original, sem a cópia.

## Achados

| Id | Grav. | Achado | Onde |
|---|---|---|---|
| I1 | **alta (toque)** | **O jogador anda sozinho depois de porta ou trilha no toque.** A troca de mapa acontece com o dedo no joystick, e as ações de andar ficam apertadas (`Input.action_press`). O TouchControls novo não as solta: `_driving` está falso e o toque que começou na cena velha é ignorado. Medição: entrei na lanchonete e, sem nenhum toque, o jogador foi de (134,242) a (116,179) em 1,4 s, parou no balcão e continuou empurrando. No percurso, saiu 60–80 px longe da entrada. O próximo toque no joystick resolve. No PC não acontece | `src/ui/touch_controls.gd:195-233` (não solta as ações ao sair da árvore); a troca está em `src/match/campaign.gd:204`. Captura 29 |
| I2 | média | **O monte do deslizamento não se lê.** Depois da cena, a trilha atrás parece chão de cascalho plano na neblina, e a pilha de toras que estava ali some. Só dá para perceber o bloqueio ao travar. O pedido era um "monte" visível | `src/match/forest_events.gd:296-340` (peças `soterramento`/`soterramento_b`); marco em `data/mundo/floresta.json:3221`. Capturas 18 e 19 |
| I3 | baixa | "ORDEM DE SERVIÇO **Nº** 0412" aparece como "N?": a fonte não tem o `º` | `data/i18n/floresta_pt_BR.json:25`; `src/ui/pixel_font.gd:12`. Captura 26 |
| I4 | baixa | A linha de dica dos controles volta por 12 s a cada troca de mapa. Se um documento abre nesse tempo, ela fica **por cima do rodapé** ("E OU ESC FECHA" / "TOQUE PARA FECHAR"). No PC, ela ainda lista Q CURA, X TROCA ARMA, CLIQUE ATIRA e BOTÃO DIR. MIRA sem arma, e não diz "E USAR" | `src/ui/hud_view.gd:404-405`, `:66-67`; `src/ui/reading_view.gd:232`; `src/ui/game_ui.gd:20`; `data/i18n/ui_pt_BR.json:8`. Capturas 07 e 28 |
| I5 | baixa | Pegado o pé de cabra, a bancada vazia ainda mostra "E USAR" e repete "Um pé de cabra. Pode servir." Falta a `fala_depois` (como no porta-luvas) | `data/mundo/manutencao.json:91` |
| I6 | nota | Sem arma, o HUD mostra os contadores de curativo e kit zerados ("0 0") no canto | `src/ui/hud_view.gd:81` |
| I7 | nota | O save só é gravado nas portas, na trilha, na cama e no deslizamento. O que se faz dentro de um mapa depois de entrar (documento lido, porta testada) se perde ao fechar a aba: CONTINUAR abre na entrada do mapa e o contador volta. Isso segue o desenho, mas o dono deve saber | `src/match/campaign.gd:191`, `:213` |
| I8 | nota | Fechei o navegador cerca de 1 s depois de sair do motel e, uma vez, o CONTINUAR abriu no motel. Esperando 6 s, gravou sempre. Parece ser a gravação no IndexedDB ainda em curso. Não reproduzi de forma confiável | — |

## Ressalvas do M3

Só reavaliei o **H1**: a morte do protagonista agora aparece (captura 31). H2 a H10 não foram conferidos de novo nesta validação.

## Não verificado

- Aparelho real: toque real, Safari/WebKit de verdade, PWA instalado, entalhe. Usei só a emulação de iPhone do Chromium.
- FPS real: o Chromium aqui não tem GPU, e os números acima são só de referência. Som: o projeto ainda não tem áudio.
- CONTINUAR dentro da lanchonete e da casa de manutenção (testei só no motel); RECOMEÇAR; o link publicado.
- Os 7 documentos numa mesma partida: li 6 de 7 no PC e 4 no toque, por causa dos reinícios. Cada documento abriu e somou no contador.

## Capturas (`docs/qa/m4/`)

01 abertura 3H · 02 fala com retrato · 03 porta-luvas · 04 trilha à noite · 05 quarto trancado · 06 lanchonete · 07 documento 1/7 e dica sobreposta (I4) · 08 divisória da cozinha · 09 recepção do motel · 10 quarto do motel · 11 12H · 12 acordar · 13 dia com neblina · 14 janelas de dia · 15 chegada à floresta · 16 som sem origem · 17 depois do deslizamento · 18 trilha antes/depois (I2) · 19 soterrado de perto (I2) · 20 cervo · 21 cerca · 22 bancada antes/depois · 23 portão forçado · 24 estrada de serviço · 25 FIM DO PRÓLOGO · 26 "N?" (I3) · 27 toque, USAR/NADA PERTO · 28 toque, dica sobre o documento (I4) · 29 toque, deriva depois da porta (I1) · 30 sala de teste, luta · 31 sala de teste, morte.

## Roteiro para o dono

**No PC:**
1. Menu → **CAMPANHA**. Veja o "3H" (E pula). Feche a fala com E e aperte F: ele diz que está sem lanterna.
2. Suba ao estacionamento e use o carro branco (E): a lanterna acende. Tente a placa da trilha, à direita da lanchonete: "Agora não".
3. Entre na **lanchonete** pisando na porta. Leia o aviso, o bilhete e o panfleto (o contador vai até 3/7) e use o rádio e o telefone. Passe pela cozinha e pelos banheiros: as divisórias ficam baixas. Saia pela porta.
4. Teste uma porta de quarto por fora (trancada). Entre no **motel**: livro da recepção (4/7), uma porta interna trancada, e a **cama** no 1º quarto. Veja o fade, o "12H" e o dia.
5. Feche a aba, abra de novo → CAMPANHA: você continua no motel, de dia. Saia: neblina. Use a **trilha**.
6. Na floresta: marcas de pneu, equipamentos e prancheta (5/7). Siga a trilha: sons, o **deslizamento**. Volte uns passos e veja se dá para notar o monte (I2). Depois, cervo e cerca. O portão pede ferramenta.
7. **Casa de manutenção**: pela porta dos fundos. Pegue o pé de cabra e leia a anotação. Saia, force o portão da cerca e o da captação, chegue à estrada de serviço e siga até o **FIM DO PRÓLOGO**.

**No celular (deitado):**
8. CAMPANHA. Ande com o polegar esquerdo e toque em USAR perto do carro. Fora de alcance aparece "NADA PERTO".
9. Entre na lanchonete andando e **solte o dedo logo depois do fade**: o jogador segue andando sozinho (I1). Toque no joystick de novo para parar.
10. Abra um documento logo ao entrar: a dica de baixo fica por cima do "TOQUE PARA FECHAR" (I4).
