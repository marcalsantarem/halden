# Técnico — Ashford

## Godot
- **Versão:** Godot **4.7.2-stable** (oficial, `4.7.2.stable.official.ed1daf0bf`), a estável mais recente em 2026-12-09.
- **Instalação:** `scripts/setup_godot.sh` (idempotente; confere SHA-512 do release oficial).
  - Binário: `/opt/godot/Godot_v4.7.2-stable_linux.x86_64`, links `/opt/godot/godot` e `/usr/local/bin/godot`.
  - Templates (só web): `~/.local/share/godot/export_templates/4.7.2.stable/`.
  - Variáveis: `GODOT_VERSION`, `GODOT_INSTALL_DIR`, `GODOT_BIN_LINK` (vazio = sem link), `GODOT_CACHE_DIR`.
- Os scripts acham a Godot por `$GODOT`, depois `godot` no PATH, depois `/opt/godot/godot`.

## Comandos
| Ação | Comando |
|---|---|
| Instalar Godot + templates | `scripts/setup_godot.sh` |
| Testes (sem tela) | `scripts/test.sh` |
| Build web | `scripts/build_web.sh` → `build/web/index.html` |
| Rodar a cena inicial sem tela | `godot --headless --path . --quit-after 30` |

## Projeto
- `project.godot`: nome Ashford; cena inicial `src/ui/menu.tscn`; renderer **Compatibility** (WebGL 2 / GLES3, roda em web e celular).
- Resolução: 216 px de altura; largura = piso(largura·216/altura), mínimo 320 px, sem máximo; `aspect=keep_height`, `scale_mode=fractional` (decisão 20); filtro `nearest`; snap de pixel. Paisagem (`handheld/orientation=0`).
- Autoload `Display` (`src/core/display.gd`): recalcula a largura interna a cada mudança de janela; a sobra vira faixa preta.
- Pastas: `src/core/`, `src/match/`, `src/systems/`, `src/ui/`, `data/`, `tests/`, `scripts/sim/`.
- Versionar os `*.import` e `*.uid` gerados ao lado dos arquivos; `.godot/` e `build/` ficam fora do Git.

## Cenas — T-055
Visão única: isométrica (decisão 30). A visão 2D saiu (cena, desenho 2D de chão/paredes/personagens, folhas 32×48).
- `src/ui/menu.tscn` (inicial): **SALA DE TESTE** (esquerda) → `src/core/sala_teste.tscn`; **CAMPANHA** (direita) → `src/core/campanha.tscn` (mundo do M3; sem o arquivo, o botão mostra EM BREVE). Textos `menu.*` em `data/i18n/ui_pt_BR.json`. MENU na partida volta ao menu (`GameUi.MENU_SCENE`).
- `src/core/sala_teste.tscn`: `TestRoom` (instância de `src/match/test_room.tscn`) + `GameUi` (`src/ui/game_ui.tscn`, `room_path` na sala).
- `src/match/test_room.tscn` + `test_room.gd` (`class_name TestRoom`): sala de teste iso numa cena só. Lógica em coordenadas do mundo (regras, combate, navegação, checkpoint, `TurnController`); apresentação projetada: `IsoCamera` (projeção 2:1 no canvas), `Floor` (`iso/iso_floor.gd`), `Walls` (só colisão, navegação e oclusores; não desenha), `IsoWalls` (blocos), atores com `IsoActorView` (8 direções, folhas `assets/sprites/iso/*_48x48`), chuva em `ScreenFx` (CanvasLayer).
- `src/core/campanha.tscn` (T-052): `Campaign` (`src/match/campaign.tscn`, `CampaignWorld` herda `TestRoom`) + `GameUi`. Mundo do prólogo montado **por dados**: `data/mundo/prologo.json` (chão por áreas, paredes por borda com portas/janelas, objetos e cantos do kit, luzes por tipo, prédios, ponto do jogador; formato no topo de `src/match/iso/world_map.gd`) + manifesto do kit `assets/tiles/iso/kit_iso.json` (`IsoKit`; PNG lido na hora, troca sozinho quando o dono exportar por cima). Sem combate, infectados nem navegação.
  - `WorldMap`: peças com caixa no mundo; sólidas viram os retângulos do `Walls` (colisão, linha de visão, oclusores; vizinhas juntadas) + bordas invisíveis.
  - `IsoTiles` (no lugar de `Floor`/`IsoWalls`): chão num nó só; parede/objeto cortado em faixas de 8 px de tela, cada uma com z pela profundidade do meio da caixa naquela coluna (ordem certa ao longo de parede fina e carro); itens "sobre" o balcão logo depois dele; luz sem sombra (máscara 2). Esmaece peça alta na frente do jogador e, dentro de um prédio, as fachadas dele (`_ext`/canto).
  - Luzes: `data/luz.json` → `cenario.{poste,lampada}` (cor, raio, energia, pisca, luminária).

