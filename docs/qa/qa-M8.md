# QA do M8 (T-130, BRF-125)

**Agente:** AG03 (QA) · **Data:** 2026-12-15 · Validação enxuta (decisão 54) · ~10 min.

## Veredito: **passa** (pronto para publicar)

A página funciona em PT e EN, no PC e no celular. Mostra as capturas, o GIF, o trailer (que toca), o aviso de 16 anos e os créditos. JOGAR abre o jogo em `/jogar/`, e o jogo usa o idioma da página. Os créditos do jogo mostram MARCALSANTAREM. A campanha nova chega à primeira fala, e o app instalado abre direto no jogo. O console não teve erros. Não achei defeitos.

## Números

| Item | Valor |
|---|---|
| Suíte (`scripts/test.sh`, uma vez) | **492 testes: 492 passaram, 0 falharam** |
| Build web (`scripts/build_web.sh`) | ok; checagem da página: 58 itens `ok`, nenhuma FALHA |
| Tamanho | `build/web/` 80 MB, contra 43 MB no M7. A diferença vem dos 2 trailers (17 MB cada) e do GIF (3,8 MB). O jogo ainda tem `index.pck` de 4,7 MB e `index.wasm` de 39,5 MB |
| Console (página e jogo) | sem erros e sem respostas 4xx/5xx. Só os avisos de desempenho do WebGL (SwiftShader) |

## O que conferi (Chromium/Playwright, servidor local com COOP/COEP)

| Item | Resultado |
|---|---|
| Página PT, PC 1280×720 | ok: `lang` pt-BR, título em fonte pixel, frase, selo, JOGAR, texto e destaques. Vieram 8 capturas (`08_luta_pt`) e todas as imagens carregaram. O zoom abre e o Esc fecha (01) |
| Página EN | ok: textos, `08_luta_en.png` e trailer `ashford_trailer_en.mp4` (02) |
| Seletor de idioma | ok: troca PT↔EN, grava `ashford_idioma` e a escolha continua depois de recarregar |
| Trailer | ok: toca nos dois idiomas, 1920×1080, 42 s, sem erro de mídia. A capa aparece (03) |
| Aviso 16 anos e créditos | ok: "Recomendado para maiores de 16 anos" / "ages 16 and up". Créditos: "Um jogo de marcalsantarem" (04) |
| Celular 390×844 e 844×390 | ok: nada passa da largura da tela e JOGAR aparece na primeira tela (05, 06) |
| JOGAR → `/jogar/` | ok: o motor carrega e mostra o título |
| Idioma da página no jogo | ok: com a página em EN, o jogo fica em EN (07). Com o navegador em inglês e a página trocada para PT, o jogo abre em PT (09) |
| Créditos do jogo | ok: "MARCALSANTAREM" em PT e EN (08, 09) |
| Campanha nova até a primeira fala | ok: cartela "3 AM – ASHFORD ROAD" e depois "GREAT. ROAD'S CLOSED." com retrato (10). Console limpo |
| App instalado (standalone simulado) | ok: `/` vai para `/jogar/index.html`. Com `?pagina`, fica na página |

## Achados

Nenhum defeito.

| Id | Grav. | Nota |
|---|---|---|
| N1 | nota | O site ficou com 80 MB por causa dos trailers. Isso não afeta quem só abre a página, porque o vídeo usa `preload="none"` e o GIF tem `loading=lazy`. Também não passa do limite de arquivo do Netlify. Fica só como registro do aumento |

## O que não deu para ver

- **Deploy de dev** (`dev--halden-game.netlify.app`): a rede desta sessão não permite esse endereço (o proxy devolveu 403). Não conferi o site publicado nem os `_headers` reais do Netlify.
- Troca do service worker antigo da raiz para quem já tinha o jogo instalado na versão anterior. Testei só o redirecionamento do modo standalone.
- Instalação real do app (PWA), celular real, toque real, som (no headless não sai áudio), FPS.

## Como foi feito

Usei o `build/web` gerado pelo `build_web.sh`, servido localmente. Cada roteiro rodou num contexto novo do navegador, então nenhum save nem ajuste ficou gravado. Teclas e cliques foram reais. Não usei autoload de QA.
