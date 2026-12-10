# Sprites isométricos de teste (T-046, T-050, decisões 30 e 33)

`gerar_iso.py` gera, só por código (Python + Pillow + numpy), o protagonista e o infectado comum para o protótipo isométrico. Qualidade de rascunho; o 2D (`scripts/art/aseprite/`) não muda.

## Como rodar
`python3 -I scripts/art/iso/gerar_iso.py [--saida <pasta>] [--previa <pasta>]`
- Sem `--saida`, grava em `assets/sprites/iso/`: `protagonista_iso_48x48.png/.json` e `infectado_comum_iso_48x48.png/.json`.
- `--previa <pasta>`: folhas ×6, as 8 direções lado a lado (×6, PNG do 1º quadro e GIF) para idle e walk.
- Determinístico: mesma entrada, mesma saída.

## Formato
- Quadro 48×48, personagem centrado, pé em (24, 46), gravado no slice `pe` do JSON (o jogo lê ali, `SpriteSheet.foot_of`); faixa horizontal RGBA com 40 quadros.
- **Sem sombra**: o jogo desenha a elipse no pé, sob o corpo (`IsoActorView`, decisão 33).
- JSON no formato "json-array" do Aseprite (`frames` com `duration` em ms e `meta.frameTags`), lido por `src/match/sprite_sheet.gd` (`SpriteSheet.load_frames`); testado na Godot 4.7.2 headless.
- Tags (4 quadros cada): `idle_<d>` e `walk_<d>`, com `d` em `s, se, e, ne, n` (nesta ordem na folha).
- Tempos: protagonista idle 260 ms, walk 140 ms; infectado idle 340 ms, walk 220/160/300/180 ms (como no 2D).

## Direções e espelho
- `d` é a direção da tela para onde o personagem olha: `s` de frente para a câmera, `e` perfil direito, `n` de costas; `se` e `ne` a 45° no chão, que na tela ficam na inclinação 2:1 do piso isométrico.
- `sw`, `w` e `nw` **não estão na folha**: o jogo usa `se`, `e` e `ne` com `flip_h = true`. No espelho a lanterna troca de mão (aceito no teste).

## Como é feito
- Câmera ortográfica elevada 30° do chão; personagem montado com elipsoides, cápsulas e caixas arredondadas (funções `protagonist` e `infected`), girado para cada direção e renderizado por ray marching.
- Cores só das rampas das paletas do 2D (`protagonista.lua` e `infectado_comum.lua`), escolhidas pela luz (vinda do alto à esquerda). Contorno externo e bordas internas em `1a1814`.
- Detalhes pequenos (olhos, sangue) são decalques: pontos 3D que só aparecem se visíveis.
- Protagonista: lanterna na mão direita apontada para a frente, mochila nas costas, alça de couro no peito. Infectado: tronco inclinado, cabeça caída, braços à frente, perna direita arrastada; olhos nas cores `a3201a`/`ef4a3a` (`Infected.EYE_COLORS`, para o brilho no jogo); vermelho só em sangue e olhos.
- Para ajustar pose ou proporção, mexa nas coordenadas das funções do personagem (x direita, y frente, z cima, em pixels) e rode de novo.

## Modelos para o Aseprite (T-049)
- `gerar_modelos_iso.py`: lê as folhas acima (só leitura) e gera `art-source/iso/protagonista_iso.lua` e `infectado_comum_iso.lua`. Rodados no Aseprite, eles criam o sprite 48×48 (pé em 24,46, sem camada de sombra) com guia, tags, slice `pe` e grade. É determinístico. Uso: `python3 -I scripts/art/iso/gerar_modelos_iso.py [--saida <pasta>]`.
- `exportar_iso.lua`: exporta o sprite aberto (48×48, sem as camadas `_*`) como PNG e JSON para `assets/sprites/iso/`, com `meta.image` só com o nome do PNG.

## Troca automática (arte do dono)
1. Salve o sprite como `art-source/iso/protagonista_iso_48x48.aseprite` (ou `infectado_comum_iso_48x48`).
2. Rode `exportar_iso` no Aseprite: grava `assets/sprites/iso/<nome>.png/.json` por cima dos provisórios.
3. O jogo usa a arte nova sem mudar código (pé do slice `pe`; tags com Repetir = 1 tocam uma vez). Rodar `gerar_iso.py` de novo apaga a arte do dono: não rode depois de exportar.
- Guia: `docs/arte.md`, seção "Isométrico".
