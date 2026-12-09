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
- `project.godot`: nome Ashford; cena inicial `src/core/main.tscn`; renderer **Compatibility** (WebGL 2 / GLES3, roda em web e celular).
- Resolução: 216 px de altura; largura = piso(largura·216/altura), mínimo 320 px, sem máximo; `aspect=keep_height`, `scale_mode=fractional` (decisão 20); filtro `nearest`; snap de pixel. Paisagem (`handheld/orientation=0`).
- Autoload `Display` (`src/core/display.gd`): recalcula a largura interna a cada mudança de janela; a sobra vira faixa preta.
- Pastas: `src/core/`, `src/match/`, `src/systems/`, `src/ui/`, `data/`, `tests/`, `scripts/sim/`.
- Versionar os `*.import` e `*.uid` gerados ao lado dos arquivos; `.godot/` e `build/` ficam fora do Git.

## Testes
- **Runner próprio** (`tests/runner.gd`): sem dependência de addon, roda direto com `--headless -s` e cabe no que o projeto precisa hoje.
- Arquivos `tests/**/test_*.gd` estendem `res://tests/test_case.gd` e definem métodos `test_*()`; asserções: `assert_true`, `assert_false`, `assert_eq`, `assert_not_null`.
- Erros de execução dentro de um teste também contam como falha (Logger do motor). Saída: contagem total, passaram, falharam; código 1 se algo falhar ou se não houver testes.

## Build web e publicação
- Preset `Web` em `export_presets.cfg`: variante **sem threads** (não exige SharedArrayBuffer; funciona no Safari/iOS e em qualquer hospedagem). Compressão de textura para desktop e celular.
- CI: `.github/workflows/web.yml` — em push na `dev` ou na `main`: instala a Godot, roda testes e exporta web. `dev` publica em `dev--halden-game.netlify.app` (alias `dev`); `main` publica em produção, `halden-game.netlify.app` (decisão 19). Sem os secrets, a publicação é pulada com aviso.
- `netlify.toml`: cabeçalhos COOP/COEP (prontos para threads), `no-cache` no `index.html`. Desativar os builds automáticos do Netlify no painel: o build é feito no GitHub Actions.

## PWA (instalar no celular) — T-031
- Preset `Web` com `progressive_web_app/enabled=true`: `display=fullscreen`, `orientation=landscape`, fundo `#0b0b0e`. O export gera `index.manifest.json`, `index.service.worker.js`, `index.offline.html` (página padrão da Godot, só aparece sem rede antes do 1º cache completo) e os ícones `index.144x144/180x180/512x512.png`.
- Ícones provisórios em `assets/icones/` (quadro 0 do protagonista, sem suavização), gerados por `python3 assets/icones/gerar_icones.py` (Pillow). `application/config/icon` = `icone_512.png`: é dele que a Godot tira `index.apple-touch-icon.png` (iOS) e o favicon.
- `html/head_include`: metas do iOS (`apple-mobile-web-app-capable`, status bar `black`, título) e `theme-color`, mais um script curto de atualização (abaixo).
- **Offline:** o service worker guarda `index.html/js`, worklets e ícones na instalação e `index.wasm/pck` na 1ª carga controlada por ele; dali em diante o jogo abre sem rede.
- **Atualização após deploy:** cada export gera um `CACHE_VERSION` novo no service worker (data do export). O navegador revalida o worker (cabeçalhos `no-cache`), instala o novo, e ele fica "aguardando"; ao ativar, apaga os caches antigos. Por padrão da Godot só ativaria com todas as abas/janelas do jogo fechadas; o script do `head_include` manda `update` ao worker aguardando já na abertura (ainda na tela de carga), que assume e recarrega a página. Na prática: **1ª abertura após o deploy baixa o build novo; a 2ª já roda ele.** Nunca troca de versão no meio da partida.
- **Netlify:** `build_web.sh` grava `build/web/_headers` com `Cache-Control: no-cache` no service worker, manifest (`application/manifest+json`), `index.js/pck/wasm` e página offline (revalida por ETag); `index.html` e `/` já estão no `netlify.toml`.
- Verificado no Chromium (Playwright): manifest sem erros, sem erros de instalabilidade, worker ativo, jogo abre offline, deploy simulado troca o cache.

### Como instalar
- **Android (Chrome):** abrir o site, menu ⋮ → **Instalar app** (ou "Adicionar à tela inicial"). Abre em tela cheia, deitado. Abrir uma vez com internet antes de jogar offline.
- **iPhone (Safari):** abrir o site, botão **Compartilhar** → **Adicionar à Tela de Início** → Adicionar. Abre sem barra do Safari. O iOS ignora a orientação do manifest: girar o aparelho (com a trava de rotação desligada). Abrir uma vez com internet antes de jogar offline.
- Para forçar versão nova: fechar o app (tirar da lista de recentes) e abrir de novo; se preciso, mais uma vez.
