# BRF-011 — AG01 — T-012 Sprites do protagonista e do infectado no protótipo
**Leia:** `docs/agentes/AG01_gameplay.md`; `docs/decisoes.md` (16–18); `scripts/art/aseprite/LEIA-ME.md`; `art-source/raw/aseprite/protagonista_32x48.png` + `.json` (exportados pelo dono no Aseprite: tags `idle_down` e `walk_down`, durações por quadro). **Regra:** respostas curtas; sem commit/push/branches.
**Fazer:**
(1) `assets/sprites/protagonista_32x48.png` + `.json`: cópia exata da exportação do dono (não altere pixels).
(2) `assets/sprites/infectado_comum_32x48.png` + `.json` no mesmo formato da exportação do Aseprite, gerados a partir dos dados de `scripts/art/aseprite/infectado_comum.lua` (use/adapte `infectado_previa.py` para sair em escala 1, sem fundo, com as durações `ms`). Script de geração em `scripts/art/` se precisar de um novo.
(3) Carregar as folhas na Godot (SpriteFrames a partir do JSON, por código ou recurso `.tres`) e trocar as formas simples do jogador e dos infectados comum e corredor (corredor usa o infectado com outra paleta/modulação) por sprites animados: parado → `idle_down`, andando → `walk_down` com velocidade proporcional. Só existe a direção "baixo": use-a em todas as direções por enquanto (sem espelhar). Pé do sprite no ponto de colisão; Y-sort; filtro nearest.
(4) Olhos vermelhos dos infectados continuam visíveis no escuro quando gemem (pode ser um sprite/brilho por cima). Lanterna e mira seguem funcionando.
(5) Testes que já existem continuam verdes; acrescente um que carrega as duas folhas e confere as tags.
**Permitido:** `src/match/`, `tests/match/`, `assets/sprites/`, `scripts/art/` (só para o gerador do item 2). **Proibido:** `art-source/`, `src/systems/`, `src/ui/`, `data/`, `docs/`.
**Pronto quando:** `scripts/test.sh` verde; build web gerado; capturas Playwright (1280×720) de exploração e de um turno com os sprites em `/tmp/claude-0/s/096661945774/scratchpad/t012/`.
**Entrega:** até 8 linhas: o que mudou, capturas, limitações, o que não foi verificado.