## Testes
- **Runner próprio** (`tests/runner.gd`): sem dependência de addon, roda direto com `--headless -s` e cabe no que o projeto precisa hoje.
- Arquivos `tests/**/test_*.gd` estendem `res://tests/test_case.gd` e definem métodos `test_*()`; asserções: `assert_true`, `assert_false`, `assert_eq`, `assert_not_null`.
- Erros de execução dentro de um teste também contam como falha (Logger do motor). Saída: contagem total, passaram, falharam; código 1 se algo falhar ou se não houver testes.
- **Memória vazada (T-124):** o aviso "ObjectDB instances were leaked at exit" faz `scripts/test.sh` falhar. Investigado em 2026-12-15 (Godot 4.7.2): não reproduz no estado atual, em cópia sem `.godot`, nos commits anteriores ao M7 (T-121/T-122), com `--verbose` nem com teste falhando por asserção; ao sair, só restam os autoloads sob `root`, que o motor libera. Causa provável do aviso visto antes: teste interrompido por erro de execução no meio, deixando nós criados com `.new()`/`instantiate()` fora da árvore sem `free()`. Regra: todo teste libera o que cria (`free()` no fim ou nó filho de algo que é liberado). Para achar a origem: rodar com `--verbose` (lista os objetos vazados) ou medir `Performance.OBJECT_COUNT`/`OBJECT_ORPHAN_NODE_COUNT` antes e depois de cada teste num runner de diagnóstico, e `Node.print_orphan_nodes()` no fim.

## Build web e publicação
- Preset `Web` em `export_presets.cfg`: variante **sem threads** (não exige SharedArrayBuffer; funciona no Safari/iOS e em qualquer hospedagem). Compressão de textura para desktop e celular.
- CI: `.github/workflows/web.yml` — em push na `dev` ou na `main`: instala a Godot, roda testes e exporta web. `dev` publica em `dev--halden-game.netlify.app` (alias `dev`); `main` publica em produção, `halden-game.netlify.app` (decisão 19). Sem os secrets, a publicação é pulada com aviso.
- `netlify.toml`: cabeçalhos COOP/COEP (prontos para threads), `no-cache` no `index.html`. Desativar os builds automáticos do Netlify no painel: o build é feito no GitHub Actions.

## PWA (instalar no celular) — T-031
- Preset `Web` com `progressive_web_app/enabled=true`: `display=fullscreen`, `orientation=landscape`, fundo `#0b0b0e`. O export gera `index.manifest.json`, `index.service.worker.js`, `index.offline.html` (página padrão da Godot, só aparece sem rede antes do 1º cache completo) e os ícones `index.144x144/180x180/512x512.png`.
- Ícones provisórios em `assets/icones/` (quadro 0 do protagonista, sem suavização), gerados por `python3 assets/icones/gerar_icones.py` (Pillow; ainda lê a folha 2D `protagonista_32x48.png`, removida na T-055: os PNGs ficam como estão até o script apontar para a folha iso). T-114: o script deriva do `icone_512.png` os tamanhos que faltam (`icone_192.png`, pedido pelo Chrome para instalar). `application/config/icon` = `icone_512.png`: é dele que a Godot tira `index.apple-touch-icon.png` (iOS) e o favicon.
- `html/head_include`: metas do iOS (`apple-mobile-web-app-capable`, status bar `black-translucent`, título) e `theme-color`, o ajuste à área segura (T-037, abaixo) e um script curto de atualização (abaixo).
- **Offline:** o service worker guarda `index.html/js`, worklets e ícones na instalação e `index.wasm/pck` na 1ª carga controlada por ele; dali em diante o jogo abre sem rede.
- **Atualização após deploy:** cada export gera um `CACHE_VERSION` novo no service worker (data do export). O navegador revalida o worker (cabeçalhos `no-cache`), instala o novo, e ele fica "aguardando"; ao ativar, apaga os caches antigos. Por padrão da Godot só ativaria com todas as abas/janelas do jogo fechadas; o script do `head_include` manda `update` ao worker novo enquanto a página ainda está na tela de carga (`#status` da Godot presente): aguardando na abertura **ou achado durante a carga** (T-114, `updatefound`); ele assume e recarrega. Achado com o jogo já rodando, fica para a próxima abertura. Ao voltar para o app (`visibilitychange`), procura build novo de novo. Na prática: se o worker novo chega antes do fim da carga, **a própria abertura já roda o build novo**; senão, a seguinte. Nunca troca de versão no meio da partida.
- **Manifesto (T-114):** a Godot não expõe tudo no preset; o `build_web.sh` completa o `index.manifest.json` com `id`, `short_name`, `scope`, `lang`, ícone de 192 px (`index.192x192.png`, cópia de `assets/icones/icone_192.png`) e `purpose` nos ícones.
- **Netlify:** `build_web.sh` grava `build/web/_headers` com `Cache-Control: no-cache` no service worker, manifest (`application/manifest+json`), `index.js/pck/wasm` e página offline (revalida por ETag); `index.html` e `/` já estão no `netlify.toml`.
- Verificado no Chromium (Playwright): manifest sem erros, sem erros de instalabilidade, worker ativo, jogo abre offline, deploy simulado troca o cache.

