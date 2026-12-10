# BRF-050 — AG07 — T-050 Esteira de arte iso (48×48, sombra pelo jogo)
**Leia:** `docs/agentes/AG07_arquiteto.md`; decisões 32 e 33; `docs/arte.md` (seção Isométrico, guia da T-049); `scripts/art/iso/LEIA-ME.md`; `src/match/sprite_sheet.gd`, `src/match/iso/`. **Regra:** respostas curtas; sem commit/push/branches.
**Fazer:**
(1) **Modelos do dono:** `gerar_modelos_iso.py` passa a gerar 48×48 com pé em (24,46) por padrão e **sem camada `sombra`**; regenerar `art-source/iso/*.lua`; ajustar `exportar_iso.lua` se preciso (nomes de saída `*_iso_48x48`, `meta.image` só com o nome do arquivo).
(2) **Provisórios:** `gerar_iso.py` passa a gerar `assets/sprites/iso/*_iso_48x48.png/.json` (personagem centrado, sem sombra); remover os `*_32x48` iso.
(3) **Jogo:** `SpriteSheet` lê o pé do slice `pe` do JSON (sem slice: centro-baixo do quadro); iso aponta para os `*_48x48`; o 2D não muda. Tags com `"repeat": "1"` tocam uma vez. A sombra do personagem passa a ser desenhada pelo jogo no iso (elipse no pé, sob o corpo).
(4) **Troca automática:** se o dono exportar por cima dos arquivos, o jogo usa a arte nova sem mudar código. Documentar em `docs/arte.md` (seções 2, 8, 9, 10: 48×48, sem sombra, passo a passo curto) e no `LEIA-ME.md`.
(5) Testes.
**Permitido:** `scripts/art/iso/`, `art-source/iso/` (exceto `tiles/`), `assets/sprites/iso/`, `src/match/sprite_sheet.gd`, `src/match/iso/`, `tests/match/`, `docs/arte.md`. **Proibido:** o resto; o 2D não pode mudar.
**Pronto quando:** `./scripts/test.sh` passa; capturas 844×390 do iso com os provisórios 48×48 e a sombra do jogo em `/tmp/claude-0/s/096661945774/scratchpad/t050/`.
**Entrega:** até 5 linhas.
