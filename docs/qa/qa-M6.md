# QA do M6 (T-103, BRF-101)

**Agente:** AG03 (QA) · **Data:** 2026-12-14 · **Base:** `dev` em `5741b82` · Validação enxuta (decisão 54).

## Veredito: **passa com ressalvas**

Ruas, casas, sobrado, inventário, mapa, baú, salvar, morte e fim do Ato I funcionam no navegador. Nenhum erro no console. Ressalvas: K1 e K2 (médias).

## Números

| Item | Valor |
|---|---|
| Suíte (`scripts/test.sh`, uma vez) | **413 testes: 413 passaram, 0 falharam** |
| Build web (`scripts/build_web.sh`) | ok; `build/web/` 42 MB (`index.pck` 3,4 MB) |
| Console | sem erros (só os avisos de sempre do swiftshader) |

## O que conferi (PC, 1280×720)

| Item | Resultado |
|---|---|
| Chegada pelos fundos do posto | ok: fade e "Rua das Tílias. Casas, quintais, ninguém." (01) |
| Placa | ok (Rua das Tílias) |
| Viatura | ok: falas, pistola vai para a mão, 6/6 + 1 (7 balas) (02, 06) |
| Primeiro grupo | a fala sai, mas junto com a emboscada (K1, 03) |
| Agachar (C) | ok: "AGACHADO" no HUD; passei a ~100 px de um comum parado sem ser visto |
| Um tiro | ok: o barulho alerta o comum próximo e abre a luta (04) |
| Sobrado (Fenwick) | ok: escada sobe e desce, guarda-roupa dá 3 balas (+1 → +4) (05) |
| Casa térrea | entrei na Fenwick térrea; a Quill não foi tentada (ver abaixo) |
| Inventário (I) | ok (06) |
| Mapa (M) | ok, planta da igreja e das ruas (07) |
| Baú da igreja | ok: guardar e retirar a pistola (08) |
| Salvar na igreja | ok: save com `checkpoint: salvar_igreja` |
| Morrer → CONTINUAR | volta à **porta da igreja, por fora**, com 100 de vida (K2, 09) |
| Colchonete | ok: falas passam e o jogo termina no menu com o save apagado. Não capturei a tela "CONTINUA..." (as falas foram fechadas pelo atalho) |
| Toque (iPhone deitado) | ok: AGACHAR liga, ITENS e MAPA abrem e FECHAR fecha (10) |

## Achados

| Id | Grav. | Achado | Onde |
|---|---|---|---|
| K1 | média | **A fala do primeiro grupo ("Gente no meio da rua. Parada.") sai junto com a emboscada.** Vindo pela rua, do oeste, e agachado, a fala dispara a 7 células do marco "grupo"; nesse ponto o `comum_1` está a ~48 px e já vê o jogador: "EMBOSCADA! Eles agem antes", agarrão −15. Não dá para ver o grupo e contornar | `src/match/group_lines.gd` (`SEE_CELLS` 7); marco `grupo` [61, 36] e `comum_1` [58, 35] em `data/mundo/ruas.json`; visão agachado em `src/match/perception.gd:16-19`. Captura 03 |
| K2 | média | **O salvar à mão é sobrescrito ao sair da igreja.** Salvei no altar, saí, morri: CONTINUAR abriu nas ruas, na porta da igreja (autosave da viagem), não dentro dela. Na prática, salvar na igreja não muda nada | autosave na viagem em `src/match/campaign.gd:206`. Captura 09 |
| K3 | baixa | Abrir um save dentro de uma casa sempre põe o jogador na entrada do mapa, e itens pegos dentro da casa somem se a casa não for deixada (o save só grava ao trocar de mapa). Já conhecido desde o M4 (I7) | — |
| K4 | nota | No sobrado, a escada desce ao andar para o norte a partir de onde se chega em cima (2 células); é fácil descer sem querer | `data/mundo/casa_fenwick_cima.json` (entrada [6.5, 4], escada [6, 2]) |

## O que não deu para ver

- Casa térrea com porta das ruas (Quill): a caminhada até lá caiu numa luta; não repeti.
- Fala de "depois" do grupo (contornado/derrotado).
- Tela "CONTINUA..." do colchonete (o fluxo chegou ao menu; ver acima).

## Como foi jogado

Chromium com Playwright, cópia do projeto fora do repositório com o autoload de QA do M5 (só lê o estado; grava o save inicial). Teclas e toques reais. Saves de partida: loja do posto, viatura nas ruas, Fenwick e igreja.
