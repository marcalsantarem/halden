# BRF-022 — AG07 — T-031 Jogo instalável como PWA no celular (pedido do dono)
**Leia:** `docs/agentes/AG07_arquiteto.md`; `export_presets.cfg` (`progressive_web_app/*`, hoje desligado); `scripts/build_web.sh`; `.github/workflows/web.yml`; `docs/tecnico.md`. **Regra:** respostas curtas; sem commit/push/branches.
**Objetivo:** no celular (Android Chrome e iOS Safari), "Adicionar à tela inicial" instala o jogo, que abre em tela cheia, deitado, sem barra do navegador, e funciona offline depois da 1ª visita.
**Fazer:**
(1) Ligar o PWA no preset web: `display` tela cheia (fullscreen/standalone), orientação paisagem, nome "Ashford", cor de fundo e tema escuras, offline page se fizer sentido.
(2) Ícones 144, 180 e 512 px (provisórios, gerados por script a partir de arte simples ou do sprite do protagonista; guardar em `assets/icones/` ou onde o preset exigir). Meta tags do iOS (apple-mobile-web-app-capable, status bar escura, apple-touch-icon) via `html/head_include` se o Godot não gerar.
(3) Service worker: o build novo deve substituir o antigo (sem ficar preso em cache após deploy); confira como o Godot trata isso e documente.
(4) Netlify: cabeçalhos necessários (ex.: `_headers` em `build/web` pelo `build_web.sh`, sem cache longo no service worker e no index).
(5) Atualizar `docs/tecnico.md` com como instalar no Android e no iPhone.
**Permitido:** `export_presets.cfg`, `project.godot`, `scripts/build_web.sh`, `assets/icones/`, `docs/tecnico.md`, `tests/`. **Proibido:** o resto (`src/`, `data/`, CI).
**Pronto quando:** `./scripts/test.sh` passa; `./scripts/build_web.sh` gera manifest, service worker e ícones; no Chromium (Playwright) o manifest é válido e o service worker registra; captura em `/tmp/claude-0/s/096661945774/scratchpad/t031/`.
**Entrega:** até 5 linhas.
