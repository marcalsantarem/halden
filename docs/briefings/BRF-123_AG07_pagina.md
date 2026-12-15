# BRF-123 — T-128 (AG07): página de apresentação

Decisões 67 a 69. Hoje `build/web/index.html` é o jogo (export Godot + PWA, T-114), publicado pelo `.github/workflows/web.yml` no Netlify (`dev` → dev--, `main` → produção).

Fazer:
- O endereço raiz abre uma página estática leve (HTML/CSS, JS mínimo, sem frameworks nem CDN externo) antes do jogo: título ASHFORD, frase, selo "Demo gratuita do Ato I", GIF/capturas, trailer (vídeo local, `preload="none"`, capa), descrição, destaques, controles, aviso de conteúdo (16 anos), créditos e botão JOGAR que abre o jogo. Textos de `docs/divulgacao/textos_pagina.json`; seletor PT/EN (padrão pelo idioma do navegador; guardar escolha). Estilo do jogo (escuro, pixel, vermelho de destaque), responsiva (celular paisagem e retrato).
- Mover o jogo para um caminho próprio (ex.: `/jogar/`) sem quebrar PWA, service worker, ícones, cabeçalhos do `netlify.toml` e quem já instalou o app (o app instalado deve abrir direto o jogo). Passar o idioma escolhido na página para o jogo, se simples.
- Mídia: copiar de `docs/divulgacao/` no `scripts/build_web.sh` (capturas e GIF já existem; o trailer está sendo feito pela T-126 em `docs/divulgacao/trailer/` — tratar ausência sem quebrar, e conferir com o arquivo quando existir).
- Fontes da página no repositório (ex.: `web/pagina/`). Teste/checagem no build (Playwright: página PT e EN, JOGAR abre o jogo). Capturas em `docs/arte/m8/t128_*`.

Em paralelo: AG08 grava o trailer (`docs/divulgacao/trailer/`). Pronto: `--import` ok, `./scripts/test.sh` e `./scripts/build_web.sh` verdes. Sem git.
