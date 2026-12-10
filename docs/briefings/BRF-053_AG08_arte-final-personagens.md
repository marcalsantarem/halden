# BRF-053 — AG08 — T-053 Arte final dos personagens por script
**Leia:** `docs/agentes/AG08_arte.md`; decisões 2, 32, 33, 35; `docs/arte.md` (seção Isométrico: tamanhos, tags, quadros e tempos da seção 4); `scripts/art/iso/` (`gerar_iso.py`, `gerar_modelos_iso.py`, `exportar_iso.lua`, `LEIA-ME.md`); a arte atual em `assets/sprites/iso/*_48x48.*` (exportada pelo dono, igual ao provisório). **Regra:** respostas curtas; sem commit/push/branches.
**Contexto:** o dono **não desenha**. Ele roda o modelo `.lua` no Aseprite e exporta com `exportar_iso.lua`. Tudo tem que sair pronto do script.
**Fazer:**
(1) Melhorar o desenho do protagonista e do infectado comum (silhueta, leitura no chão escuro, sombreamento, contorno), mantendo a paleta, 48×48, pé em (24,46), sem sombra, 5 direções (espelho no jogo).
(2) Desenhar **todas** as animações da seção 4 com movimento real (hoje são cópias): protagonista run, aim, shoot, reload, melee, push, use, hit, death; infectado alert, attack, grab, hit, stun, death; e refinar idle/walk.
(3) Regenerar os modelos `art-source/iso/*.lua` e também gravar o resultado em `assets/sprites/iso/*_48x48.png/.json` (para o jogo já mostrar), no mesmo formato que o `exportar_iso.lua` gera (o dono reexportar dá o mesmo resultado).
(4) Atualizar `LEIA-ME.md` e `docs/arte.md` (passo do dono = rodar e exportar, sem desenhar).
**Permitido:** `scripts/art/iso/` (exceto `gerar_tiles_iso.py`), `art-source/iso/` (exceto `tiles/`), `assets/sprites/iso/`, `docs/arte.md`. **Proibido:** código do jogo, tiles.
**Pronto quando:** `./scripts/test.sh` passa; prévias (folha ×4 e GIF por animação/direção) em `/tmp/claude-0/s/096661945774/scratchpad/t053/`.
**Entrega:** até 5 linhas.
