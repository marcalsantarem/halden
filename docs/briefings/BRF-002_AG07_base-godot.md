# BRF-002 — AG07 — T-002 Projeto Godot base
**Leia:** `docs/agentes/AG07_arquiteto.md`; `docs/gdd.md` 8.2, 10.3, 10.4; `docs/decisoes.md` (3, 4, 6, 8, 11). **Regra:** respostas curtas; sem commit/push/branches.
**Decisão do dono:** 11 — o combate por turnos será julgado num protótipo jogável no navegador (decisões 3 e 6: build web no Netlify a cada push na `dev`).
**Fazer:**
(1) Instalar no ambiente a Godot 4 estável mais recente (binário Linux sem tela + export templates). Registrar a versão e os comandos em `docs/tecnico.md` e criar `scripts/setup_godot.sh` idempotente que repete a instalação.
(2) Criar o projeto: `project.godot` (nome Ashford, 216 px de altura, largura 320–500 conforme a tela, escala inteira, sem suavização, paisagem, renderer compatível com web e celular), pastas `src/core/`, `src/match/`, `src/systems/`, `src/ui/`, `data/`, `tests/`, `scripts/sim/`.
(3) Cena inicial vazia que abre e roda (`src/core/main.tscn`).
(4) Runner de testes sem tela (`scripts/test.sh`), com 1 teste de exemplo, que imprime a contagem de testes e sai com código ≠ 0 se algo falhar. Escolha a ferramenta (GUT, GdUnit4 ou runner próprio) e justifique em 1 linha.
(5) Export web por linha de comando (`scripts/build_web.sh` → `build/web/`), com `export_presets.cfg`. Conferir que gera `index.html`.
(6) CI no GitHub Actions (`.github/workflows/web.yml`): em push na `dev`, roda os testes, exporta web e publica no Netlify usando os secrets `NETLIFY_AUTH_TOKEN` e `NETLIFY_SITE_ID`. Se os secrets não existirem, o passo de publicação é pulado sem falhar. Incluir `netlify.toml` com os cabeçalhos que o export web da Godot exigir.
(7) `.gitignore` (`.godot/`, `build/`, `*.import` soltos conforme a convenção da Godot 4).
**Permitido:** os arquivos e pastas listados acima. **Proibido:** `docs/` (exceto `docs/tecnico.md`), `modo_trabalho/`, `CLAUDE.md`.
**Pronto quando:** `scripts/test.sh` verde com a contagem impressa; `scripts/build_web.sh` gera `build/web/index.html`; o workflow é YAML válido.
**Entrega:** até 8 linhas: versão da Godot, comandos, decisões técnicas, o que não foi verificado (ex.: CI não rodado, publicação no Netlify não testada).