### Tela no iPhone instalado (área segura) — T-037
- Problema: no app instalado (iOS, deitado) o jogo descia ~44 pt (faixa preta em cima) e cortava embaixo. Causa: status bar `black` reserva a altura da barra do retrato e o WebKit mantém o deslocamento ao girar; a Godot (`canvas_resize_policy=2`) mede `window.innerWidth/innerHeight`, que no modo standalone não bate com a área visível.
- Correção (tudo no `head_include`): viewport com `viewport-fit=cover` (o script troca a meta da Godot), status bar `black-translucent` (página começa no topo da tela), `html/body` fixos na tela inteira, e o `#canvas` fixo no canto da área segura (`env(safe-area-inset-*)`, com `!important` contra o estilo inline da Godot). Um `div#safe-area-probe` invisível ocupa a área segura e `window.innerWidth/innerHeight` passam a devolver o tamanho dele: a Godot desenha só nela, fora do entalhe e da barra de início (faixas pretas nas laterais e ~21 pt embaixo, como o próprio iOS faz). Android/desktop: insets 0, nada muda.
- Verificado no Chromium (Playwright, `Emulation.setSafeAreaInsetsOverride`): iPhone 14 Pro deitado (Safari e standalone 852×393), em pé e girando em pé→deitado; Pixel 7 e desktop. Canvas = área segura, botões inteiros. **Não verificável sem iPhone real:** WebKit de verdade no modo standalone (status bar, rotação, `innerHeight`).

### Desempenho no celular — T-114
- Medição: `src/core/bench.gd` (liga só se pedido). Navegador: `index.html?bench=ruas&andar=1` (opcional `&entrada=<id>`, `&perfil=1` custo por script, `&sem=luz,sombra,tiles,fog,infectados,ui` para experimentos). Linha de comando: `godot --path . -- --bench=ruas --andar`. Abre a campanha direto no mapa e publica a cada segundo em `window.ashfordBenchLog` e no console (`BENCH {...}`): FPS, pior quadro, tempos, chamadas de desenho, objetos e nós.
- `IsoTiles` (mapa por dados): índice das peças por área da tela (o quadro só olha as peças perto do foco, do prédio dele e as que ainda não voltaram ao alfa 1); peças agrupadas em blocos de 512 px que somem inteiros fora da tela; texturas das peças juntadas em páginas de atlas 2048 px na montagem (faixas vizinhas desenham em lote).
- Ruas, Chromium headless (SwiftShader, sem GPU), 844×390 @2x, andando: antes 16,5 FPS, processo 25 ms, 374 chamadas de desenho, `iso_tiles._process` 1,39 ms; depois ~18,5 FPS, processo ~12–14 ms, ~165 chamadas, `iso_tiles._process` 0,06 ms. O FPS absoluto é limitado pela renderização por software do ambiente (a casa pequena `casa_aldin` dá ~19,5 FPS; tudo desligado ~33): as ruas ficaram no nível de um mapa pequeno. **Não verificado em celular real.**

### Como instalar
- **Android (Chrome):** abrir o site, menu ⋮ → **Instalar app** (ou "Adicionar à tela inicial"). Abre em tela cheia, deitado. Abrir duas vezes com internet antes de jogar offline (a 1ª baixa, a 2ª guarda).
- **iPhone (Safari):** abrir o site, botão **Compartilhar** → **Adicionar à Tela de Início** → Adicionar. Abre sem barra do Safari. O iOS ignora a orientação do manifest: girar o aparelho (com a trava de rotação desligada). Abrir duas vezes com internet antes de jogar offline (a 1ª baixa, a 2ª guarda).
- Para forçar versão nova: fechar o app (tirar da lista de recentes) e abrir de novo; se preciso, mais uma vez.
