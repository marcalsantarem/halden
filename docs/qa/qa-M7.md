# QA do M7 (T-119, BRF-115)

**Agente:** AG03 (QA) · **Data:** 2026-12-14 · Validação enxuta (decisão 54).

## Veredito: **passa com ressalvas**

Opções, idioma, pausa, créditos, agachar e fim do Ato I funcionam. O console não mostrou erros. Ficam duas ressalvas médias: L1 (o título fica sem música depois de uma partida) e L2 (no toque, encostar num infectado abre a luta mesmo quando o dedo arrasta).

## Números

| Item | Valor |
|---|---|
| Suíte (`scripts/test.sh`, uma vez) | **482 testes: 482 passaram, 0 falharam** |
| Build web (`scripts/build_web.sh`) | ok; `build/web/` 43 MB (`index.pck` 4,7 MB) |
| Console | sem erros |

## O que conferi (PC, 1280×720)

| Item | Resultado |
|---|---|
| Título | ok: `musica_menu` toca ao abrir |
| Opções | ok: Geral 100→80, texto GRANDE e ENGLISH (01) |
| Inglês | ok: título, créditos (02), fala "Jugs of water…" (03), placa "Hillside Church – doors open" (04) e documento "Note / Church door" (05) |
| Sons (ids pedidos ao `Audio`) | passos `passo_asfalto`/`passo_terra`, `tiro_pistola`, `infectado_dano`, `infectado_alerta`, `documento_abrir`, `porta_abrir`, sons de UI `ui_mover`/`ui_confirmar`/`ui_voltar`, `musica_tensao` na luta |
| Agachar (C) | ok: `crouch_e` parado e `crouch_walk_e` andando; HUD mostra "AGACHADO" (06) |
| Pausa (Esc) | ok: CONTINUAR volta ao jogo; MENU INICIAL → SIM leva ao título; a pausa também abre durante a luta (07) |
| Fim do Ato I (save na igreja) | ok: colchonete, falas, "FIM DO ATO I / PROGRESSO GUARDADO PARA O ATO II" (08), depois o título |
| CAMPANHA depois do fim | ok: "ATO II EM BREVE" (09) |
| REINICIAR SAVE | ok: SIM apaga o save e o botão some |
| Toque: MENU (iPhone 14 Pro deitado) | ok: abre a pausa e CONTINUAR fecha |
| Toque: arrastar sobre um infectado | **abre a luta** (L2, 10) |

## Achados

| Id | Grav. | Achado | Onde |
|---|---|---|---|
| L1 | média | **O título fica sem música depois de sair de uma partida.** Isso acontece pela pausa (MENU INICIAL) e pelo fim do Ato I. Ao sair, o `MatchAudio` agenda `release_loops_unless` com 0,5 s. O menu liga a `musica_menu` no `_ready`, e o timer, como não acha nenhum nó do grupo, chama `set_music("")` e corta essa música. Estado lido 1,5 s e 3 s depois: `music_id` vazio. Só a primeira abertura do jogo tem música no título | `src/match/match_audio.gd:65-67`, `src/core/audio.gd:135-138`, `src/ui/menu.gd:74` |
| L2 | média | **No toque, um arrasto que começa num infectado abre a luta.** `has_tap_target()` deveria só perguntar se há alvo, mas chama `room.explore_aim()`, que já faz `begin_encounter(t, "aim")` quando o dedo encosta. O arrasto vira joystick (o jogador anda) e mesmo assim a luta abre. Controle feito agachado, a ~3 células de um comum parado: o mesmo arrasto num ponto vazio não abriu luta, e o arrasto começando no infectado abriu, sem `infectado_alerta` | `src/ui/touch_controls.gd:163` e `:215`; `src/match/test_room.gd:282-288`. Captura 10 |
| L3 | nota | Em inglês, o letreiro pintado da igreja continua em português ("IGREJA DA COLINA…"); só a fala sai em inglês. Parece esperado (é textura), mas vale o dono confirmar | captura 04 |

## O que não deu para ver

- **Ouvir o som.** No Chromium headless o áudio não sai e o pico dos barramentos fica em −200 dB. Conferi só que os ids certos foram pedidos ao `Audio` (`history`, `music_id`). Volume real e mixagem não foram checados.
- Efeito do texto GRANDE no jogo (só vi a opção mudar), celular real, FPS.
- A volta para pt-BR foi conferida pelo fluxo (cada contexto do navegador começa limpo e em pt-BR), não pelo seletor.

## Como foi jogado

Chromium com Playwright. Usei uma cópia do projeto fora do repositório com um autoload de QA, que grava o save inicial (ruas ou igreja), expõe o estado (mapa, posição, animação, luta, ids de som) e teleporta o jogador. Teclas, cliques e toques (CDP) foram reais. Cada roteiro rodou num contexto novo do navegador: nenhum save nem ajuste ficou gravado. A suíte não deixou arquivos em `user://`.
